extends "res://director/yard_thistle.gd"
## Four-wheel steering, two rails, one shared two-cell accumulator.
const Rig = preload("res://models/shustrik_rig.gd")
const Special = preload("res://director/shustrik_special.gd")
const Move = Special.Move
const Part = Rig.Part
const HULL := 1640
const TYRE := AABB(Vector3(-.4,-.76,-.76),Vector3(.8,1.52,1.52))
const FIRST := [Move.STEP,Move.TURN,Move.CUT,Move.FENCE]
const SECOND := [Move.SLING,Move.SWEEP,Move.RECOIL,Move.TURN,Move.FENCE]
const FINAL := [Move.BOLT,Move.FENCE,Move.SLING,Move.RECOIL,Move.SWEEP,Move.STEP]
const DRILLS := [Move.CUT,Move.STEP,Move.TURN,Move.FENCE,Move.SWEEP,Move.SLING,Move.RECOIL,Move.BOLT]
var rig := Rig.new()
var special := Special.new()
var clock := 0.
var stage := 1
var charge := 2
var requested := Move.NONE
var sequence := 0
var speed := Vector3.ZERO
var _steer := 0.
var _side := 1.
var _recharge := 0.
var _message := ""
var _show_until := 0.
var _last := Move.NONE
var _owed := 0
var _vent := false

func deploy(art: Art, level: int, players: int) -> void:
	_build_covers()
	heavy = true
	rank = level
	crew = players
	footprint = 3.32
	clearance = 3.55
	hull = HULL
	hp = hull
	add_child(rig)
	rig.rotation.y = PI
	rig.build(art)
	plating.append(rig.hull)
	add_child(special)
	special.build(art)
	special.launched.connect(fired.emit)
	_rest(.7)

func aim_point() -> Vector3:
	return rig.to_global(Vector3(0,1.14,-.94))

func contact_radius(_origin: Vector3) -> float:
	return footprint

func _near(node: Node3D, box: AABB, a: Vector3, b: Vector3, best: Vector3) -> Vector3:
	var hit: Variant = box.intersects_segment(node.to_local(a),node.to_local(b))
	if hit!=null:
		var point := node.to_global(hit)
		if a.distance_squared_to(point)<a.distance_squared_to(best): return point
	return best

func intersection(a: Vector3, b: Vector3) -> Vector3:
	var nearest := special.pin_hit(a,b,Vector3.INF)
	for shape: AABB in Rig.SHAPES: nearest = _near(rig,shape,a,b,nearest)
	for wheel in rig.wheels: nearest = _near(wheel,TYRE,a,b,nearest)
	for i in rig.hardpoints.size():
		if rig.alive(i): nearest = _near(rig.hardpoints[i],rig.boxes[i],a,b,nearest)
	return nearest

func _guns() -> int:
	return int(rig.alive(Part.LEFT))+int(rig.alive(Part.RIGHT))

func _available(kind: int) -> bool:
	if not rig.alive(Part.BATTERY) and Special.COST[kind]>0: return false
	return _guns()==2 or kind not in [Move.BOLT,Move.RECOIL,Move.FENCE]

func _note(text: String) -> void:
	_message = text
	_show_until = clock+1.24

func receive(point: Vector3, amount: int) -> int:
	var pin := special.hit_index(point)
	if pin>=0:
		special.break_pin(pin,amount)
		if special.move==Move.NONE:
			_rest(1.48)
			_note("Цепь разорвана   /   Бейте по накопителю")
		return 0
	for i in rig.hardpoints.size():
		var part := rig.hardpoints[i]
		if not rig.alive(i) or not rig.boxes[i].grow(.025).has_point(part.to_local(point)): continue
		rig.integrity[i] = maxi(0,rig.integrity[i]-amount)
		if not rig.alive(i):
			rig.break_part(i)
			special.impact.emit(part.global_position,2.1)
			_note(Rig.LABELS[i]+"   /   Отключён")
			if i==Part.BATTERY:
				charge = 0
				_vent = false
			if _guns()==0: return hp
			if not _available(requested): requested = Move.NONE
			if not _available(special.move) or i==special.gun: _rest(1.4)
		break
	return amount

func update_stage() -> void:
	var next := 3 if hp<=HULL*.3 else (2 if hp<=HULL*.7 else 1)
	if next==stage: return
	stage = next
	sequence = 0
	requested = Move.NONE
	_rest(1.05)

func drill(index: int) -> String:
	if index<0 or index>=DRILLS.size(): return "Шустрик   /   Приёмы F1–F8"
	var kind: Move = DRILLS[index]
	if not _available(kind): return "Недоступно   /   "+Special.NAMES[kind]
	requested = kind
	return "Следующий приём   /   "+Special.NAMES[kind]

func bar_ratio() -> float:
	return float(hp)/HULL

func hint() -> String:
	if clock<_show_until and special.move==Move.NONE: return _message
	if special.move!=Move.NONE: return special.hint
	if not rig.alive(Part.BATTERY): return "Накопитель разбит   /   Добейте орудия"
	if _guns()==1: return "На одном контакте   /   Выбейте вторую пушку"
	if phase==Phase.RECOVER and clock>1.: return "Торможение   /   Открыт накопитель"
	return "Багги № 03   /   Цельтесь в рельсотроны"

func _rest(seconds: float) -> void:
	_vent = clock>0. and rig.alive(Part.BATTERY)
	special.cancel()
	phase = Phase.RECOVER
	remaining = seconds
	_recharge = .46
	_owed = 0
	speed = Vector3.ZERO

func push_away(_from: Vector3) -> void:
	if special.move!=Move.NONE:
		_rest(1.48)
		_note("Импульс   /   Заход сорван")

func _plan(kind: Move, target: Vector3, drill_mode: bool) -> bool:
	if not _available(kind) or charge<Special.COST[kind]: return false
	for side: float in [-_side,_side]:
		if not special.route.plan(kind,position,target,side,covers,drill_mode): continue
		_side = side
		_last = kind
		_owed = Special.COST[kind]
		if kind not in [Move.BOLT,Move.RECOIL]:
			charge -= _owed
			_owed = 0
		var gun := 0 if side>0. else 1
		special.begin(gun if rig.alive(gun) else 1-gun)
		phase = Phase.WINDUP
		winding.emit(target,false)
		return true
	return false

func _begin_attack(target: Vector3, velocity: Vector3) -> void:
	if requested!=Move.NONE:
		var chosen := requested
		requested = Move.NONE
		if _plan(chosen,target,true): return
		_note("Нет места   /   Смена траектории")
	var choices := FIRST if stage==1 else (SECOND if stage==2 else FINAL)
	if stage==3 and sequence==0 and _plan(Move.BOLT,target,false):
		sequence = 1
		return
	if stage>1 and _last!=Move.RECOIL and position.distance_to(target)<17.:
		if _plan(Move.RECOIL,target,false): return
	if _last!=Move.TURN and _last!=Move.RECOIL and velocity.dot(target.direction_to(position))>8. and sequence>0:
		if _plan(Move.TURN,target,false): return
	for j in choices.size():
		var kind: Move = choices[sequence%choices.size()]
		sequence += 1
		if kind!=_last and _plan(kind,target,false): return
	if not _plan(Move.CUT,target,false):
		# Room for neither flank. Fire from the current patch of clear road.
		special.route.stationary = true
		special.begin(0 if rig.alive(0) else 1)
		winding.emit(target,false)
		phase = Phase.WINDUP

func _seek(dt: float, target: Vector3, velocity: Vector3) -> void:
	var gap := position.distance_to(target)
	if not Ground.clear_path(position,target) or gap>29.:
		var chase := _chase(dt,target-position,Vector3.ZERO,0.,gap)
		position += chase*dt*5.2
		return
	var bolt := requested==Move.BOLT or (requested==Move.NONE and stage==3 and sequence==0 and _available(Move.BOLT))
	if gap<(21. if bolt else 18.) and remaining>(-1.35 if bolt else -.76) and (bolt or requested==Move.NONE):
		position -= position.direction_to(target)*dt*(19. if bolt else 13.)
		return
	_begin_attack(target,velocity)

func advance(dt: float, target: Vector3, velocity: Vector3, _pressure: float,
		car: Node3D = null, _bodies: Array = []) -> bool:
	clock += dt
	if flash>0.:
		flash = maxf(0.,flash-dt)
		if flash==0.: rig.hull.material_overlay = null
	var before := position
	var yaw := rotation.y
	target = special.flat(target)
	var face := position.direction_to(target)
	if phase==Phase.RECOVER and _vent:
		# Brake into a three-quarter rear view so the copper cells are hittable.
		face = face.rotated(Vector3.UP,_side*2.39)
	if phase==Phase.RECOVER:
		remaining -= dt
		_recharge -= dt
		if _recharge<=0. and charge<2 and rig.alive(Part.BATTERY):
			charge += 1
			_recharge += .46
		if remaining<=0. or (requested!=Move.NONE and charge>=Special.COST[requested]):
			phase = Phase.CHASE
	if phase==Phase.CHASE:
		remaining -= dt
		_seek(dt,target,velocity)
		if not position.is_equal_approx(before): face = basis.z
	var active := special.move!=Move.NONE
	if active:
		var goal := special.goal(dt,position)
		if _owed>0:
			if special.move==Move.RECOIL and special.elapsed>=Special.KICK:
				charge = 0
				_owed = 0
			elif special.move==Move.BOLT and special.route.pivot_at(special.elapsed)==2-_owed:
				charge -= 1
				_owed -= 1
		position = position.move_toward(goal,dt*Special.Road.MAX_SPEED)
		face = special.heading(position,target,velocity)
		if special.locked or special.struck or special.slipping: phase = Phase.STRIKE
	if not face.is_zero_approx():
		rotation.y = rotate_toward(rotation.y,atan2(face.x,face.z),dt*6.4)
	if car: separate(car)
	position = position.clampf(-edge_limit,edge_limit)
	var blocked := _stop_at_cover(before)
	if active and (blocked or (not special.slipping and position.distance_to(special.route.at(special.elapsed))>1.8)):
		_rest(1.35)
		active = false
	speed = (position-before)/dt
	var crab := special.move in [Move.STEP,Move.CUT,Move.FENCE,Move.RECOIL]
	var turn := angle_difference(yaw,rotation.y)/dt*.14
	if crab: turn = speed.dot(basis.x)*.04
	if special.move==Move.STEP and special.elapsed<.16:
		turn = special.route.lateral.dot(basis.x)*.62
	_steer = move_toward(_steer,turn,dt*7.)
	var travel := speed.length()*dt*(-1. if speed.dot(basis.z)<-1. else 1.)
	rig.pose(dt,clock,travel,_steer,crab,charge,special.primed())
	if active and special.resolve(target,rig,speed):
		_rest(1.32 if special.slipping or Special.COST[special.move]==2 else 1.02)
	return false
