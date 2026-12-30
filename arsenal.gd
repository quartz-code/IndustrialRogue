extends RefCounted

const Director=preload("res://director/burmalda.gd")
const Kuzina=preload("res://director/kuzina.gd")
const Shustrik=preload("res://director/shustrik.gd")
const Thistle=preload("res://models/thistle.gd")
const Parts=preload("res://parts.gd")
const MUZZLE:=[.68,1.11,.474,.413]
const STATUS:=["ГОТОВ","СЕКТОР","НАВОДКА","ПИТАНИЕ","ПРЕГРАДА","ПОИСК","НАГРЕВ"]
var stations:Array[Dictionary]=[]
var rockets:Array[Dictionary]=[]
var boom:=0.
var look:=Vector2.ZERO
var trigger:=0
var taps:=0
const STROKE:=[.055,.165,.112,.085]
const RECOVERY:=[.095,.235,.17,.19]
var selected:=0
var servo_delay:=0.
var prior_power:=true
var hit_time:=0.
var damage:=0
var shots:=0
var peak_rockets:=0
signal shot(slot:int,start:Vector3,end:Vector3)
signal explosion(point:Vector3)

func configure(config:Dictionary,modes:=0) -> void:
	stations.clear()
	for i in 3:
		var code:int=config.get(Parts.GUNS[i],-1)
		var chip:bool=config.get(Parts.CONTROLS[i],-1)==22
		var active:=chip and bool(modes&(1<<i))
		stations.append({code=code,chip=chip,auto=active,delay=0.,yaw=0.,pitch=0.,status=0,scan=0.,target=null,cycle=0,burst=0,flash=0.,request=0.,pressed=false})
		if code>=0 and stations[selected].code<0: selected=i

func toggle(slot:int) -> bool:
	if slot<0 or slot>=3 or not stations[slot].chip: return false
	var g:=stations[slot]
	g.auto=not g.auto
	g.burst=0
	g.request=0.
	g.target=null
	g.scan=0.
	return true

static func sector(i:int,v:Vector3) -> bool:
	if v.length_squared()<.001: return false
	var pitch:=v.normalized().y
	if pitch<-.79 or pitch>.68: return false
	if i==0: return true
	var side:=1 if i==2 else -1
	return v.x*side>=-.17*absf(v.z) and v.z<=absf(v.x)*.75

# Conservative collision envelopes in vehicle coordinates. The muzzle may
# clear the roof but still point back through the front edge of the cabin.
const CAB:=AABB(Vector3(-.999,0,-1.415),Vector3(1.998,2.25,1.82))
const BODY:=AABB(Vector3(-1.35,0,-2.015),Vector3(2.7,1.416,4.03))

static func clear_path(i:int,ray:Vector3) -> bool:
	var start:Vector3=Parts.MOUNTS[40+i].pos+Vector3.UP*.225
	var end:=start+ray.normalized()*5.
	return not CAB.intersects_segment(start,end) and not BODY.intersects_segment(start,end)

static func wall(body:Node3D,a:Vector3,b:Vector3) -> Vector3:
	if not body.is_inside_tree() or a.is_equal_approx(b): return b
	var q:=PhysicsRayQueryParameters3D.create(a,b,5)
	if body is CollisionObject3D: q.exclude=[body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_ray(q).get("position",b)

static func center(bot) -> Vector3:
	if bot is Director or bot is Kuzina or bot is Shustrik: return bot.aim_point()
	return bot.position+Vector3.UP*.88

static func contacts(bots:Array,a:Vector3,b:Vector3) -> Array:
	var result:=[]
	for bot in bots:
		if bot is Thistle or bot is Director:
			var point:Vector3=bot.intersection(a,b)
			if point!=Vector3.INF: result.append([a.distance_squared_to(point),bot,point])
			continue
		var p:=center(bot)
		var near:=Geometry3D.get_closest_point_to_segment(p,a,b)
		if p.distance_squared_to(near)<(.95 if bot.heavy else .62):
			if near==b and not wall(bot,near.lerp(a,.01),p).is_equal_approx(p): continue
			result.append([a.distance_squared_to(near),bot,p])
	result.sort_custom(func(x,y): return x[0]<y[0])
	return result

func lock_on(r,body:Node3D,i:int,p:Vector3,reach:float):
	var closest=null
	var best:=reach*reach
	stations[i].blocked=5
	for bot in r.bots:
		var goal:=center(bot)
		var gap:=p.distance_squared_to(goal)
		if gap>=best: continue
		stations[i].blocked=1
		if not sector(i,body.basis.inverse()*(goal-p)): continue
		if not clear_path(i,body.basis.inverse()*(goal-p)): continue
		stations[i].blocked=4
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
			stop=Geometry3D.get_closest_point_to_segment(hits[0][2],m.pos,stop)
		elif m.left>.001 and stop.is_equal_approx(end) and end.y>.02:
			m.pos=end
			continue
		rockets.erase(m)
		explosion.emit(stop)
		for bot in r.bots.duplicate():
			var d:=center(bot).distance_to(stop)
			if (bot is Director or bot is Kuzina or bot is Shustrik) and not hits.is_empty() and bot==hits[0][1]: d=0.
			if d<m.radius and wall(body,stop-m.dir*.04,center(bot)).is_equal_approx(center(bot)):
				hit(r,bot,maxi(1,roundi(m.power*(1.-d/m.radius))),stop)

func step(dt:float,r,body:Node3D) -> void:
	hit_time=maxf(0.,hit_time-dt)
	missiles(dt,r,body)
	var eye:=body.to_global(preload("res://chassis.gd").ZENIT.eye)
	var axis:=body.basis*Basis.from_euler(Vector3(look.y,look.x,0))*Vector3.FORWARD
	if boom>2.9:
		var pivot_eye:=body.to_global(preload("res://driving_view.gd").PIVOT)
		eye=wall(body,pivot_eye,pivot_eye-axis*boom)
	var aim:=eye+axis*100.
	var manual:=false
	for i in stations.size():
		var g:=stations[i]
		if g.code<0: continue
		var pressed:=bool(trigger & (1 if i==0 else 2))
		# A brief click can finish traversing, but never queues a second round.
		g.request=maxf(0.,g.request-dt)
		if pressed and not g.pressed and not g.auto and g.delay<=.09: g.request=.095
		g.pressed=pressed
		g.delay=maxf(0.,g.delay-dt)
		var spec:=Parts.spec(g.code)
		var pivot:Vector3=body.to_global(Parts.MOUNTS[40+i].pos+Vector3.UP*.225)
		var reach:float=spec.reach+r.reach-19.
		var goal:=aim
		g.status=0
		if g.auto:
			if g.chip and not r.systems.weapon_load(dt*Parts.spec(22).energy,dt*Parts.spec(22).thermal):
				g.status=3
				continue
			g.scan-=dt
			if g.scan<=0 or (g.target!=null and (not is_instance_valid(g.target) or g.target.hp<=0)):
				g.target=lock_on(r,body,i,pivot,reach)
				g.scan=.12
			if not is_instance_valid(g.target) or g.target.hp<=0:
				g.status=g.get("blocked",5)
				continue
			goal=center(g.target)
			if pivot.distance_to(goal)>reach:
				g.status=5
				continue
		elif not manual:
			aim=wall(body,eye,aim)
			var picks:=contacts(r.bots,eye,aim)
			if not picks.is_empty(): aim=picks[0][2]
			goal=aim
			manual=true
		var v:=body.basis.inverse()*(goal-pivot)
		if not sector(i,v) or not clear_path(i,v):
			g.status=1
			continue
		var yaw:=atan2(-v.x,-v.z)
		var pitch:=asin(v.normalized().y)
		var travel:float=dt*spec.slew*(1. if g.auto else 2.1)
		g.yaw=rotate_toward(g.yaw,yaw,travel)
		g.pitch=move_toward(g.pitch,pitch,travel)
		if absf(angle_difference(g.yaw,yaw))>.018 or absf(g.pitch-pitch)>.018:
			g.status=2
			continue
		var dir:=body.basis*Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3.FORWARD
		var muzzle:Vector3=pivot+dir*MUZZLE[g.code-18]
		if g.code==21:
			muzzle+=body.basis*Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3(.133 if g.cycle%2 else -.133,.22 if g.cycle%4>=2 else 0.,0)
		if not clear_path(i,body.basis.inverse()*dir) or not wall(body,pivot,muzzle).is_equal_approx(muzzle) or (g.auto and not wall(body,muzzle,goal).is_equal_approx(goal)):
			g.status=4
			continue
		if r.systems.phase==4:
			g.status=6
			continue
		if spec.energy>0 and (r.systems.depleted or r.systems.energy<spec.energy):
			g.status=3
			continue
		if not g.auto and not pressed and g.request<=0:
			if g.delay<=0: g.burst=0
			continue
		if g.delay>.000001 or r.attack_delay>0: continue
		if not r.systems.weapon_load(spec.energy,spec.thermal): continue
		var interval:float=spec.period
		if spec.has("burst"):
			g.burst=(g.burst+1)%spec.burst
			interval=spec.gap if g.burst else spec.period*spec.burst-spec.gap*(spec.burst-1)
		g.delay=interval*r.cooldown/.64*(.5 if r.surge>0 else 1.)*(1.5 if r.systems.phase>=3 else 1.)
		g.request=0.
		g.cycle+=1
		shots+=1
		var power:=maxi(1,roundi(spec.damage*r.power*.1))
		if spec.velocity>0:
			rockets.append({pos=muzzle,dir=dir,speed=spec.velocity,left=reach,power=power,radius=spec.blast})
			peak_rockets=maxi(peak_rockets,rockets.size())
			shot.emit(i,muzzle,muzzle+dir*reach)
			continue
		var endpoint:Vector3=muzzle
		for pellet in spec.pellets:
			var jitter:Vector3=Vector3(randf_range(-1,1),randf_range(-1,1),0)*spec.spread
			var ray:Vector3=(Basis.looking_at(dir)*jitter+dir).normalized()
			if not sector(i,body.basis.inverse()*ray) or not clear_path(i,body.basis.inverse()*ray): continue
			var end:=wall(body,muzzle,muzzle+ray*reach)
			var n:=0
			for pair in contacts(r.bots,muzzle,end):
				var scale:=pow(.82,n)
				if spec.pellets>1: scale*=1.-.75*sqrt(pair[0])/reach
				endpoint=pair[2]
				hit(r,pair[1],maxi(1,roundi(power*scale)),endpoint if pair[1] is Director or pair[1] is Kuzina or pair[1] is Shustrik else muzzle)
				n+=1
				if n>=spec.pierce: break
			if n==0 and endpoint==muzzle: endpoint=end
		if endpoint!=muzzle: shot.emit(i,muzzle,endpoint)

func pose(body:Node3D,dt:float) -> void:
	for i in stations.size():
		var g:=stations[i]
		if g.code<0: continue
		var node:=body.get_node_or_null("Suspension/"+Parts.GUNS[i]) as Node3D
		if not node: continue
		g.flash=maxf(0.,g.flash-dt)
		var pivot:=Vector3.UP*.225
		var frame:=Basis.from_euler(Vector3(g.pitch,g.yaw,0))
		var ring:=node.get_node("Ring") as Node3D
		node.basis=frame
		node.position=Parts.MOUNTS[40+i].pos+pivot-frame*pivot+frame.z*STROKE[g.code-18]*pow(g.flash/RECOVERY[g.code-18],2.)
		ring.transform=node.transform.affine_inverse()*Transform3D(Basis(Vector3.UP,g.yaw),Parts.MOUNTS[40+i].pos)
		if g.chip:
			var chip:=body.get_node_or_null("Suspension/"+Parts.CONTROLS[i]) as Node3D
			if chip:
				chip.basis=frame
				chip.position=node.position+frame*Parts.adapter(g.code)
