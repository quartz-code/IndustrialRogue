extends "res://director/machine_fx.gd"
## Signals are synchronous with damage. All flight, smoke and decay run on
## the arena clock in the existing fixed-size MultiMesh pools.
const EMBER := Color("ff5230")
const ICE := Color("b0edff")
const SOOT := Color("46384bc4")
var flare := OmniLight3D.new()

func _ready() -> void:
	super._ready()
	add_child(flare)
	flare.omni_range = 13.
	flare.light_color = Color("ff994f")
	flare.light_energy = 0.

func tick(dt: float, actor: Node3D, speed: float) -> void:
	flare.light_energy = move_toward(flare.light_energy,0.,dt*49.)
	super.tick(dt,actor,speed)

func volley(a: Vector3, b: Vector3) -> void:
	var ray := b-a
	if ray.length_squared()<.01: return
	var axis := ray.normalized()
	var frame := Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.98 else Vector3.RIGHT)
	flare.position = a+axis
	flare.light_color = Color("ff994f")
	flare.light_energy = 7.
	# Two nested retracting traces and an expanding pressure front at the bore.
	_add(Kind.TRACE,a+ray*.5,Vector3.ZERO,Vector3(.34,.34,ray.length()),HOT,.15,frame)
	_add(Kind.TRACE,a+ray*.5,Vector3.ZERO,Vector3(.72,.72,ray.length()),Color("ff2c48a8"),.2,frame)
	_add(Kind.RING,a,axis*16.,Vector3(3.1,3.,3.1),HOT,.19,Basis(Quaternion(Vector3.UP,axis)))
	_add(Kind.CLOUD,a+axis*1.6,axis*5.,Vector3(3.7,3.7,7.),HOT,.155,frame)
	for i in 8:
		var arm := frame.x.rotated(axis,i*TAU/8.)
		var jet := (arm*.74+axis).normalized()
		_add(Kind.STREAK,a+jet*1.3,jet*12.,Vector3(.24,.24,2.88),HOT if i%2 else EMBER,
			.18,Basis.looking_at(jet,axis))
		if i%2==0:
			_add(Kind.CLOUD,a+jet,arm*5.+axis*4.+Vector3.UP*2.,Vector3.ONE*2.35,
				Color("c1c9d0ab"),.48)

# Each round must leave enough room for the next one in the same burst.
# A cold blade strike sprays swarf. A shell throws a crown of burning fuel.
func hit_floor(p: Vector3, radius: float, steel: bool) -> void:
	var base := p+Vector3.UP*.35
	var tint := ICE if steel else HOT
	_add(Kind.RING,base,Vector3.ZERO,Vector3(radius,6.,radius),tint,.29)
	_add(Kind.RING,base,Vector3.UP*1.9,Vector3(radius,3.,radius),tint if steel else EMBER,.39)
	_add(Kind.CLOUD,base,Vector3.UP*5.,Vector3(4.,5.,4.),tint,.21)
	var jets := 5+Rendering.level
	for i in jets:
		var ray := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/jets)
		var drift := ray*radius*_rng.randf_range(.85,1.3)
		var lift := _rng.randf_range(3.,10.)
		var point := base+ray*.73
		if not steel:
			_add(Kind.CLOUD,point,drift+Vector3.UP*lift,Vector3(2.5,4.,2.5),
				YELLOW if i%2 else EMBER,.34)
		_add(Kind.CLOUD,point,drift+Vector3.UP*lift*.52,Vector3.ONE*2.9,
			Color("8c9db1ad") if steel else SOOT,.68)
		_add(Kind.SHARD,point,drift*1.75+Vector3.UP*lift*1.24,Vector3(.3,.45,.69),
			Color("2d2839"),.98)
	for i in (27 if steel else 13)+Rendering.level*3:
		var axis := Vector3.RIGHT.rotated(Vector3.UP,_rng.randf()*TAU)
		var dir := (axis+Vector3.UP*_rng.randf_range(.11,1.56)).normalized()
		var size := _rng.randf_range(1.3,4.)
		_add(Kind.STREAK,base+dir*size*.49,dir*_rng.randf_range(12.,27.),
			Vector3(.12,.12,size),tint if i%3 else YELLOW,
			_rng.randf_range(.24,.43),Basis.looking_at(dir))

func ram_contact(at: Vector3, direction: Vector3) -> void:
	var center := at+Vector3.UP*1.46
	_add(Kind.CLOUD,center,Vector3.UP*4.,Vector3.ONE*4.8,HOT,.16)
	_add(Kind.RING,center,direction*7.,Vector3(4.5,4.,4.5),HOT,.29,
		Basis(Quaternion(Vector3.UP,direction)))
	for i in 18:
		var ray := direction.rotated(Vector3.UP,_rng.randf_range(-1.22,1.22))
		var dir := (ray+Vector3.UP*_rng.randf_range(.15,1.)).normalized()
		_add(Kind.STREAK,center+dir*1.3,dir*_rng.randf_range(10.,28.),
			Vector3(.12,.12,3.2),YELLOW if i%2 else HOT,.41,Basis.looking_at(dir))
		if i%3==0:
			_add(Kind.SHARD,center,dir*11.,Vector3(.17,.24,.62),EMBER,.84)

# Flakes from the vertical steel face fly back into the hall. A normal
# running step would send most of the sparks behind the wall.
func blade_contact(point: Vector3, travel: Vector3, sliding: bool) -> void:
	if point.z> -52.5 or point.y<7. or point.y>15.:
		super.blade_contact(point,travel,sliding)
		return
	flare.position = point+Vector3.BACK
	flare.light_color = ICE
	flare.light_energy = 9.
	_add(Kind.CLOUD,point,Vector3.BACK*3.,Vector3.ONE*2.35,ICE,.17)
	for i in 28:
		var ray := Vector3(_rng.randf_range(-.92,.92),_rng.randf_range(-1.,.51),_rng.randf_range(.1,1.)).normalized()
		var size := _rng.randf_range(.85,2.4)
		_add(Kind.STREAK,point+ray*size*.5,ray*_rng.randf_range(7.,20.),
			Vector3(.084,.084,size),HOT if i%3 else ICE,_rng.randf_range(.18,.4),Basis.looking_at(ray))
