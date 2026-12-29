extends "res://director/yard_thistle.gd"
## A single pilot and a single kill. During restart only the exposed
## batteries participate in aim queries. No second enemy enters the field.
const Rig = preload("res://models/kuzina_rig.gd")
const Special = preload("res://director/kuzina_special.gd")
const FIRST_HULL := 640
const RESERVE := 300
const CELL_BONUS := 120
const CELL_HP := 36
const RESTART := 5.5
const ROTATION := [Special.Move.PAWS,Special.Move.PULSE,Special.Move.HAND]
const DRILLS := ["Белые лапки","Пульс","Секундная стрелка"]
const SHAPES := [
	AABB(Vector3(-2.41,.5,-2.52),Vector3(4.82,2.,4.67)),
	AABB(Vector3(-1.85,2.4,-1.84),Vector3(3.7,4.36,3.37)),
	AABB(Vector3(-6.66,.63,-1.85),Vector3(4.25,2.,3.7)),
	AABB(Vector3(2.41,.63,-1.85),Vector3(4.25,2.,3.7))]
var rig := Rig.new()
var special := Special.new()
var clock := 0.
var stage := 1
var restart := 0.
var batteries: Array[int] = []
var requested := Special.Move.NONE
var sequence := 0

func deploy(art: Art, level: int, players: int) -> void:
	_build_covers()
	heavy = true
	rank = level
	crew = players
	footprint = 5.
	clearance = 6.85
	hull = FIRST_HULL
	hp = hull
	add_child(rig)
	rig.rotation.y = PI
	rig.build(art)
	plating.append(rig.hull)
	add_child(special)
	special.build(art)
	_rest(.7)

func aim_point() -> Vector3:
	if restart>0.:
		for i in batteries.size():
			if batteries[i]>0: return rig.to_global(Rig.CELLS[i])
	return rig.to_global(Vector3(0,2.05,-1.65))

func _cell_box(i: int) -> AABB:
	return AABB(Rig.CELLS[i]-Rig.CELL_SIZE*.5,Rig.CELL_SIZE)

func intersection(a: Vector3, b: Vector3) -> Vector3:
	var first := rig.to_local(a)
	var last := rig.to_local(b)
	var nearest := Vector3.INF
	var charging := restart>0.
	for i in (batteries.size() if charging else SHAPES.size()):
		if charging and batteries[i]<=0: continue
		var shape: AABB = _cell_box(i) if charging else SHAPES[i]
		var point: Variant = shape.intersects_segment(first,last)
		if point!=null and first.distance_squared_to(point)<first.distance_squared_to(nearest):
			nearest = point
	return nearest if nearest==Vector3.INF else rig.to_global(nearest)

func contact_radius(origin: Vector3) -> float:
	var side := basis.x.dot((origin-position).normalized())
	return sqrt(6.76+37.*side*side)

func active_cells() -> int:
	return batteries.size()-batteries.count(0)

func shutdown() -> void:
	_rest(RESTART)
	requested = Special.Move.NONE
	restart = RESTART
	batteries.resize(Rig.CELLS.size())
	batteries.fill(CELL_HP)
	hp = CELL_HP*batteries.size()
	for cell in rig.cells: cell.show()
	special.impact.emit(position,5.)

func drain(point: Vector3, amount: int) -> void:
	for i in batteries.size():
		if batteries[i]<=0 or not _cell_box(i).grow(.03).has_point(rig.to_local(point)): continue
		var loss := mini(batteries[i],amount)
		batteries[i] -= loss
		hp -= loss
		rig.battery_level(i,float(batteries[i])/CELL_HP)
		if batteries[i]==0:
			rig.cells[i].hide()
			special.impact.emit(rig.cells[i].global_position,1.8)
			if hp==0: _rise()
		return

func _rise() -> void:
	stage = 2
	restart = 0.
	hull = RESERVE+CELL_BONUS*active_cells()
	hp = hull
	for cell in rig.cells: cell.hide()
	sequence = 0
	_rest(.78)
	special.impact.emit(position,7.)

func drill(index: int) -> String:
	if index<0 or index>=DRILLS.size(): return "Кузина   /   Приёмы F1–F3"
	if restart>0.: return "Перезапуск   /   Стреляйте по аккумуляторам"
	requested = ROTATION[index]
	return "Следующий приём   /   "+DRILLS[index]

func bar_ratio() -> float:
	if restart>0.: return 1.-restart/RESTART
	return float(hp)/(FIRST_HULL if stage==1 else RESERVE+CELL_BONUS*Rig.CELLS.size())

func hint() -> String:
	if restart>0.:
		return "Разбейте жёлтые АКБ   /   Осталось %d из 3   •   %.1f с"%[active_cells(),restart]
	if not special.hint.is_empty(): return special.hint
	return "КВ-02 «Реверс»   /   Огонь по платформе"

func _rest(seconds: float) -> void:
	special.cancel()
	phase = Phase.RECOVER
	remaining = seconds

func push_away(_from: Vector3) -> void:
	if restart<=0. and phase==Phase.WINDUP:
		_rest(1.7)

func _fly(dt: float, target: Vector3) -> void:
	var offset := special.flat(target-position)
	var gap := offset.length()
	if gap>24. or not Ground.clear_path(position,target):
		position += _chase(dt,offset,Vector3.ZERO,0.,gap)*dt*2.35
	elif gap>.01:
		var forward := offset/gap
		rotation.y = rotate_toward(rotation.y,atan2(forward.x,forward.z),dt*3.)
		var side := 1. if sequence%2==0 else -1.
		position += (forward.cross(Vector3.UP)*side*5.+forward*clampf(gap-18.,-6.,0.))*dt

func _begin_attack(target: Vector3) -> void:
	var next := requested
	if next==Special.Move.NONE:
		next = ROTATION[sequence%ROTATION.size()]
		sequence += 1
	requested = Special.Move.NONE
	special.begin(next,position,target,stage==2)
	winding.emit(target,false)
	phase = Phase.WINDUP

func advance(dt: float, target: Vector3, _velocity: Vector3, _pressure: float,
		car: Node3D = null, _bodies: Array = []) -> bool:
	clock += dt
	if flash>0.:
		flash = maxf(0.,flash-dt)
		if flash==0.: rig.hull.material_overlay = null
	var before := position
	if phase==Phase.RECOVER and restart<=0.: _fly(dt,target)
	if car: separate(car)
	position = position.clampf(-52.,52.)
	_stop_at_cover(before)
	if restart>0.:
		# Keep the exposed terminals on the driver's side after a pass.
		var facing := target-position
		rotation.y = rotate_toward(rotation.y,atan2(facing.x,facing.z),dt*2.7)
		restart -= dt
		if restart<=0.: _rise()
	elif phase==Phase.RECOVER:
		remaining -= dt
		if remaining<=0. or requested!=Special.Move.NONE: _begin_attack(target)
	if phase!=Phase.RECOVER:
		special.advance(dt,target)
		if special.move==Special.Move.NONE: _rest(1.1 if stage==1 else .78)
		elif special.elapsed>1.3: phase = Phase.STRIKE
	rig.pose(dt,clock,stage,restart>0.,special.power)
	return false
