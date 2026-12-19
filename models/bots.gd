extends Node3D

const Yard=preload("res://models/scrapyard.gd")
const Art = preload("res://art.gd")
const Builder = preload("res://models/mesh_builder.gd")
const EDGE := 43.0
const IDLE := Color("ffcb51")
const ALERT := Color("ff4f2d")
const STOP := Color("81c4b8")

var yard:=false
var hp: int
var heavy: bool
var stun := 0.0
var flash := 0.0
var separation := Vector3.ZERO
var _speed := 0.0
var _phase := 0.0
var _distance := 0.0
var _born := 0.0
var _body: MeshInstance3D
var _rotors: Array[MeshInstance3D] = []
var _optic: MeshInstance3D
static var _effects := {}
static var _parts := {}

func setup(art: Art, crawler: bool, health: int, sequence: int) -> void:
	heavy = crawler
	hp = health
	_phase = sequence * 2.4
	art.robot(self,heavy)
	_body = get_child(0)
	if not _parts.has(heavy):
		_parts[heavy] = _rollers() if heavy else _propeller()
	for side in [-1,1]:
		var part := MeshInstance3D.new()
		part.mesh = _parts[heavy]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_body.add_child(part)
		part.position = Vector3(1.168*side,.49,0) if heavy else Vector3(.815*side,1.61,0)
		_rotors.append(part)
	_optic = art.box(_body,Vector3(0,1.15,.751),Vector3(.854,.12,.052),IDLE) if heavy else art.drum(_body,Vector3(0,1.12,.738),.13,.034,IDLE)
	if not heavy:
		_optic.rotation.x = PI/2
	_optic.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_optic.material_override = _glow(IDLE)

static func _glow(tint: Color) -> StandardMaterial3D:
	if not _effects.has(tint):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tint
		if tint.a < 1.0:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_effects[tint] = mat
	return _effects[tint]

static func _propeller() -> ArrayMesh:
	var b := Builder.new()
	b.rod(Vector3.ZERO,Vector3.UP*.08,.084,Art.GOLD,8,.041)
	for i in 3:
		var angle := TAU*i/3.0
		b.plate(Vector3(cos(angle),0,-sin(angle))*.24,Vector3(.394,.025,.085),Art.STEEL,.009,Vector3(.21,angle,0))
	return b.bake()

static func _rollers() -> ArrayMesh:
	var b := Builder.new()
	b.rod(Vector3.LEFT*.06,Vector3.RIGHT*.06,.378,Art.STEEL,14)
	b.rod(Vector3.LEFT*.088,Vector3.RIGHT*.088,.223,Art.INK,10)
	for i in 6:
		var p := Vector3(0,sin(i*PI/3),cos(i*PI/3))*.264
		b.rod(p-Vector3.RIGHT*.082,p+Vector3.RIGHT*.082,.046,Art.GOLD,6)
	return b.bake()

func impact() -> void:
	flash = .105
	_body.material_overlay = _glow(Color("fff3bb7a"))

func push_away(from: Vector3) -> void:
	var away := position - from
	away.y = 0
	if away.is_zero_approx():
		away = Vector3.FORWARD.rotated(Vector3.UP,_phase)
	var next:Vector3=position
	var bound:=Yard.EDGE if yard else EDGE
	for i in 8:
		var point:Vector3=(next + away.normalized()).clampf(-bound,bound)
		next=Yard.fit_bot(next,point) if yard else point
	position=next
	stun = 2.0

# Project a circular footprint out of the oriented chassis, including corners.
func separate(car:Node3D) -> bool:
	var p:=car.basis.inverse()*(position-car.position)
	var q:=Vector2(p.x,p.z)
	var edge:=q.clamp(Vector2(-1.32,-2.02),Vector2(1.32,2.02))
	var radius:=.82 if heavy else .61
	var offset:=q-edge
	if offset.length_squared()>radius*radius: return false
	if offset.is_zero_approx():
		if 1.32-absf(q.x)<2.02-absf(q.y):
			offset=Vector2.RIGHT if q.x>=0 else Vector2.LEFT
			edge.x=1.32*offset.x
		else:
			offset=Vector2.DOWN if q.y>=0 else Vector2.UP
			edge.y=2.02*offset.y
	q=edge+offset.normalized()*radius
	var projected:=car.position+car.basis*Vector3(q.x,p.y,q.y)
	position=Yard.fit_bot(position,projected) if yard else projected
	return true

func advance(delta: float, target: Vector3, velocity: Vector3, pressure: float, car:Node3D=null) -> bool:
	var to_target := target-position
	to_target.y=0.
	var d := to_target.length()
	stun = maxf(0,stun-delta)
	_phase += delta * (3.3 if heavy else 5.2)
	_born = minf(1.0,_born + delta * 4)
	var contact := separate(car) if car else d < (2.18 if heavy else 1.75)
	var aim := to_target
	var detour:=1.
	if stun <= 0.0:
		# Tracked units intercept. Drones break sideways at range and close in head on.
		aim += velocity * minf(.68 if heavy else .21, maxf(0,d-3)*.07)
		if yard:
			var next:=Yard.steer(Vector2(position.x,position.z),Vector2(position.x+aim.x,position.z+aim.z),1. if heavy else -1.)
			if next.distance_squared_to(Vector2(position.x+aim.x,position.z+aim.z))>.001:
				detour=clampf(1.-absf(angle_difference(rotation.y,atan2(next.x-position.x,next.y-position.z)))*.32,.22,1.)
			aim=Vector3(next.x-position.x,0,next.y-position.z)
		aim = aim.normalized()
		if not heavy and detour>.96:
			aim = aim.rotated(Vector3.UP,.49 * sin(_phase*.62)*smoothstep(2.0,7.0,d))
		if not aim.is_zero_approx():
			rotation.y = rotate_toward(rotation.y, atan2(aim.x,aim.z),delta * (2.9 if heavy else 7.6))
	var desired := (3.15 if heavy else 4.65) * (1.0 + pressure*.23)*detour
	if contact or stun>0:
		desired = 0
	_speed = move_toward(_speed,desired,delta * (12 if heavy else 29))
	var travel := transform.basis.z * _speed + separation
	var bound:=Yard.EDGE if yard else EDGE
	var candidate:Vector3=(position + travel*delta).clampf(-bound,bound)
	position=Yard.fit_bot(position,candidate) if yard else candidate
	_distance += _speed * delta
	_animate(delta,d)
	if car: contact=separate(car) or contact
	if contact and car and velocity.length_squared()>16.:
		var side:=car.basis.x
		var escape:=position+side*signf((position-car.position).dot(side)+.0001)*delta*velocity.length()*.75
		position=Yard.fit_bot(position,escape) if yard else escape
		separate(car)
	return contact and stun<=0

func _animate(delta: float, d: float) -> void:
	if flash>0:
		flash = maxf(0,flash-delta)
		if flash==0:
			_body.material_overlay = null
	_body.rotation.x = flash * 1.16
	_body.rotation.z = .19 if stun>0 else (.025 if heavy else .17)*sin(_phase)
	_body.position.y = .035*sin(_distance*6.8) if heavy else .145*sin(_phase) - (.27 if stun>0 else 0.0)
	if not yard:
		_body.position.y -= (1.0-_born)**2 * (1.3 if heavy else -2.0)
	_optic.material_override = _glow(STOP if stun>0 else (ALERT if d<6 else IDLE))
	if d>26:
		return
	if heavy:
		for roller in _rotors:
			roller.rotation.x = _distance/.378
	else:
		var angle := _phase * (1.0 if stun>0 else 5.0)
		_rotors[0].rotation.y = angle
		_rotors[1].rotation.y = -angle

# Visual clock only. The client never advances AI or deals contact damage.
func replica(delta:float, travel:float, distance:float) -> void:
	_phase+=delta*(3.3 if heavy else 5.2)
	_distance+=travel
	_born=minf(1.,_born+delta*4)
	_animate(delta,distance)
