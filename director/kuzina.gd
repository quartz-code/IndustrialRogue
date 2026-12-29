extends "res://director/yard_thistle.gd"
## Keep the steering proxy on the asphalt. Rays, weapons and effects use the
## articulated frame, so the driver can actually pass underneath in flight.
const Rig = preload("res://models/kuzina_rig.gd")
const Special = preload("res://director/kuzina_special.gd")
const Move = Special.Move
const Part = Rig.Part
const HULL := 1740
const GROUND := [Move.WIND,Move.CUT,Move.VACUUM,Move.RAM,Move.BURST]
const AIR := [Move.ORBIT,Move.HOOK,Move.MAIL,Move.DOWN,Move.BOMBS]
const MIXED := [Move.LAND,Move.RAM,Move.HOOK,Move.CUT,Move.BOMBS]
const SHAPES := [
	AABB(Vector3(-2.66,.52,-4.76),Vector3(5.32,3.54,9.52)),
	AABB(Vector3(-4.22,2.38,-4.28),Vector3(8.44,1.61,8.56)),
	AABB(Vector3(-1.75,3.7,-3.93),Vector3(3.5,2.68,4.11))]
var rig := Rig.new()
var special := Special.new()
var clock := 0.
var stage := 1
var takeoff := 0.
var requested := Move.NONE
var sequence := 0
var altitude := 0.
var bank := 0.
var disabled := ""
var message_time := 0.
var driver: Node3D
var burst_wait := .9
var burst_left := 0
var burst_aim := Vector3.ZERO
var tracer: MeshInstance3D
var glint := 0.
var pass_side := 1.
var grounded := false
var cargo_lift := 0.

func deploy(art: Art, level: int, players: int) -> void:
	_build_covers()
	heavy = true
	rank = level
	crew = players
	footprint = 5.
	clearance = 5.6
	hull = HULL
	hp = hull
	add_child(rig)
	rig.rotation.y = PI
	rig.build(art)
	plating.append(rig.hull)
	add_child(special)
	special.build(art)
	tracer = special.line(Special.HOT)
	tracer.reparent(self)
	tracer.top_level = true
	_rest(.85)

func aim_point() -> Vector3:
	return rig.to_global(Vector3(0,2.77,-3.41))

func _near(node: Node3D, box: AABB, a: Vector3, b: Vector3, best: Vector3) -> Vector3:
	var hit: Variant = box.intersects_segment(node.to_local(a),node.to_local(b))
	if hit!=null:
		var point := node.to_global(hit)
		if a.distance_squared_to(point)<a.distance_squared_to(best): return point
	return best

func intersection(a: Vector3, b: Vector3) -> Vector3:
	var nearest := Vector3.INF
	for shape: AABB in SHAPES: nearest = _near(rig,shape,a,b,nearest)
	for panel in rig.skirts:
		if panel.visible: nearest = _near(panel,panel.mesh.get_aabb(),a,b,nearest)
	for wheel in rig.wheels:
		nearest = _near(wheel,AABB(Vector3(-.72,-1.3,-1.3),Vector3(1.48,2.6,2.6)),a,b,nearest)
	for i in rig.hardpoints.size():
		if rig.alive(i): nearest = _near(rig.hardpoints[i],rig.boxes[i],a,b,nearest)
	for i in 2:
		var id := Part.ARM_L+i
		if rig.alive(id): nearest = _near(rig.extensions[i],rig.boxes[id],a,b,nearest)
	if special.cable and special.cable.visible:
		nearest = _near(special.cable,AABB(Vector3(-3,-3,-.5),Vector3(6,6,1)),a,b,nearest)
	return nearest

func contact_radius(_origin: Vector3) -> float:
	return 5.4

func engines() -> int:
	return int(rig.alive(Part.PORT))+int(rig.alive(Part.STARBOARD))

func _available(kind: int) -> bool:
	match kind:
		Move.HOOK: return rig.alive(Part.WINCH)
		Move.MAIL: return rig.alive(Part.WINCH) and not special.depot.is_empty()
		Move.ORBIT: return rig.alive(Part.TWIN)
		Move.BURST: return rig.alive(Part.LEFT) or rig.alive(Part.RIGHT)
		Move.CUT,Move.WIND,Move.VACUUM,Move.DOWN: return engines()>0
	return true

func _release_driver() -> void:
	if is_instance_valid(driver) and cargo_lift>0.: driver.position.y = 0.
	cargo_lift = 0.

func receive(point: Vector3, amount: int) -> int:
	if special.cable and special.cable.visible:
		var local := special.cable.to_local(point)
		if absf(local.x)<=3.1 and absf(local.y)<=3.1 and absf(local.z)<=.51:
			_rest(1.1)
			return 0
	for i in rig.hardpoints.size():
		if not rig.alive(i): continue
		var node := rig.hardpoints[i]
		var bounds := rig.boxes[i].grow(.025)
		if not bounds.has_point(node.to_local(point)):
			if i<Part.ARM_L: continue
			node = rig.extensions[i-Part.ARM_L]
			if not bounds.has_point(node.to_local(point)): continue
		rig.integrity[i] = maxi(0,rig.integrity[i]-amount)
		if not rig.alive(i):
			rig.break_part(i)
			disabled = "Выведено из строя   /   "+Rig.LABELS[i]
			message_time = 1.27
			special.impact.emit(node.global_position,3.4)
			if i in [Part.ROCKET_L,Part.ROCKET_R]: amount += 42
			if not _available(special.move) or (engines()==0 and not grounded): _rest(1.)
		break
	return amount

func update_stage() -> void:
	var next := 3 if hp<=HULL*.3 else (2 if hp<=HULL*.7 else 1)
	if next!=stage:
		stage = next
		sequence = 0
		requested = Move.NONE
		_rest(.52)
		if stage==2 and engines()>0:
			takeoff = 2.45
			winding.emit(position,true)
	if engines()==0 and not grounded:
		grounded = true
		takeoff = 0.
		requested = Move.NONE
		_rest(1.45)
		disabled = "Вынужденная посадка   /   Бейте по корпусу"
		message_time = 1.45

func _rotation() -> Array:
	if stage==1 or grounded: return GROUND
	return AIR if stage==2 else MIXED

func drill(index: int) -> String:
	if index<0 or index>=5: return "Кузина   /   Приёмы F1–F5"
	var kind: int = _rotation()[index]
	if not _available(kind): return "Недоступно   /   "+Special.NAMES[kind]
	requested = kind
	return "Следующий приём   /   "+Special.NAMES[kind]

func bar_ratio() -> float:
	return float(hp)/HULL

func hint() -> String:
	if takeoff>0.: return "Борт КВ-02   /   Взлёт разрешён"
	if message_time>0. and not special.latched: return disabled
	if not special.hint.is_empty(): return special.hint
	if grounded: return "Вынужденная посадка   /   Маневрируйте"
	if stage>1: return "КВ-02   /   Цельтесь в двигатели"
	return "КВ-02 «Касатка»   /   ВЕКТОР"

func _rest(seconds: float) -> void:
	_release_driver()
	special.cancel()
	phase = Phase.RECOVER
	remaining = seconds

func push_away(_from: Vector3) -> void:
	if phase==Phase.WINDUP or special.latched: _rest(1.4)

func _begin_attack(target: Vector3) -> void:
	var kind := requested
	requested = Move.NONE
	var choices := _rotation()
	if kind==Move.NONE or not _available(kind):
		for j in choices.size():
			kind = choices[sequence%choices.size()]
			sequence += 1
			if _available(kind): break
	if not _available(kind): kind = Move.RAM
	pass_side *= -1.
	special.begin(kind,position,target,rig)
	winding.emit(target,false)
	phase = Phase.WINDUP
	burst_left = 0

func _steer(dt: float, target: Vector3, motion: Vector3) -> void:
	var gap := position.distance_to(target)
	var kind := special.move
	var t := special.elapsed-special.delay
	var axis := position.direction_to(target)
	var face := axis
	var goal := position
	var air := stage>1 and not grounded
	var high := 8.6 if engines()==2 else 5.55
	var lift := high if air else 0.
	var roll := float(int(rig.alive(Part.STARBOARD))-int(rig.alive(Part.PORT)))*.165*smoothstep(.1,3.,altitude)
	var tilt := 0.
	var deploy := 1. if air or kind in [Move.WIND,Move.CUT,Move.VACUUM] else 0.
	if takeoff>0.:
		takeoff = maxf(0.,takeoff-dt*(1. if rig.alive(Part.ARM_L) and rig.alive(Part.ARM_R) else .68))
		lift = high*smoothstep(0.,1.43,1.43-takeoff)
	elif kind in [Move.RAM,Move.CUT,Move.LAND]:
		lift = high*(1.-smoothstep(-1.22,0.,t)) if kind==Move.LAND else 0.
		var end := special.aim
		if kind==Move.CUT:
			end += special.lateral*pass_side*8.
			tilt = pass_side*.88*smoothstep(-.86,0.,t)
		var start := -1.6 if kind==Move.LAND else 0.
		var u := smoothstep(start,.0 if kind==Move.LAND else 1.05,t)
		goal = special.origin.lerp(end,u)+special.axis*clampf((t-(0. if kind==Move.LAND else .73))*16.,0.,14.)
		face = special.axis
		if kind==Move.LAND:
			# Spin down into the dive, right the cabin and land on one axle.
			roll += pass_side*(.37*sin(PI*smoothstep(-1.6,-.16,t))+.095*smoothstep(-.18,0.,t))
			if t<-.54: deploy = .95
	elif kind in [Move.HOOK,Move.DOWN,Move.MAIL]:
		goal = special.origin.lerp(special.aim,smoothstep(0.,special.delay,special.elapsed))
		face = special.axis
		lift = high+1.6
	elif kind==Move.BOMBS:
		goal = special.origin.lerp(special.aim+special.axis*18.,clampf(special.elapsed/3.03,0.,1.))
		face = special.axis
	elif kind in [Move.WIND,Move.VACUUM]:
		tilt = (.51 if kind==Move.WIND else -.32)*smoothstep(-1.,0.,t)
		goal = position+axis*clampf(gap-18.,-3.,6.)*dt
	elif air:
		var side := axis.cross(Vector3.UP)*pass_side
		goal = position+(side*9.+axis*clampf(gap-22.,-12.,13.))*dt
		if engines()==2: roll += .092*pass_side
	else:
		if gap>24. or not Ground.clear_path(position,target):
			goal += _chase(dt,target-position,motion,0.,gap)*dt*2.7
			face = basis.z
		else:
			goal += basis.z*clampf((gap-19.)*2.,-7.,7.)*dt
			face = axis.rotated(Vector3.UP,.49*pass_side)
	var before := position
	altitude = move_toward(altitude,lift,dt*13.)
	rotation.y = rotate_toward(rotation.y,atan2(face.x,face.z),dt*2.5)
	position = position.move_toward(goal,dt*41.).clampf(-52.,52.)
	if altitude<4.8:
		# Do not descend into a roof. Clear the footprint at a bounded speed.
		var obstacles := special.obstacle_boxes()
		for box: AABB in covers+obstacles:
			var bounds := box.grow(clearance)
			if not bounds.has_point(before): continue
			altitude = 4.8
			var side := 1. if before.x>box.get_center().x else -1.
			var exit := before
			exit.x = box.get_center().x+side*(bounds.size.x*.5+.2)
			if absf(exit.x)>52.: exit.x = box.get_center().x-side*(bounds.size.x*.5+.2)
			position = before.move_toward(exit,dt*16.)
			break
		if altitude<4.8:
			if driver and altitude<2.4: separate(driver)
			_stop_at_cover(before)
			for box in obstacles:
				if box.grow(clearance).intersects_segment(before,position)!=null:
					position = before
					break
	if rig.position.y>0. and altitude==0. and grounded: special.impact.emit(position,7.)
	bank = move_toward(bank,roll,dt*.57)
	rig.pose(dt,clock,stage,altitude,deploy,bank,(position-before).dot(basis.z),tilt,kind==Move.LAND and t<-.54)
	var lock := target if special.move==Move.NONE or phase==Phase.WINDUP else special.aim
	rig.aim(dt,lock+Vector3.UP*1.1)

func _fire(dt: float, target: Vector3, motion: Vector3) -> void:
	glint -= dt
	if glint<=0.: tracer.hide()
	burst_wait -= dt
	if takeoff>0. or burst_wait>0. or phase==Phase.STRIKE: return
	if not special.clear_shot(position,target) or position.distance_to(target)>42.: return
	if position.distance_to(target)<7.: return
	if burst_left==0:
		burst_aim = target+motion.limit_length(12.)*.08
		burst_left = 4
	var index := 1+burst_left%2
	if not rig.alive(index): index = 3-index
	if not rig.alive(index): index = 0
	burst_left -= 1
	burst_wait = .115 if burst_left>0 else 2.3
	if not rig.alive(index): return
	var p := rig.muzzle(index)
	special.span(tracer,p,burst_aim+Vector3.UP*.96,.065,.065)
	rig.strokes[index] = .13
	glint = .062
	special.gunshot.emit(index,burst_aim)
	if burst_left==0 and target.distance_to(burst_aim)<2.25:
		special.harm.emit(10,p)

func advance(dt: float, target: Vector3, velocity: Vector3, _pressure: float,
		car: Node3D = null, _bodies: Array = []) -> bool:
	driver = car
	clock += dt
	message_time -= dt
	if flash>0.:
		flash = maxf(0.,flash-dt)
		if flash==0.: rig.hull.material_overlay = null
	var floor_target := special.flat(target)
	if phase==Phase.RECOVER and takeoff<=0.:
		remaining -= dt
		if remaining<=0. or requested!=Move.NONE:
			_begin_attack(floor_target)
	_steer(dt,floor_target,velocity)
	_fire(dt,floor_target,velocity)
	if phase!=Phase.RECOVER:
		special.advance(dt,floor_target,car,rig)
		if car and (special.latched or cargo_lift>0.):
			cargo_lift = special.lift()
			car.position.y = cargo_lift
		if special.move==Move.NONE: _rest(.83 if stage==1 else .56)
		elif special.elapsed>=special.delay: phase = Phase.STRIKE
	return false
