extends Node3D

const Yard=preload("res://models/scrapyard.gd")
const Art = preload("res://art.gd")
const Builder = preload("res://models/mesh_builder.gd")
const EDGE := 43.0
var edge_limit := EDGE
const IDLE := Color("ffcb51")
const ALERT := Color("ff4f2d")
const STOP := Color("81c4b8")

var yard:=false
var footprint:=.82
var clearance:=.92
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
	flash = .14
	_body.material_overlay = _glow(Color("fff3bbbc"))

func push_away(from: Vector3) -> void:
	var away := position - from
	away.y = 0
	if away.is_zero_approx():
		away = Vector3.FORWARD.rotated(Vector3.UP,_phase)
	var next:Vector3=position
	var bound:=Yard.EDGE if yard else edge_limit
	for i in 8:
		var point:Vector3=(next + away.normalized()).clampf(-bound,bound)
		next=Yard.fit_bot(next,point,clearance) if yard else point
	position=next
	stun = 2.0
	recover()

func contact_radius(_origin:Vector3) -> float:
	return footprint if heavy else .61

# Project a circular footprint out of the oriented chassis, including corners.
func separate(car:Node3D,origin:Vector3=Vector3.INF) -> bool:
	if origin==Vector3.INF: origin=car.position
	var p:=car.basis.inverse()*(position-origin)
	var q:=Vector2(p.x,p.z)
	var edge:=q.clamp(Vector2(-1.32,-2.02),Vector2(1.32,2.02))
	var radius:=contact_radius(origin)
	var offset:=q-edge
	if offset.length_squared()>radius*radius+.00001: return false
	if offset.is_zero_approx():
		if 1.32-absf(q.x)<2.02-absf(q.y):
			offset=Vector2.RIGHT if q.x>=0 else Vector2.LEFT
			edge.x=1.32*offset.x
		else:
			offset=Vector2.DOWN if q.y>=0 else Vector2.UP
			edge.y=2.02*offset.y
	q=edge+offset.normalized()*radius
	var projected:=origin+car.basis*Vector3(q.x,p.y,q.y)
	if yard and not Yard.clear(Vector2(projected.x,projected.z),clearance):
		# Against a wall, slide along the bumper to the nearest free corner.
		var along_z:=absf(offset.x)>=absf(offset.y)
		for n in range(1,11):
			for side:int in [1,-1]:
				var sign_x:=side*(1 if (edge.y if along_z else edge.x)>=0 else -1)
				var corner:=Vector2(edge.x,sign_x*(2.02+radius)) if along_z else Vector2(sign_x*(1.32+radius),edge.y)
				corner=corner.move_toward(Vector2(0,corner.y) if along_z else Vector2(corner.x,0),n*.24)
				var alternate:=origin+car.basis*Vector3(corner.x,p.y,corner.y)
				if maxf(absf(alternate.x),absf(alternate.z))<=Yard.EDGE and Yard.clear(Vector2(alternate.x,alternate.z),clearance):
					position=Yard.on_ground(alternate)
					return true
	position=Yard.fit_bot(position,projected,clearance) if yard else projected
	return true

enum Phase { CHASE, WINDUP, STRIKE, RECOVER }
# Range in metres, times in seconds. A committed attack never steers.
const DRONE:={range=6.6,wind=.45,speed=21.,duration=.39,rest=1.5,retreat=10.,damage=10}
const TRACK:={range=9.,wind=.85,speed=16.,duration=.72,rest=1.85,retreat=3.,damage=18}
const STEP:=.36
var phase:=Phase.CHASE
var remaining:=0.
var locked_id:=0
var hit_point:=Vector3.ZERO
var previous:Dictionary={}
var warning:MeshInstance3D
static var arrows:ArrayMesh
signal winding(pos:Vector3,crawler:bool)

func tuning() -> Dictionary:
	return TRACK if heavy else DRONE

func recover() -> void:
	phase=Phase.RECOVER
	remaining=tuning().rest
	locked_id=0
	_speed=0.

func _wind(direction:Vector3,car:Node3D) -> void:
	phase=Phase.WINDUP
	remaining=tuning().wind
	locked_id=car.get_instance_id()
	rotation.y=atan2(direction.x,direction.z)
	_speed=0.
	winding.emit(position,heavy)

func _warning() -> void:
	if not arrows:
		var b:=Builder.new()
		for i in 3:
			for side in [-1,1]:
				var z:=1.26+i*.6
				b.rod(Vector3(side*.48,0,z),Vector3(0,0,z+.31),.064,Color.WHITE,5)
		arrows=b.bake()
	warning=MeshInstance3D.new()
	warning.mesh=arrows
	warning.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	warning.position.y=.24
	add_child(warning)

func _chase(delta:float,aim:Vector3,velocity:Vector3,pressure:float,d:float) -> Vector3:
	var detour:=1.
	aim += velocity * minf(.68 if heavy else .21, maxf(0,d-3)*.07)
	if yard:
		var next:=Yard.steer(Vector2(position.x,position.z),Vector2(position.x+aim.x,position.z+aim.z),1. if heavy else -1.,clearance+.38)
		if next.distance_squared_to(Vector2(position.x+aim.x,position.z+aim.z))>.001:
			detour=clampf(1.-absf(angle_difference(rotation.y,atan2(next.x-position.x,next.y-position.z)))*.32,.22,1.)
		aim=Vector3(next.x-position.x,0,next.y-position.z)
	aim=aim.normalized()
	if not heavy and detour>.96:
		aim=aim.rotated(Vector3.UP,.49*sin(_phase*.62)*smoothstep(2.,7.,d))
	if not aim.is_zero_approx():
		rotation.y=rotate_toward(rotation.y,atan2(aim.x,aim.z),delta*(2.9 if heavy else 7.6))
	var desired:=(3.15 if heavy else 4.65)*(1.+pressure*.23)*detour
	_speed=move_toward(_speed,desired,delta*(12 if heavy else 29))
	return transform.basis.z*_speed+separation

func _clear_lane(direction:Vector3,d:float) -> bool:
	if not yard: return true
	for i in range(1,ceili(d/.6)):
		var p:=position+direction*(i*.6)
		if not Yard.clear(Vector2(p.x,p.z),.92): return false
	return true

func advance(delta:float,target:Vector3,velocity:Vector3,pressure:float,car:Node3D=null,bodies:Array=[]) -> bool:
	var aim:=target-position
	aim.y=0.
	var d:=aim.length()
	var config:=tuning()
	stun=maxf(0.,stun-delta)
	_phase+=delta*(3.3 if heavy else 5.2)
	_born=minf(1.,_born+delta*4.)
	if locked_id and (stun>0 or not car or locked_id!=car.get_instance_id()): recover()
	var travel:=Vector3.ZERO
	var step_time:=delta
	var striking:=phase==Phase.STRIKE
	if stun<=0:
		match phase:
			Phase.CHASE:
				if car and d>.01 and d<=config.range and _clear_lane(aim/d,d):
					_wind(aim/d,car)
				else:
					travel=_chase(delta,aim,velocity,pressure,d)
			Phase.WINDUP:
				remaining-=delta
				if remaining<=.00001:
					phase=Phase.STRIKE
					remaining=config.duration
			Phase.STRIKE:
				step_time=minf(delta,remaining)
				travel=transform.basis.z*config.speed
				remaining-=step_time
			Phase.RECOVER:
				remaining-=delta
				travel=-transform.basis.z*config.retreat*maxf(0.,1.-(config.rest-remaining)*(1.8 if heavy else 1.))
				if remaining<=0: phase=Phase.CHASE
	if bodies.is_empty() and car: bodies=[car]
	# Bound relative travel per collision sample, also when the car crosses a stationary bot.
	var movement:=travel*step_time
	var span:=0.
	for body:Node3D in bodies:
		var old:Vector3=previous.get(body.get_instance_id(),body.position)
		span=maxf(span,body.position.distance_to(old))
	var count:=maxi(1,ceili((movement.length()+span)/STEP))
	var bound:=Yard.EDGE if yard else edge_limit
	var landed:=false
	for i in count:
		var next:=position+movement/count
		if absf(next.x)>bound or absf(next.z)>bound or (yard and not Yard.clear(Vector2(next.x,next.z),clearance)):
			if phase==Phase.STRIKE: recover()
			if phase!=Phase.CHASE: movement=Vector3.ZERO
			next=next.clampf(-bound,bound) if phase==Phase.CHASE else position
		position=Yard.fit_bot(position,next,clearance) if yard else next
		for body:Node3D in bodies:
			var old:Vector3=previous.get(body.get_instance_id(),body.position)
			var origin:=old.lerp(body.position,float(i+1)/count)
			if not separate(body,origin): continue
			if striking and phase==Phase.STRIKE:
				var toward:=origin-position
				toward.y=0.
				if body==car and transform.basis.z.dot(toward.normalized())>.25:
					landed=true
					hit_point=position+toward.normalized()*contact_radius(origin)+Vector3.UP*.94
				recover()
				movement=Vector3.ZERO
			if span>delta*4.:
				var side:=body.basis.x
				var escape:=position+side*signf((position-origin).dot(side)+.0001)*span/count*.75
				position=Yard.fit_bot(position,escape,clearance) if yard else escape
				separate(body,origin)
	for body:Node3D in bodies:
		previous[body.get_instance_id()]=body.position
	if phase==Phase.STRIKE and remaining<=.00001: recover()
	_distance+=movement.length()
	_animate(delta,d)
	return landed

func _animate(delta: float, d: float) -> void:
	if flash>0:
		flash = maxf(0,flash-delta)
		if flash==0:
			_body.material_overlay = null
	var flinch:=flash/.14
	_body.rotation.x = flinch*(.135 if heavy else .24)*cos((1.-flinch)*5.)
	_body.rotation.z = .19 if stun>0 else (.025 if heavy else .17)*sin(_phase)
	_body.position.y = .035*sin(_distance*6.8) if heavy else .145*sin(_phase) - (.27 if stun>0 else 0.0)
	if not yard:
		_body.position.y -= (1.0-_born)**2 * (1.3 if heavy else -2.0)
	_optic.material_override = _glow(STOP if stun>0 else (ALERT if d<6 else IDLE))
	var charging:=phase==Phase.WINDUP
	if charging and not warning: _warning()
	if warning: warning.visible=charging
	_optic.scale=Vector3.ONE
	if charging:
		var t:float=1.-remaining/tuning().wind
		_body.rotation.x-=.21*t
		_body.position.y+=(-.12 if heavy else .36)*t
		_body.position.z=-.22*t
		_optic.scale=Vector3.ONE*(1.+t*.55)
		_optic.material_override=_glow(Color("fffbd4"))
		warning.material_override=_glow(Color("ff4b22") if t>.55 else Color("ffce32"))
		warning.scale.z=.75+.45*t
	elif phase==Phase.STRIKE:
		_body.position.z=.1
		_body.rotation.x+=.22
		_optic.material_override=_glow(Color("ff300c"))
	elif phase==Phase.RECOVER:
		var recoil:=clampf(1.-(tuning().rest-remaining)*4.,0.,1.)
		_body.rotation.x-=.31*recoil
		_body.position.z=-.2*recoil
		_optic.material_override=_glow(STOP)
	else: _body.position.z=0.
	_body.position.z-=flinch*flinch*(.09 if heavy else .19)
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
