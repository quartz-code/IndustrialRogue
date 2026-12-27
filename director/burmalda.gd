extends "res://models/bots.gd"

const Rig = preload("res://models/burmalda_rig.gd")
const Court = preload("res://models/director_yard.gd")
const HULL := 1080
const RELAY := AABB(Vector3(-1.35, 2.45, -9.25), Vector3(2.7, 2.1, 1.1))
const BODY := AABB(Vector3(-5.9, .35, -8.05), Vector3(11.8, 8.6, 15.3))
const GEAR := [0., 26., 0., 42.]
var rig := Rig.new()
var stage := 1
var clock := 0.
var hot := false
var calling := false
var relay: MeshInstance3D
var lane: MeshInstance3D
var landing: MeshInstance3D
var start := Vector3.ZERO
var goal := Vector3.ZERO
var duration := 0.
var combo := 0
var connected := false
var hint := ""

func deploy(art: Art) -> void:
	hp = HULL
	heavy = true
	footprint = 7.
	add_child(rig)
	rig.build(art)
	relay = art.box(self, RELAY.get_center(), RELAY.size, Color.WHITE)
	relay.material_override = _glow(Color("ff3181"))
	relay.hide()
	lane = art.box(self, Vector3.ZERO, Vector3.ONE, Color.WHITE)
	landing = art.drum(self, Vector3.ZERO, 9.5, .08, Color.WHITE)
	for mark in [lane,landing]:
		mark.top_level = true
		mark.material_override = _glow(Color("ff432e88"))
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.hide()
	_rest(.7)

func aim_point() -> Vector3:
	return to_global(RELAY.get_center()) if calling else position + Vector3.UP * 4.5

func intersection(a: Vector3, b: Vector3) -> Vector3:
	var first := to_local(a)
	var last := to_local(b)
	var p: Variant = BODY.intersects_segment(first, last)
	if calling:
		var r: Variant = RELAY.intersects_segment(first, last)
		if r != null and (p == null or first.distance_squared_to(r) < first.distance_squared_to(p)): p = r
	return Vector3.INF if p == null else to_global(p)

func hit_relay(p: Vector3) -> bool:
	return calling and RELAY.grow(.03).has_point(to_local(p))

func impact() -> void:
	flash = .09
	rig.get_node("Chassis").material_overlay = _glow(Color("fff3bb66"))

func push_away(_from: Vector3) -> void:
	if phase == Phase.WINDUP and not calling:
		_rest(1.7)
		hint = "Атака сорвана"

func tuning() -> Dictionary:
	return {damage = [0, 20, 24, 14][stage]}

func _rest(seconds: float) -> void:
	phase = Phase.RECOVER
	remaining = seconds
	lane.hide()
	landing.hide()
	position.y = 0.
	hint = ""

func change(next: int, signal_open: bool) -> void:
	if next != stage or signal_open != calling:
		combo = 0
		_rest(1.1)
		stage = next
		calling = signal_open
		relay.visible = calling

# Keep the entire footprint clear of the four bunkers. The jump only needs
# clearance at touchdown. A ground charge stops before the first obstruction.
static func fits(p: Vector3) -> bool:
	if maxf(absf(p.x),absf(p.z)) > 50.: return false
	var dx := maxf(absf(absf(p.x)-25.)-Court.COVER.x*.5,0.)
	var dz := maxf(absf(absf(p.z)-25.)-Court.COVER.z*.5,0.)
	return dx*dx+dz*dz > 8.5*8.5

func _prepare(target: Vector3, velocity: Vector3) -> void:
	start = position
	var jump := stage == 2
	var aim := target + (velocity.limit_length(15.)*.62 if jump and hot else Vector3.ZERO)
	aim.y = 0.
	var dir := start.direction_to(aim)
	if dir.is_zero_approx(): dir = -basis.z
	rotation.y = atan2(-dir.x,-dir.z)
	goal = start
	var reach := minf(aim.distance_to(start)+(0. if jump else 8.), [0.,65.,56.,37.][stage])
	for i in range(1, ceili(reach*2.)+1):
		var candidate := start + dir*minf(i*.5,reach)
		if fits(candidate): goal = candidate
		elif not jump: break
	# If pinned against a bunker, return to the nearest open lane.
	if goal.distance_to(start)<2. and target.distance_to(start)>12.:
		var escape := Vector3(0,0,start.z) if absf(start.x)<absf(start.z) else Vector3(start.x,0,0)
		if start.distance_to(escape)<3.: escape = Vector3.ZERO
		dir = start.direction_to(escape)
		for i in range(1,ceili(start.distance_to(escape))+1):
			var p := start+dir*i
			if not fits(p): break
			goal = p
		rotation.y = atan2(-dir.x,-dir.z)
	var length := goal.distance_to(start)
	duration = .97 if jump else maxf(.18,length/float(GEAR[stage]))
	remaining = [0.,1.35,1.3,.73][stage]
	phase = Phase.WINDUP
	connected = false
	winding.emit(position,true)
	if jump:
		landing.global_position = goal + Vector3.UP*.2
		landing.show()
		hint = "Прыжок  •  Уйдите из круга"
	else:
		lane.global_position = start.lerp(goal,.5)+Vector3.UP*.2
		lane.rotation.y = rotation.y
		lane.scale = Vector3(15.,.07,maxf(1.,length))
		lane.show()
		hint = "Таран  •  Уходите вбок" if stage == 1 else "Тыгыдык  •  Рывок %d / 3"%(combo+1)

func advance(dt: float, target: Vector3, velocity: Vector3, _pressure: float, _car: Node3D=null, _bodies: Array=[]) -> bool:
	clock += dt
	if flash > 0.:
		flash = maxf(0.,flash-dt)
		if flash == 0.: rig.get_node("Chassis").material_overlay = null
	rig.pose(stage,1. if phase==Phase.STRIKE else 0.,clock)
	if calling: return false
	remaining -= dt
	if phase == Phase.RECOVER:
		if remaining <= 0.: _prepare(target,velocity)
		return false
	if phase == Phase.WINDUP:
		if remaining<=0.:
			phase = Phase.STRIKE
			remaining = duration
			lane.hide()
		return false
	var t := clampf(1.-remaining/duration,0.,1.)
	var before := position
	position = start.lerp(goal,t)
	var hit := false
	if stage == 2:
		position.y = 32.*t*(1.-t)
		hit = t>=1. and target.distance_to(goal)<=9.5
	else:
		var near := Geometry3D.get_closest_point_to_segment(target,before,position) if before!=position else position
		hit = not connected and target.distance_to(near)<7.5
	if hit:
		connected = true
		hit_point = target + Vector3.UP
	if remaining <= 0.:
		combo += 1
		if stage == 3 and combo < 3: _rest(.2)
		else:
			combo = 0
			_rest(2.6 if stage==3 else 1.95)
			hint = "Перегрев  •  Огонь по корпусу"
	return hit
