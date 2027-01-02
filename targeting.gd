extends RefCounted
## One optical channel per roof. Only the simulator owns the target reference.
## Clients receive the serial, world marker and pose, never an object reference.
const Parts=preload("res://parts.gd")
const Turret=preload("res://models/turret.gd")
const SPEC=Parts.ATGM
enum State { IDLE, SEARCH, TRACK, READY, LOST, RELOAD, EMPTY }
const CONE_COS:=.96126 # 16 degrees from the centre of the current view
const SCAN_PERIOD:=.07
const SLEW:=5.8
var target:Node3D
var search_left:=0.
var scan_delay:=0.
var lost_left:=0.
var launch_requested:=false

func setup(g:Dictionary) -> void:
	g.missiles=SPEC.rounds
	g.missile_delay=0.
	g.optic_yaw=0.
	g.optic_pitch=0.
	clear(g)

func clear(g:Dictionary) -> void:
	launch_requested=false
	target=null
	g.lock_id=0
	g.lock_progress=0.
	g.lock_point=Vector3.ZERO
	g.lock_state=State.RELOAD if g.missile_delay>0. else (State.EMPTY if g.missiles<=0 else State.IDLE)

static func reload_duration(count:int) -> float:
	return SPEC.refill if count==0 else SPEC.reload

func spent_round(g:Dictionary) -> void:
	g.missiles-=1
	g.missile_delay=reload_duration(g.missiles)
	clear(g)

func advance_reload(dt:float,g:Dictionary) -> void:
	if g.lock_state!=State.RELOAD: return
	if g.missiles==0:
		# The final handoff belongs to the supply queue.
		g.missile_delay=maxf(SPEC.service,g.missile_delay-dt)
		return
	g.missile_delay=maxf(0.,g.missile_delay-dt)
	if g.missile_delay>1.e-8: return
	g.missile_delay=0.
	clear(g)

func command(g:Dictionary,cancel:bool) -> void:
	if cancel:
		clear(g)
	elif g.lock_state==State.READY:
		# Never buffer a click made before the sight confirmed the lock.
		launch_requested=true
	elif g.lock_state in [State.IDLE,State.LOST] and g.missile_delay<=0 and g.missiles>0:
		g.lock_state=State.SEARCH
		search_left=SPEC.search_time
		# Keep search visible for at least one network snapshot.
		scan_delay=.10

func lost(g:Dictionary) -> void:
	clear(g)
	g.lock_state=State.LOST
	lost_left=1.15

func _visible(guns,body:Node3D,origin:Vector3,p:Vector3) -> bool:
	var ray:=p-origin
	return ray.length_squared()<=SPEC.reach*SPEC.reach and guns.sector(0,body.basis.inverse()*ray) and guns.wall(body,origin,p).is_equal_approx(p)

func _search(guns,r,body:Node3D,origin:Vector3,eye:Vector3,axis:Vector3) -> void:
	# Aim matters more than distance. The optical head must also see the target
	# when the third-person camera can look over a wall.
	var best:=CONE_COS
	for bot in r.bots:
		if not is_instance_valid(bot) or bot.hp<=0 or bot.is_queued_for_deletion(): continue
		var point:Vector3=guns.center(bot)
		var score:=axis.dot(eye.direction_to(point))
		if score<=best or not _visible(guns,body,origin,point): continue
		if not guns.wall(body,eye,point).is_equal_approx(point): continue
		best=score
		target=bot

func update(dt:float,guns,r,body:Node3D,g:Dictionary,eye:Vector3,axis:Vector3) -> void:
	var fire:=launch_requested
	launch_requested=false
	advance_reload(dt,g)
	if g.lock_state==State.LOST:
		lost_left-=dt
		if lost_left<=0: clear(g)
	var roof:Vector3=guns.layout[40].pos
	var origin:=body.to_global(roof+Turret.optic(g.code,g.yaw))
	var yaw:float=g.yaw
	var pitch:=0.
	if g.lock_state==State.SEARCH:
		search_left-=dt
		scan_delay-=dt
		yaw=atan2(-axis.x,-axis.z)-body.rotation.y+.18*sin(8.*search_left)
		if scan_delay<=0:
			_search(guns,r,body,origin,eye,axis)
			scan_delay=SCAN_PERIOD
		if is_instance_valid(target):
			g.lock_id=int(target.get_meta("serial",0))
			g.lock_state=State.TRACK
		elif search_left<=0:
			lost(g)
	if g.lock_state in [State.TRACK,State.READY]:
		if not is_instance_valid(target) or target.is_queued_for_deletion() or not r.bots.has(target) or target.get("hp")<=0:
			lost(g)
			return
		var goal:Vector3=guns.center(target)
		if not _visible(guns,body,origin,goal):
			lost(g)
			return
		g.lock_point=goal
		var dir:=body.basis.inverse()*origin.direction_to(goal)
		yaw=atan2(-dir.x,-dir.z)
		pitch=asin(clampf(dir.y,-1.,1.))
		if absf(angle_difference(g.optic_yaw,yaw))<.055 and absf(pitch-g.optic_pitch)<.055:
			g.lock_progress=minf(1.,g.lock_progress+dt/SPEC.lock_time)
		elif g.lock_state==State.READY:
			lost(g)
			return
		var muzzle:=body.to_global(roof+Turret.muzzle(g.code,2,g.yaw,g.pitch))
		var pivot:=body.to_global(roof+Turret.pivot(g.code))
		var clear_path:bool=guns.wall(body,pivot,muzzle).is_equal_approx(muzzle) and guns.wall(body,muzzle,goal).is_equal_approx(goal)
		if g.lock_progress>=1. and clear_path and r.systems.phase!=4 and not r.systems.depleted and r.systems.energy>=SPEC.energy:
			g.lock_state=State.READY
			if fire and r.hp>0 and r.systems.weapon_load(SPEC.energy,SPEC.thermal):
				var launch_axis:=body.global_basis*Turret.launch_direction(g.code,g.yaw,g.pitch)
				guns.projectile(r,4,muzzle,launch_axis.normalized(),SPEC,3,target)
				spent_round(g)
		elif not clear_path and g.lock_state==State.READY:
			lost(g)
			return
		else:
			g.lock_state=State.TRACK
	g.optic_yaw=rotate_toward(g.optic_yaw,yaw,SLEW*dt)
	g.optic_pitch=move_toward(g.optic_pitch,pitch,SLEW*dt)
