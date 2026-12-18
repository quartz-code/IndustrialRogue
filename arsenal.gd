extends RefCounted

const Parts=preload("res://parts.gd")
const MUZZLE:=[.68,1.11,.474,.413]
const STATUS:=["ГОТОВ","СЕКТОР","НАВОДКА","ПИТАНИЕ","ПРЕГРАДА","ПОИСК","НАГРЕВ"]
var stations:Array[Dictionary]=[]
var rockets:Array[Dictionary]=[]
var look:=Vector2.ZERO
var trigger:=0
var selected:=0
var hit_time:=0.
var damage:=0
var shots:=0
signal shot(slot:int,start:Vector3,end:Vector3)
signal explosion(point:Vector3)

func configure(config:Dictionary,modes:=0) -> void:
	stations.clear()
	for i in 3:
		var code:int=config.get(Parts.GUNS[i],-1)
		var chip:bool=config.get(Parts.CONTROLS[i],-1)==22
		var active:=code==18 or (chip and bool(modes&(1<<i)))
		stations.append({code=code,chip=chip,auto=active,delay=0.,yaw=0.,pitch=0.,status=0,scan=0.,target=null,cycle=0,flash=0.})
		if code>=0 and stations[selected].code<0: selected=i

func toggle(slot:int) -> bool:
	if slot<0 or slot>=3 or not stations[slot].chip: return false
	var g:=stations[slot]
	g.auto=not g.auto
	g.target=null
	g.scan=0.
	return true

static func sector(i:int,v:Vector3) -> bool:
	if v.length_squared()<.001: return false
	var pitch:=v.normalized().y
	if pitch<-.79 or pitch>.68: return false
	if i==0: return true
	var side:=1 if i==2 else -1
	return v.x*side>=-.06*absf(v.z) and v.z<=absf(v.x)*.75

static func wall(body:Node3D,a:Vector3,b:Vector3) -> Vector3:
	if not body.is_inside_tree() or a.is_equal_approx(b): return b
	var q:=PhysicsRayQueryParameters3D.create(a,b,1)
	if body is CollisionObject3D: q.exclude=[body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_ray(q).get("position",b)

static func center(bot) -> Vector3:
	return bot.position+Vector3.UP*.88

static func contacts(bots:Array,a:Vector3,b:Vector3) -> Array:
	var result:=[]
	for bot in bots:
		var p:=center(bot)
		var near:=Geometry3D.get_closest_point_to_segment(p,a,b)
		if p.distance_squared_to(near)<(.95 if bot.heavy else .62):
			result.append([a.distance_squared_to(near),bot])
	result.sort_custom(func(x,y): return x[0]<y[0])
	return result

func lock_on(r,body:Node3D,i:int,p:Vector3,reach:float):
	var closest=null
	var best:=reach*reach
	for bot in r.bots:
		var goal:=center(bot)
		var gap:=p.distance_squared_to(goal)
		if gap>=best or not sector(i,body.basis.inverse()*(goal-p)): continue
		if not wall(body,p,goal).is_equal_approx(goal): continue
		best=gap
		closest=bot
	return closest

func hit(r,bot,amount:int,p:Vector3) -> void:
	if bot.hp<=0 or not r.bots.has(bot): return
	damage+=mini(bot.hp,amount)
	hit_time=.14
	r.strike(bot,p,amount)

func missiles(dt:float,r,body:Node3D) -> void:
	for m in rockets.duplicate():
		var length:=minf(dt*m.speed,m.left)
		var end:Vector3=m.pos+m.dir*length
		var stop:=wall(body,m.pos,end)
		var hits:=contacts(r.bots,m.pos,stop)
		m.left-=length
		if not hits.is_empty():
			stop=Geometry3D.get_closest_point_to_segment(center(hits[0][1]),m.pos,stop)
		elif m.left>.001 and stop.is_equal_approx(end) and end.y>.02:
			m.pos=end
			continue
		rockets.erase(m)
		explosion.emit(stop)
		for bot in r.bots.duplicate():
			var d:=center(bot).distance_to(stop)
			if d<m.radius and wall(body,stop-m.dir*.04,center(bot)).is_equal_approx(center(bot)):
				hit(r,bot,maxi(1,roundi(m.power*(1.-d/m.radius))),stop)

func step(dt:float,r,body:Node3D) -> void:
	hit_time=maxf(0.,hit_time-dt)
	missiles(dt,r,body)
	var eye:=body.to_global(Vector3(0,1.65,-.48))
	var axis:=body.basis*Basis.from_euler(Vector3(look.y,look.x,0))*Vector3.FORWARD
	var aim:=wall(body,eye,eye+axis*72.)
	var manual:=false
	for i in stations.size():
		var g:=stations[i]
		if g.code<0: continue
		g.delay=maxf(0.,g.delay-dt)
		var spec:=Parts.spec(g.code)
		var pivot:Vector3=body.to_global(Parts.MOUNTS[40+i].pos+Vector3.UP*.225)
		var reach:float=spec.reach+r.reach-19.
		var goal:=aim
		g.status=0
		if g.auto:
			if g.chip and not r.systems.weapon_load(dt*2.5,dt):
				g.status=3
				continue
			g.scan-=dt
			if g.scan<=0:
				g.target=lock_on(r,body,i,pivot,reach)
				g.scan=.12
			if not is_instance_valid(g.target) or g.target.hp<=0:
				g.status=5
				continue
			goal=center(g.target)
			if pivot.distance_to(goal)>reach:
				g.status=5
				continue
		elif not manual:
			var picks:=contacts(r.bots,eye,aim)
			if not picks.is_empty(): aim=center(picks[0][1])
			goal=aim
			manual=true
		var v:=body.basis.inverse()*(goal-pivot)
		if not sector(i,v):
			g.status=1
			continue
		var yaw:=atan2(-v.x,-v.z)
		var pitch:=asin(v.normalized().y)
		g.yaw=rotate_toward(g.yaw,yaw,dt*spec.slew)
		g.pitch=move_toward(g.pitch,pitch,dt*spec.slew)
		if absf(angle_difference(g.yaw,yaw))>.018 or absf(g.pitch-pitch)>.018:
			g.status=2
			continue
		var dir:=body.basis*Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3.FORWARD
		var muzzle:Vector3=pivot+dir*MUZZLE[g.code-18]
		if g.code==21:
			muzzle+=body.basis*Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3(.133 if g.cycle%2 else -.133,.22 if g.cycle%4>=2 else 0.,0)
		if not wall(body,pivot,muzzle).is_equal_approx(muzzle) or (g.auto and not wall(body,muzzle,goal).is_equal_approx(goal)):
			g.status=4
			continue
		if r.systems.phase==4:
			g.status=6
			continue
		if spec.energy>0 and (r.systems.depleted or r.systems.energy<spec.energy):
			g.status=3
			continue
		if g.delay>0 or r.attack_delay>0 or (not g.auto and not (trigger & (1 if i==0 else 2))): continue
		if not r.systems.weapon_load(spec.energy,spec.thermal): continue
		g.delay=spec.period*r.cooldown/.64*(.5 if r.surge>0 else 1.)*(1.5 if r.systems.phase>=3 else 1.)
		g.cycle+=1
		shots+=1
		var power:=maxi(1,roundi(spec.damage*r.power*.1))
		if spec.velocity>0:
			rockets.append({pos=muzzle,dir=dir,speed=spec.velocity,left=reach,power=power,radius=spec.blast})
			shot.emit(i,muzzle,muzzle+dir*reach)
			continue
		var endpoint:Vector3=muzzle+dir*reach
		for pellet in spec.pellets:
			var jitter:Vector3=Vector3(randf_range(-1,1),randf_range(-1,1),0)*spec.spread
			var ray:Vector3=(Basis.looking_at(dir)*jitter+dir).normalized()
			if not sector(i,body.basis.inverse()*ray): continue
			var end:=wall(body,muzzle,muzzle+ray*reach)
			var n:=0
			for pair in contacts(r.bots,muzzle,end):
				var scale:=pow(.82,n)
				if spec.pellets>1: scale*=1.-.75*sqrt(pair[0])/reach
				endpoint=center(pair[1])
				hit(r,pair[1],maxi(1,roundi(power*scale)),muzzle)
				n+=1
				if n>=spec.pierce: break
			if n==0 and pellet==0: endpoint=end
		shot.emit(i,muzzle,endpoint)

func pose(body:Node3D,dt:float) -> void:
	for i in stations.size():
		var g:=stations[i]
		if g.code<0: continue
		var node:=body.get_node_or_null("Suspension/"+Parts.GUNS[i]) as Node3D
		if not node: continue
		g.flash=maxf(0.,g.flash-dt)
		var pivot:=Vector3.UP*.225
		var frame:=Basis.from_euler(Vector3(g.pitch,g.yaw,0))
		node.basis=frame
		node.position=Parts.MOUNTS[40+i].pos+pivot-frame*pivot+frame.z*g.flash*.55
		if g.chip:
			var chip:=body.get_node_or_null("Suspension/"+Parts.CONTROLS[i]) as Node3D
			if chip:
				chip.basis=frame
				chip.position=node.position+frame*Vector3(0,.435,.14)
