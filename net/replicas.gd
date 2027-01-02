extends RefCounted
# Reliable membership changes, separate replaceable position batches.
const Yard=preload("res://models/scrapyard.gd")
const Run=preload("res://run.gd")
const Driver=preload("res://net/driver.gd")
const LOOT_BIT:=1<<30
var bots:Dictionary={}
var loot:Dictionary={}
var flags:=-1
var field:Run
var peak_bytes:=0

func _init(world:Run) -> void:
	field=world

# 13 bits yaw, 2 phase, 8 hull, 1 stun, 7 timer (1/60 s). Same 12 B per bot.
static func pack_bot(b:Run.Bot) -> int:
	var yaw:=roundi((wrapf(b.rotation.y,-PI,PI)+PI)*1000.)
	var timer:=clampi(roundi(b.remaining*60.),0,127)
	# Boss hull is a ratio. The sign bit distinguishes gun fire from a ram.
	var hull:=b.hp
	if b is Run.Thistle:
		hull=ceili(255.*b.hp/b.hull)
		if b.shooting: yaw|=1<<31
	return yaw|(b.phase<<13)|(hull<<15)|(int(b.stun>0)<<23)|(timer<<24)

func sync(link) -> void:
	send_rounds(link)
	var state:=int(field.plan!=null)<<3
	for i in 3:
		if field.cases[i]: state|=1<<i
	var wave:=PackedInt32Array()
	var changes:=PackedInt32Array()
	var removed:=PackedInt32Array()
	var seen:={}
	for b in field.bots:
		var id:int=b.get_meta("serial")
		seen[id]=true
		if not bots.has(id):
			bots[id]=b
			var kind:=int(b.heavy)
			if b is Run.Thistle: kind=2+(b.rank-1)*4+b.crew-1
			changes.append_array([id,kind,point(b.position)])
		wave.append_array([id,point(b.position),pack_bot(b)])
	for id in bots.keys():
		if not seen.has(id):
			removed.append_array([-id,0,0])
			bots.erase(id)
	# Free slots before adding replacements at the population cap.
	changes=removed+changes
	seen.clear()
	var gears:=PackedInt32Array()
	for obj in field.drops:
		var id:int=obj.get_meta("serial")
		seen[id]=true
		if not loot.has(id):
			loot[id]=obj
			changes.append_array([LOOT_BIT+id,0,point(obj.position)])
		gears.append_array([id,point(obj.position)])
	for id in loot.keys():
		if not seen.has(id):
			changes.append_array([-LOOT_BIT-id,0,0])
			loot.erase(id)
	if not changes.is_empty() or state!=flags:
		flags=state
		link.send("inventory",[link.uid,state,changes])
	if wave.size() or gears.size():
		peak_bytes=maxi(peak_bytes,(wave.size()+gears.size())*4)
		link.send("positions",[link.uid,wave,gears])

static func point(p:Vector3) -> int:
	return (roundi((clampf(p.x,-Yard.WALL,Yard.WALL)+Yard.LIMIT)*100)<<16)|roundi((clampf(p.z,-Yard.WALL,Yard.WALL)+Yard.LIMIT)*100)
static func unpack(v:int) -> Vector3:
	return Vector3(clampf((v>>16)*.01-Yard.LIMIT,-Yard.WALL,Yard.WALL),0,clampf((v&65535)*.01-Yard.LIMIT,-Yard.WALL,Yard.WALL))

func change(state:int,changes:PackedInt32Array) -> void:
	if state<0 or state>15 or changes.size()%3 or changes.size()>6*(Run.LIMIT+Run.MAX_DROPS): return
	if not state&8 and field.plan:
		field.plan.queue_free()
		field.plan=null
	for i in 3:
		if not state&(1<<i) and field.cases[i]:
			field.cases[i].queue_free()
			field.cases[i]=null
	for i in range(0,changes.size(),3):
		var code:=changes[i]
		var item:=absi(code)>=LOOT_BIT
		var id:=absi(code)-(LOOT_BIT if item else 0)
		var store:=loot if item else bots
		if id<1 or id>=LOOT_BIT: continue
		if code<0:
			if store.has(id):
				store[id].queue_free()
				store.erase(id)
			continue
		if store.has(id) or store.size()>=(Run.MAX_DROPS if item else Run.LIMIT): continue
		var p:=unpack(changes[i+2])
		if field.yard: p=Yard.on_ground(p)
		if item:
			var gear:=field.art.model(field,"cog",p+Vector3.UP*.58)
			gear.rotation.z=PI/4
			loot[id]=gear
		else:
			var kind:=changes[i+1]
			if kind<0 or kind>=2+4*Run.Thistle.MAX_RANK: continue
			var b:Run.Bot=Run.Thistle.new() if kind>=2 else Run.Bot.new()
			field.add_child(b)
			b.yard=field.yard
			if b is Run.Thistle:
				b.deploy(field.art,1+((kind-2)>>2),1+(kind-2)%4)
				field.boss_arrived.emit(b.rank)
			else:
				b.setup(field.art,kind==1,20,id-1)
			b.position=p
			bots[id]=b

func update(wave:PackedInt32Array,gears:PackedInt32Array) -> void:
	if wave.size()>3*Run.LIMIT or wave.size()%3 or gears.size()>2*Run.MAX_DROPS or gears.size()%2: return
	for i in range(0,wave.size(),3):
		var b:Run.Bot=bots.get(wave[i])
		if not b: continue
		var data:=wave[i+2]
		b.set_meta("dest",unpack(wave[i+1]))
		var yaw:=(data&8191)*.001-PI
		var stage:=(data>>13)&3
		if stage==Run.Bot.Phase.WINDUP and b.phase!=stage:
			field.warning.emit(b.position,b.heavy)
		if b is Run.Thistle:
			b.shooting=(data & (1<<31))!=0
			if b.shooting and stage==Run.Bot.Phase.STRIKE and stage!=b.phase:
				field.boss_fired.emit(b.position)
		b.phase=stage
		b.remaining=float((data>>24)&127)/60.
		b.set_meta("yaw",yaw)
		if stage!=Run.Bot.Phase.CHASE: b.rotation.y=yaw
		b.stun=float((data>>23)&1)
		var hp:=(data>>15)&255
		if b is Run.Thistle: hp=roundi(hp*b.hull/255.)
		if b.hp>hp:
			b.impact()
			field.spark.emit(b.position)
		b.hp=hp
	for i in range(0,gears.size(),2):
		if loot.has(gears[i]):
			var p:=unpack(gears[i+1])
			loot[gears[i]].set_meta("dest",Yard.on_ground(p,.58) if field.yard else p+Vector3.UP*.58)

func animate(dt:float,eye:Vector3) -> void:
	var w:=1.-exp(-dt*20.)
	for b:Run.Bot in bots.values():
		var before:=b.position
		var destination:Vector3=b.get_meta("dest",before)
		var next:=before.lerp(destination,w if b.phase!=Run.Bot.Phase.STRIKE else 1.)
		b.position=Yard.fit_bot(before,next,b.clearance) if field.yard else next
		b.rotation.y=lerp_angle(b.rotation.y,b.get_meta("yaw",b.rotation.y),w)
		b.replica(dt,b.position.distance_to(before),eye.distance_to(b.position))
	for g:Node3D in loot.values():
		g.rotate_y(dt*3)
		g.position=g.position.lerp(g.get_meta("dest",g.position),w)

# Channel 5 is visual only. Replace the whole set at 20 Hz, so a dropped
# update cannot permanently lose a rocket or leave one after impact.
const ROUND_WORDS:=7
const MAX_ROUNDS:=40
var had_rounds:=false
var round_tick:=-1
var round_age:=0.

func send_rounds(link) -> void:
	var data:=PackedFloat32Array()
	for d:Driver in link.crew.values():
		if d.left or not d.run.guns.special_roof(): continue
		for m in d.run.guns.rockets:
			if m.kind==0: continue
			if data.size()>=MAX_ROUNDS*ROUND_WORDS: break
			var velocity:Vector3=m.dir*m.speed
			var point:Vector3=m.pos
			var tag:int=16+d.slot if m.kind==4 else d.slot*4+m.kind
			data.append_array(PackedFloat32Array([tag,point.x,point.y,point.z,
				velocity.x,velocity.y,velocity.z]))
	if had_rounds or not data.is_empty():
		link.send("projectiles",[link.uid,link.tick,data])
	had_rounds=not data.is_empty()

func receive_rounds(stamp:int,data:PackedFloat32Array,crew:Dictionary) -> void:
	if stamp<=round_tick or data.size()>MAX_ROUNDS*ROUND_WORDS or data.size()%ROUND_WORDS: return
	for value in data:
		if not is_finite(value) or absf(value)>1000.: return
	var owners:Dictionary={}
	for d:Driver in crew.values():
		if d.run.guns.special_roof():
			owners[d.slot]=d
			d.run.guns.rockets.clear()
	round_tick=stamp
	round_age=0.
	had_rounds=not data.is_empty()
	for i in range(0,data.size(),ROUND_WORDS):
		var tag:=int(data[i])
		var owner:Driver=owners.get(tag-16 if tag>=16 else tag>>2)
		var kind:=4 if tag>=16 else tag&3
		if not owner or owner.left or kind==0 or (kind==4 and owner.run.guns.mortars.is_empty()) or (kind!=4 and not owner.run.guns.has_module()): continue
		var point:=Vector3(data[i+1],data[i+2],data[i+3])
		var velocity:=Vector3(data[i+4],data[i+5],data[i+6])
		owner.run.guns.rockets.append({pos=point,dir=velocity.normalized(),speed=velocity.length(),kind=kind})

func advance_rounds(dt:float,crew:Dictionary) -> void:
	if not had_rounds: return
	round_age+=dt
	for d:Driver in crew.values():
		if not d.run.guns.special_roof(): continue
		if round_age>=.25:
			d.run.guns.rockets.clear()
		elif round_age<=.1:
			for m in d.run.guns.rockets:
				m.pos+=m.dir*m.speed*dt
	if round_age>=.25: had_rounds=false
