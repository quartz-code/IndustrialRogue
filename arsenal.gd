extends RefCounted

const Director=preload("res://director/burmalda.gd")
const Thistle=preload("res://models/thistle.gd")
const Parts=preload("res://parts.gd")
const Turret=preload("res://models/turret.gd")
const Sight=preload("res://targeting.gd")
var sight:=Sight.new()
var last_lock_sound:=Sight.State.IDLE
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

const Mortar=preload("res://mortar.gd")
var mortars:Dictionary[int,Mortar]={}
var active_set:=1
const Supply=preload("res://supply.gd")
var supply:=Supply.new()

func select_set(group:int) -> void:
	if active_set==group or mortars.is_empty() or group not in [1,2]: return
	cancel_requests()
	clear_lock()
	active_set=group
	for i in stations.size():
		if stations[i].code>=0 and mortars.has(i)==(group==2):
			selected=i
			return

const Chassis=preload("res://chassis.gd")
var layout:Dictionary=Parts.MOUNTS
var driver_eye:Vector3=Chassis.ZENIT.eye
var envelope:AABB

func configure(config:Dictionary,modes:=0,model:Dictionary=Chassis.ZENIT,drones:=1) -> void:
	if is_instance_valid(supply.rig.root): supply.rig.root.queue_free()
	supply=Supply.new(drones)
	layout=model.mounts
	driver_eye=model.eye
	var size:Vector3=model.bounds
	envelope=AABB(Vector3(-size.x*.5,0,-size.z*.5),size) if model.id!="zenit" else AABB()
	stations.clear()
	selected=0
	rockets.clear()
	sight=Sight.new()
	last_lock_sound=Sight.State.IDLE
	for i in 3:
		var code:int=config.get(Parts.GUNS[i],-1)
		var chip:bool=config.get(Parts.CONTROLS[i],-1)==22
		var active:=chip and bool(modes&(1<<i))
		stations.append({code=code,chip=chip,auto=active,delay=0.,yaw=0.,pitch=0.,status=0,scan=0.,target=null,cycle=0,burst=0,flash=0.,request=0.,pressed=false})
		if code>=0 and code not in Parts.MORTARS: stations[i].ammo=Parts.spec(code).magazine
		if code>=0 and stations[selected].code<0: selected=i
	active_set=1
	mortars.clear()
	for i in stations.size():
		if stations[i].code in Parts.MORTARS:
			mortars[i]=Mortar.new(stations[i].code,i)
			stations[i].pitch=1.03 if mortars[i].heavy else .85
	if not mortars.is_empty():
		for i in stations.size():
			if stations[i].code>=0 and not mortars.has(i):
				selected=i
				break
		if mortars.has(selected): select_set(2)
	if has_module():
		var g:=stations[0]
		var spec:=Parts.spec(g.code)
		g.merge({ammo=spec.magazine,secondary_ammo=spec.secondary.magazine,secondary_delay=0.,
			secondary_request=0.,secondary_pressed=false,secondary_flash=0.,arc_pitch=.24})
		sight.setup(g)

func has_module() -> bool:
	return not stations.is_empty() and stations[0].code in Parts.MODULES

func special_roof() -> bool:
	return not mortars.is_empty() or has_module()

func atgm_command(cancel:bool) -> void:
	if active_set==1 and has_module(): sight.command(stations[0],cancel)

func clear_lock() -> void:
	if has_module(): sight.clear(stations[0])

func cancel_requests() -> void:
	taps=0
	trigger=0
	sight.launch_requested=false
	for g in stations:
		g.request=0.
		g.pressed=false
	if has_module():
		stations[0].secondary_request=0.
		stations[0].secondary_pressed=false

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

func pivot_offset(code:int) -> Vector3:
	if code in Parts.MODULES: return Turret.pivot(code)
	return Vector3.UP*(.576 if code==27 else .225)

func clear_path(i:int,ray:Vector3) -> bool:
	var start:Vector3=layout[40+i].pos+pivot_offset(stations[i].code)
	var end:=start+ray.normalized()*5.
	if envelope.has_volume(): return not envelope.intersects_segment(start,end)
	return not CAB.intersects_segment(start,end) and not BODY.intersects_segment(start,end)

static func wall(body:Node3D,a:Vector3,b:Vector3) -> Vector3:
	if not body.is_inside_tree() or a.is_equal_approx(b): return b
	var q:=PhysicsRayQueryParameters3D.create(a,b,5)
	if body is CollisionObject3D: q.exclude=[body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_ray(q).get("position",b)

static func center(bot) -> Vector3:
	if bot is Director: return bot.aim_point()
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

# Secondary shots and guided rounds share the existing rocket list, cover
# checks, damage accounting and explosions. Only a simulator calls this.
func projectile(r,slot:int,start:Vector3,dir:Vector3,spec:Dictionary,kind:int,target:Node3D=null) -> void:
	var power:=maxi(1,roundi(spec.damage*r.power*.1))
	rockets.append({pos=start,dir=dir,speed=spec.velocity,left=spec.reach*(1.25 if kind==3 else 1.),power=power,
		radius=spec.blast,kind=kind,target=target})
	if kind==3: rockets.back().straight_left=spec.straight_time
	peak_rockets=maxi(peak_rockets,rockets.size())
	shots+=1
	shot.emit(slot,start,start+dir*spec.reach)

const ATGM_TURN_RATE:=4.0 # radians per second
const ATGM_RESPONSE:=10.0

static func _guided_direction(current:Vector3,desired:Vector3,dt:float) -> Vector3:
	if desired.is_zero_approx(): return current
	var angle:=current.angle_to(desired)
	if angle<.00001: return desired
	# Ease small corrections and bound the turn even when the target passes behind.
	var turn:=minf(ATGM_TURN_RATE*dt,angle*(1.-exp(-ATGM_RESPONSE*dt)))
	var axis:=current.cross(desired)
	if axis.is_zero_approx():
		axis=current.cross(Vector3.UP if absf(current.y)<.99 else Vector3.RIGHT)
	return current.rotated(axis.normalized(),turn).normalized()

func launch_mine(slot:int,r,start:Vector3,point:Vector3,spec:Dictionary) -> void:
	var dir:Vector3=start.direction_to(Mortar.arc(start,point,spec.arc,.01))
	rockets.append({pos=start,start=start,goal=point,age=0.,duration=spec.flight,peak=spec.arc,
		dir=dir,speed=0.,left=0.,kind=Mortar.SHELL,radius=spec.blast,power=maxi(1,roundi(spec.damage*r.power*.1))})
	shots+=1
	peak_rockets=maxi(peak_rockets,rockets.size())
	shot.emit(slot,start,start+dir)

func missiles(dt:float,r,body:Node3D) -> void:
	for m in rockets.duplicate():
		var kind:int=m.get("kind",0)
		var step_time:=dt
		if kind==Mortar.SHELL:
			m.age=minf(m.duration,m.age+dt)
			var next:=Mortar.arc(m.start,m.goal,m.peak,m.age/m.duration)
			var length:float=m.pos.distance_to(next)
			m.dir=m.pos.direction_to(next)
			m.speed=length/maxf(.000001,dt)
			m.left=length+(1. if m.age<m.duration else 0.)
		elif kind==3:
			# The round retains its own target even if the player changes aim.
			if not is_instance_valid(m.target) or m.target.is_queued_for_deletion() or m.target.hp<=0 or not r.bots.has(m.target):
				rockets.erase(m)
				continue
			# Split a tick crossing the phase boundary. Both segments can hit cover.
			if m.straight_left>0.:
				var straight:=minf(dt,m.straight_left)
				m.straight_left-=straight
				if not _advance_round(m,kind,straight,r,body): continue
				step_time-=straight
				if step_time<=1.e-8: continue
			var pos:Vector3=m.pos
			m.dir=_guided_direction(m.dir,pos.direction_to(center(m.target)),step_time)
		elif kind==2:
			var velocity:Vector3=m.dir*m.speed
			velocity.y-=dt*m.gravity
			m.speed=velocity.length()
			m.dir=velocity.normalized()
		_advance_round(m,kind,step_time,r,body)

# Only a contact along the actual path, terrain or exhausted range ends the flight.
func _advance_round(m:Dictionary,kind:int,dt:float,r,body:Node3D) -> bool:
	var length:=minf(dt*m.speed,m.left)
	var end:Vector3=m.pos+m.dir*length
	var stop:=wall(body,m.pos,end)
	var hits:=contacts(r.bots,m.pos,stop)
	m.left-=length
	if not hits.is_empty():
		stop=Geometry3D.get_closest_point_to_segment(hits[0][2],m.pos,stop)
	elif m.left>.001 and stop.is_equal_approx(end):
		var ground:float=r.Yard.height(end.x,end.z) if kind!=0 and r.yard else 0.
		if end.y>ground+.02:
			m.pos=end
			return true
	rockets.erase(m)
	explosion.emit(stop)
	for bot in r.bots.duplicate():
		var d:=center(bot).distance_to(stop)
		if kind==Mortar.SHELL:
			d=Vector2(bot.position.x-stop.x,bot.position.z-stop.z).length()
		if (bot is Director or kind!=0) and not hits.is_empty() and bot==hits[0][1]: d=0.
		if d<m.radius and wall(body,stop-m.dir*.04,center(bot)).is_equal_approx(center(bot)):
			hit(r,bot,maxi(1,roundi(m.power*(1.-d/m.radius))),stop)
	return false

func _magazines(dt:float,g:Dictionary) -> void:
	if g.ammo>0: g.delay=maxf(0.,g.delay-dt)
	if g.secondary_ammo>0: g.secondary_delay=maxf(0.,g.secondary_delay-dt)
	var down:=active_set==1 and bool(trigger&2)
	g.secondary_request=maxf(0.,g.secondary_request-dt)
	if down and not g.secondary_pressed and g.secondary_delay<=.09: g.secondary_request=.16
	g.secondary_pressed=down

func _secondary(r,body:Node3D,g:Dictionary,goal:Vector3,pivot:Vector3,spec:Dictionary) -> void:
	if g.secondary_delay>0. or g.secondary_ammo<=0 or r.attack_delay>0.: return
	if not g.secondary_pressed and g.secondary_request<=0.: return
	if r.systems.phase==4 or r.hp<=0: return
	var arc:bool=g.code==24
	var pitch:float=g.arc_pitch if arc else g.pitch
	var start:=body.to_global(layout[40].pos+Turret.muzzle(g.code,1,g.yaw,pitch))
	if not wall(body,pivot,start).is_equal_approx(start):
		g.status=4
		return
	if not r.systems.weapon_load(spec.energy,spec.thermal):
		g.status=3
		return
	var dir:=body.basis*Basis.from_euler(Vector3(pitch,g.yaw,0))*Vector3.FORWARD
	g.secondary_ammo-=1
	g.secondary_delay=spec.reload if g.secondary_ammo==0 else _interval(r,spec.period)
	g.secondary_request=0.
	projectile(r,3,start,dir,spec,2 if arc else 1)
	if arc:
		# A short, visible game arc terminating near the cursor, capped at AGS range.
		var delta:Vector3=(goal-start).limit_length(spec.reach)
		var time:=maxf(.14,Vector2(delta.x,delta.z).length()/maxf(1.,spec.velocity*cos(pitch)))
		var shell:=rockets.back() as Dictionary
		shell.gravity=maxf(1.,2.*(dir.y*spec.velocity*time-delta.y)/(time*time))
		shell.left=spec.reach*1.35

func _interval(r,period:float) -> float:
	return period*r.cooldown/.64*(.5 if r.surge>0 else 1.)*(1.5 if r.systems.phase>=3 else 1.)

static func reticle(body:Node3D,bots:Array,eye:Vector3,end:Vector3) -> Vector3:
	var point:=wall(body,eye,end)
	var picks:=contacts(bots,eye,point)
	return point if picks.is_empty() else picks[0][2]

func step(dt:float,r,body:Node3D) -> void:
	hit_time=maxf(0.,hit_time-dt)
	missiles(dt,r,body)
	var eye:=body.to_global(driver_eye)
	var axis:=body.basis*Basis.from_euler(Vector3(look.y,look.x,0))*Vector3.FORWARD
	if boom>2.9:
		var pivot_eye:=body.to_global(preload("res://driving_view.gd").pivot(self))
		eye=wall(body,pivot_eye,pivot_eye-axis*boom)
	var aim:=eye+axis*100.
	var module:=has_module()
	if r.hp>0: supply.step(dt,self,body)
	if module:
		_magazines(dt,stations[0])
		if r.hp>0 and not supply.busy(0):
			sight.update(dt,self,r,body,stations[0],eye,axis)
		else:
			if not supply.jobs.has(4): sight.advance_reload(dt,stations[0])
			clear_lock()
	var manual:=false
	for i in stations.size():
		var g:=stations[i]
		if g.code<0: continue
		if supply.busy(i):
			g.request=0.
			g.pressed=false
			if mortars.has(i): mortars[i].recoil=maxf(0.,mortars[i].recoil-dt)
			continue
		if mortars.has(i):
			if active_set==2 and not manual:
				aim=reticle(body,r.bots,eye,aim)
				manual=true
			mortars[i].step(dt,self,r,body,g,aim,active_set==2 and bool(trigger & (1 if i==0 else 2)))
			continue
		var twin:=module and i==0
		if active_set==2:
			if not twin and g.ammo>0: g.delay=maxf(0.,g.delay-dt)
			continue
		var pressed:=bool(trigger & (1 if i==0 else (4 if special_roof() else 2)))
		# A brief click can finish traversing, but never queues a second round.
		g.request=maxf(0.,g.request-dt)
		if pressed and not g.pressed and (not g.auto or twin) and g.delay<=.09: g.request=.16 if twin else .095
		g.pressed=pressed
		if not twin and g.ammo>0: g.delay=maxf(0.,g.delay-dt)
		var spec:=Parts.spec(g.code)
		var offset:=pivot_offset(g.code)
		var pivot:Vector3=body.to_global(layout[40+i].pos+offset)
		var reach:float=spec.reach+r.reach-19.
		var goal:=aim
		g.status=0
		# Manual input takes priority. The fire controller never spends a
		# secondary round or an ATGM, including during automatic bursts.
		var automatic:bool=g.auto and not (twin and (pressed or g.secondary_pressed or g.secondary_request>0. or g.request>0.))
		if automatic:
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
			aim=reticle(body,r.bots,eye,aim)
			goal=aim
			manual=true
		var v:=body.basis.inverse()*(goal-pivot)
		if not sector(i,v) or not clear_path(i,v):
			g.status=1
			continue
		var yaw:=atan2(-v.x,-v.z)
		var pitch:=asin(v.normalized().y)
		var travel:float=dt*spec.slew*(1. if automatic else 2.1)
		g.yaw=rotate_toward(g.yaw,yaw,travel)
		g.pitch=move_toward(g.pitch,pitch,travel)
		if absf(angle_difference(g.yaw,yaw))>.018 or absf(g.pitch-pitch)>.018:
			g.status=2
			continue
		var dir:=body.basis*Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3.FORWARD
		var muzzle:Vector3
		if twin:
			g.arc_pitch=clampf(g.pitch+.28,.20,1.28)
			_secondary(r,body,g,goal,pivot,spec.secondary)
			if not (pressed or automatic or g.request>0.) or g.ammo<=0: continue
			muzzle=body.to_global(layout[40].pos+Turret.muzzle(g.code,0,g.yaw,g.pitch))
		else:
			if g.ammo<=0: continue
			muzzle=pivot+dir*(1.12 if g.code==27 else MUZZLE[g.code-18])
		if g.code==21:
			muzzle+=body.basis*Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3(.133 if g.cycle%2 else -.133,.22 if g.cycle%4>=2 else 0.,0)
		if not clear_path(i,body.basis.inverse()*dir) or not wall(body,pivot,muzzle).is_equal_approx(muzzle) or (automatic and not wall(body,muzzle,goal).is_equal_approx(goal)):
			g.status=4
			continue
		if r.systems.phase==4:
			g.status=6
			continue
		if spec.energy>0 and (r.systems.depleted or r.systems.energy<spec.energy):
			g.status=3
			continue
		if not automatic and not pressed and g.request<=0:
			if g.delay<=0: g.burst=0
			continue
		if g.delay>.000001 or r.attack_delay>0: continue
		if not r.systems.weapon_load(spec.energy,spec.thermal): continue
		var interval:float=spec.period
		if spec.has("burst"):
			g.burst=(g.burst+1)%spec.burst
			interval=spec.gap if g.burst else spec.period*spec.burst-spec.gap*(spec.burst-1)
		g.delay=_interval(r,interval)
		g.ammo-=1
		if g.ammo==0: g.delay=spec.reload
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
				hit(r,pair[1],maxi(1,roundi(power*scale)),endpoint if pair[1] is Director else muzzle)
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
		if mortars.has(i):
			mortars[i].pose(node,g)
			continue
		if g.code in Parts.MODULES:
			g.secondary_flash=maxf(0.,g.secondary_flash-dt)
			Turret.pose(node,g,dt)
			continue
		if g.code==27:
			node.get_node("Traverse").rotation.y=g.yaw-PI/2
			node.get_node("Traverse/Elevation").rotation.z=-g.pitch
			continue
		var pivot:=Vector3.UP*.225
		var frame:=Basis.from_euler(Vector3(g.pitch,g.yaw,0))
		var ring:=node.get_node("Ring") as Node3D
		node.basis=frame
		node.position=layout[40+i].pos+pivot-frame*pivot+frame.z*STROKE[g.code-18]*pow(g.flash/RECOVERY[g.code-18],2.)
		ring.transform=node.transform.affine_inverse()*Transform3D(Basis(Vector3.UP,g.yaw),layout[40+i].pos)
		if g.chip:
			var chip:=body.get_node_or_null("Suspension/"+Parts.CONTROLS[i]) as Node3D
			if chip:
				chip.basis=frame
				chip.position=node.position+frame*Parts.adapter(g.code)
	if body.has_node("Suspension"): supply.rig.pose(body,self,dt)
