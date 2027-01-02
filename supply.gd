extends RefCounted
## One queue per driver. Keys 0..2 are primary magazines, 3 and 4 share
## the roof service bay with the primary. Only Arsenal.step advances it.
const Parts=preload("res://parts.gd")
const Cargo=preload("res://models/supply.gd")
const THROW:=.415
const TAGS:=["Крыша","Левый","Правый","Доп.","ПТУР"]
signal discarded(serial:int,key:int,origin:Vector3,velocity:Vector3)
var count:int
var waiting:Array[int]=[]
var jobs:Dictionary={}
var serial:=0
var last_drop:=0
var rig:=Cargo.new()

func _init(total:=1) -> void:
	count=clampi(total,1,Parts.DRONE_PRICES.size()+1)

static func site(key:int) -> int:
	return key if key<3 else 0

func free_ids() -> Array[int]:
	var ids:Array[int]=[]
	for i in count: ids.append(i)
	for job:Dictionary in jobs.values():
		for id:int in job.team: ids.erase(id)
	return ids

func request(key:int) -> void:
	if not jobs.has(key) and key not in waiting: waiting.append(key)

func busy(slot:int) -> bool:
	for key:int in jobs:
		if site(key)==slot: return true
	return false

func dispatch() -> void:
	var ids:=free_ids()
	# FIFO, but skip a blocked bay. Give each accessible station one worker
	# before assigning the second. Do not change handoff roles mid-throw.
	for key:int in waiting.duplicate():
		if ids.is_empty(): break
		if busy(site(key)): continue
		waiting.erase(key)
		var lane:=site(key)
		var worker:int=lane if ids.has(lane) else ids.front()
		ids.erase(worker)
		jobs[key]={team=[worker],progress=0.}
	for job:Dictionary in jobs.values():
		if ids.is_empty(): break
		if job.team.size()==1 and job.progress==0.:
			var partner:int=job.team[0]+3
			if not ids.has(partner): partner=ids.front()
			ids.erase(partner)
			job.team.append(partner)

static func rate(job:Dictionary) -> float:
	return Parts.SERVICE_RATE*(Parts.PAIR_RATE if job.team.size()==2 else 1.)

func duration(guns,key:int) -> float:
	if key==4: return Parts.ATGM.service
	var spec:=Parts.spec(guns.stations[site(key)].code)
	return spec.secondary.reload if key==3 else spec.reload

func collect(guns) -> void:
	for i in guns.stations.size():
		var g:Dictionary=guns.stations[i]
		if g.code<0: continue
		if guns.mortars.has(i):
			var m=guns.mortars[i]
			if m.phase==m.Phase.RELOAD: request(i)
		elif g.ammo==0: request(i)
		if i==0 and guns.has_module():
			if g.secondary_ammo==0: request(3)
			if g.missiles==0 and g.missile_delay<=Parts.ATGM.service: request(4)

func step(dt:float,guns,body:Node3D) -> void:
	collect(guns)
	dispatch()
	for key:int in jobs.keys():
		var slot:=site(key)
		var job:Dictionary=jobs[key]
		var g:Dictionary=guns.stations[slot]
		var duration_s:=duration(guns,key)
		var t:float=job.progress
		job.progress=minf(1.,t+dt*rate(job)/duration_s)
		if t<THROW and job.progress>=THROW:
			var dock:=Cargo.dock(guns,slot,key)
			var side:=Cargo.side(slot)
			var start:=dock+Cargo.lift(side)
			serial+=1
			discarded.emit(serial,key,body.to_global(start),body.global_basis*Vector3(5.8*side,3.8,2.1))
		var remaining:float=duration_s*(1.-job.progress)/rate(job)
		var done:bool=job.progress>=.999999
		var spec:=Parts.spec(g.code)
		if key==4:
			g.missile_delay=remaining
			if done:
				g.missiles=Parts.ATGM.rounds
				g.missile_delay=0.
				guns.sight.clear(g)
		elif key==3:
			g.secondary_delay=remaining
			if done: g.secondary_ammo=spec.secondary.magazine
		elif guns.mortars.has(slot):
			var m=guns.mortars[slot]
			m.timer=duration_s*(1.-job.progress)
			if done:
				m.timer=0.
				m.ammo=spec.magazine
				m.phase=m.Phase.READY
		else:
			g.delay=remaining
			if done: g.ammo=spec.magazine
		if done:
			if key==3: g.secondary_delay=0.
			elif key<3: g.delay=0.
			jobs.erase(key)

# Exact integer below 2^24, sharing the existing station status word.
# 3+3 worker bits, 2 channel bits, 10 bits for normalized progress.
func pack(slot:int) -> int:
	for key:int in jobs:
		if site(key)!=slot: continue
		var j:Dictionary=jobs[key]
		var team:Array=j.team
		var channel:=key-2 if key>=3 else 0
		return (team[0]+1) | ((team[1]+1 if team.size()>1 else 0)<<3) | (channel<<6) | (roundi(j.progress*1023.)<<8)
	return 0

# Interpolate only the visible pose between snapshots. A client cannot
# remove a job, create a drop or refill ammunition by advancing this value.
func interpolate(guns,dt:float) -> void:
	for key:int in jobs:
		var j:Dictionary=jobs[key]
		var speed:=rate(j)/duration(guns,key)
		j.visual=minf(1.,minf(j.progress+.085*speed,j.get("visual",j.progress)+dt*speed))

func unpack(slot:int,word:int) -> void:
	for k:int in jobs.keys():
		if site(k)==slot: jobs.erase(k)
	if word==0: return
	var first:=(word&7)-1
	var second:=((word>>3)&7)-1
	var channel:=(word>>6)&3
	if first<0 or first>=count or second>=count or first==second or channel>2 or (channel>0 and slot!=0): return
	var team:=[first]
	if second>=0: team.append(second)
	jobs[channel+2 if channel else slot]={team=team,progress=clampf((word>>8)/1023.,0.,1.)}

func receive_drop(id:int,key:int,origin:Vector3,velocity:Vector3,stations:Array,fx) -> void:
	if id<=last_drop or key<0 or key>7 or not origin.is_finite() or not velocity.is_finite(): return
	if key>=5:
		if stations[key-5].code!=26: return
		last_drop=id
		var tray:=MeshInstance3D.new()
		tray.mesh=preload("res://models/mortars/vasilek_cassette.res")
		fx.discard(tray,origin,velocity)
		return
	var code:int=stations[site(key)].code
	if code<0 or (key>=3 and code not in Parts.MODULES): return
	last_drop=id
	fx.discard(Cargo.container(code,key,false),origin,velocity)
