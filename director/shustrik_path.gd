extends RefCounted
## A manoeuvre commits to the road at entry. The driver's later movements
## affect contact and aiming, never the positions of the two magnetic pivots.
enum Move { NONE, CUT, STEP, TURN, FENCE, SWEEP, SLING, RECOIL, BOLT }
const RADIUS := 4.2
const LIMIT := 56.
const MAX_SPEED := 47.8
const FIRST := .34
const SECOND := 1.04
const WALL_RANGE := 24.
var kind := Move.NONE
var origin := Vector3.ZERO
var axis := Vector3.BACK
var lateral := Vector3.LEFT
var gap := 0.
var pins := PackedVector3Array()
var end_time := 0.
var stationary := false
var _blocks: Array[AABB] = []
var _angle := 0.
var first_exit := 0.
var _second_entry := 0.
var _second_exit := 0.
var _turn_start := 0.
var _start := Vector3.ZERO
var _join := Vector3.ZERO
var _exit := Vector3.ZERO
var _finish := Vector3.ZERO

func _point(x: float, z: float) -> Vector3:
	return origin+lateral*x+axis*z

func _arc(i: int, angle: float, radius: float) -> Vector3:
	return pins[i]+(lateral*cos(angle)+axis*sin(angle))*radius

# The two circles have a common internal tangent. At either end cutting the
# tether leaves exactly the incoming velocity, with no snap to a waypoint.
func _bolt() -> void:
	pins.append(_point(8.5,gap-16.))
	pins.append(_point(-10.6,gap+1.62))
	var span := pins[1]-pins[0]
	_angle = atan2(span.dot(axis),span.dot(lateral))-acos(2.*RADIUS/span.length())
	_start = _arc(0,-PI*.5,RADIUS)
	_join = _arc(0,_angle,RADIUS)
	_exit = _arc(1,_angle+PI,RADIUS)
	_finish = _arc(1,PI*.5,RADIUS)
	_turn_start = 1.28
	first_exit = _turn_start+.52
	_second_entry = first_exit+_join.distance_to(_exit)/MAX_SPEED
	_second_exit = _second_entry+.52
	end_time = _second_exit+.66

func barrier(start: Vector3, direction: Vector3) -> Vector3:
	var end := start+direction*130.
	for box in _blocks:
		var hit: Variant = box.intersects_segment(start,end)
		if hit!=null: end = hit
	var edge := AABB(Vector3(-60,-1,-60),Vector3(120,2,120))
	if not edge.has_point(end): end = edge.intersects_segment(end,start)
	return end

func plan(move: Move, source: Vector3, target: Vector3, side: float,
		blocks: Array[AABB], drill := false) -> bool:
	_blocks = blocks
	stationary = false
	kind = move
	origin = source
	axis = source.direction_to(target)
	if axis.is_zero_approx(): axis = Vector3.BACK
	lateral = axis.cross(Vector3.UP)*side
	gap = source.distance_to(target)
	pins.clear()
	match kind:
		Move.CUT: end_time = .67
		Move.STEP: end_time = 1.14
		Move.TURN:
			end_time = 2.46
			if gap<10. or gap>31.: return false
		Move.FENCE:
			pins.append(_point(-10.,gap))
			pins.append(_point(10.,gap))
			end_time = SECOND+1.5
		Move.SWEEP:
			pins.append(_point(0.,gap+9.))
			end_time = 2.97
		Move.SLING:
			if gap<11. or gap>32.: return false
			pins.append(_point(0.,gap+5.))
			_turn_start = maxf(1.16,(gap+5.)/29.)
			end_time = _turn_start+1.05
		Move.RECOIL:
			_start = _point(7.5,0.)
			var wall := barrier(_start,-axis)
			if wall.distance_to(_start)>WALL_RANGE and not drill: return false
			_finish = _point(7.5,minf(33.,gap+7.))
			end_time = 2.46
		Move.BOLT:
			if gap<19. or gap>31.: return false
			_bolt()
		_: return false
	for p in pins:
		if absf(p.x)>58. or absf(p.z)>58.: return false
		for box in _blocks:
			if box.grow(.8).intersects_segment(source,p)!=null: return false
	# Reject a blocked lane before giving a cue. Actual motion is swept again
	# each physics tick, including after player contact or a lost anchor.
	var last := origin
	for sample in range(1,33):
		var next := at(end_time*sample/32.)
		if maxf(absf(next.x),absf(next.z))>LIMIT: return false
		for box in _blocks:
			if box.grow(3.6).intersects_segment(last,next)!=null: return false
		last = next
	return true

func pivot_at(t: float) -> int:
	if kind==Move.SLING and t>=_turn_start and t<end_time: return 0
	if kind==Move.BOLT:
		if t>=_turn_start and t<first_exit: return 0
		if t>=_second_entry and t<_second_exit: return 1
	return -1

func at(t: float) -> Vector3:
	if stationary: return origin
	t = clampf(t,0.,end_time)
	match kind:
		Move.CUT:
			return _point(6.*smoothstep(.06,end_time,t),minf(gap*.29,6.)*smoothstep(.0,end_time,t))
		Move.STEP:
			var feint := smoothstep(.16,.48,t)
			var dodge := smoothstep(.57,end_time,t)
			return _point(3.2*feint-12.6*dodge,3.8*dodge)
		Move.TURN:
			var approach := (gap+3.)*smoothstep(.08,1.28,t)
			var reverse := clampf(t-1.28,0.,1.18)*3.2
			return _point(7.6*smoothstep(.09,.74,t),approach+reverse)
		Move.FENCE:
			return _point(6.*smoothstep(.0,FIRST,t)-12.*smoothstep(FIRST,SECOND,t),0.)
		Move.SWEEP:
			var u := clampf((t-.36)/1.45,0.,1.)
			return _point(8.*sin(TAU*u),5.*smoothstep(0.,1.,u))
		Move.SLING:
			if t<_turn_start:
				return _point(7.*smoothstep(.04,.64,t),(gap+5.)*t/_turn_start)
			return _arc(0,PI*(t-_turn_start)/1.05,7.)
		Move.RECOIL:
			if t<1.38: return origin.lerp(_start,smoothstep(.56,1.1,t))
			return _start.lerp(_finish,smoothstep(1.38,end_time,t))
		Move.BOLT:
			if t<_turn_start:
				var u := clampf((t-.56)/(_turn_start-.56),0.,1.)
				return origin.bezier_interpolate(origin+axis*4.,_start-lateral*6.,_start,u)
			if t<first_exit: return _arc(0,lerpf(-PI*.5,_angle,(t-_turn_start)/.52),RADIUS)
			if t<_second_entry: return _join.move_toward(_exit,(t-first_exit)*MAX_SPEED)
			if t<_second_exit: return _arc(1,lerpf(_angle+PI,PI*.5,(t-_second_entry)/.52),RADIUS)
			return _finish+lateral*20.*smoothstep(_second_exit,end_time,t)
	return origin

func tangent(t: float) -> Vector3:
	return at(t-.012).direction_to(at(t+.012))
