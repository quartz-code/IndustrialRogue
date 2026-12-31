extends "res://director/machine_fx.gd"
## The blast leaves the bore on launch. Ground impacts are signalled later,
## when a round reaches its lock. All lifetimes use the arena clock.
const EMBER := Color("ff5230")
const ICE := Color("b0edff")
const SOOT := Color("46384bc4")
const FLASH_TIME := .123
var flare := OmniLight3D.new()
var flash_meshes: Array[MeshInstance3D] = []
var flash_life: Array[float] = [0.,0.]
var flash_scale: Array[float] = [0.,0.]
var arcs: Array[OmniLight3D] = []
var pools: Array[MeshInstance3D] = []
var arc_life: Array[float] = [0.,0.]

# An opaque tapered core stays white inside the translucent dust batch.
# Use local -Z for the bore axis and a short crown at the expansion point.
func _plume() -> ArrayMesh:
	var mesh := preload("res://models/mesh_builder.gd").new()
	var nose := Vector3.FORWARD
	mesh.rod(Vector3.ZERO,nose*1.22,.58,Color.WHITE,9,1.02)
	mesh.rod(nose*1.22,nose*5.4,1.02,Color.WHITE,9,0.)
	for j in 9:
		var arm := Vector3.RIGHT.rotated(nose,TAU*j/9.)
		var point := arm*(1.9+.74*sin(j*4.))+nose*(2.5+.81*cos(j*3.))
		mesh.rod(nose*.64+arm*.71,point,.49,Color.WHITE,5,0.)
	for j in mesh.verts.size():
		var v := mesh.verts[j]
		var heat := smoothstep(.91,2.44,Vector2(v.x,v.y).length()+.24*absf(v.z))
		mesh.colors[j] = Color.WHITE.lerp(YELLOW,heat).lerp(EMBER,heat*heat)
	var shape := mesh.bake()
	var mat := shape.surface_get_material(0) as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return shape

func _pool() -> PlaneMesh:
	# The workshop floor is unshaded. Give each contact a depth-tested
	# patch of reflected heat, leaving the hazard markings visible.
	var plane := PlaneMesh.new()
	plane.size = Vector2(8.,8.)
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void fragment() {
	float r = 2.*length(UV-.5);
	ALBEDO = mix(vec3(1.,.18,.03), vec3(1.,.97,.75), 1.-smoothstep(.0,.43,r));
	ALPHA = (1.-smoothstep(.08,1.,r))/(1.+7.*r*r);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	plane.material = mat
	return plane

func _ready() -> void:
	super._ready()
	add_child(flare)
	flare.omni_range = 13.
	flare.light_color = Color("ff994f")
	flare.light_energy = 0.
	var flame := _plume()
	var heat := _pool()
	for i in 2:
		var light := OmniLight3D.new()
		light.omni_range = 8.
		light.light_color = Color("ff9740")
		light.light_energy = 0.
		light.hide()
		add_child(light)
		arcs.append(light)
		for surface: Mesh in [flame,heat]:
			var node := MeshInstance3D.new()
			node.mesh = surface
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.hide()
			add_child(node)
			if surface==flame: flash_meshes.append(node)
			else: pools.append(node)

func tick(dt: float, actor: Node3D, speed: float) -> void:
	flare.light_energy = move_toward(flare.light_energy,0.,dt*49.)
	for i in 2:
		if flash_life[i]>0.:
			flash_life[i] = maxf(0.,flash_life[i]-dt)
			var u := 1.-flash_life[i]/FLASH_TIME
			flash_meshes[i].visible = flash_life[i]>0.
			if flash_meshes[i].visible:
				var spread := 1.-smoothstep(.34,1.,u)
				flash_meshes[i].scale = Vector3(spread,spread,1.-u*u)*flash_scale[i]
		if arc_life[i]>0.:
			arc_life[i] = maxf(0.,arc_life[i]-dt)
			var gain := smoothstep(0.,.09,arc_life[i])
			arcs[i].visible = gain>0. and Rendering.level>0
			arcs[i].light_energy = gain*6.2
			pools[i].visible = gain>0.
			if gain>0.: pools[i].scale = Vector3(gain,1.,gain)
	super.tick(dt,actor,speed)

func muzzle_flash(a: Vector3, b: Vector3, scale_factor := 1.) -> void:
	var ray := b-a
	if ray.length_squared()<.01: return
	var axis := ray.normalized()
	var frame := Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.98 else Vector3.RIGHT)
	# The pilot and the driver can fire during the same frame.
	var slot := 0 if scale_factor>=.5 else 1
	flash_life[slot] = FLASH_TIME
	flash_scale[slot] = minf(scale_factor,ray.length()/5.4)
	flash_meshes[slot].transform = Transform3D(frame.rotated(axis,_rng.randf()*TAU),a)
	flash_meshes[slot].scale = Vector3.ONE*flash_scale[slot]
	flash_meshes[slot].show()

func volley(a: Vector3, b: Vector3) -> void:
	var ray := b-a
	if ray.length_squared()<.01: return
	var axis := ray.normalized()
	var frame := Basis.looking_at(axis,Vector3.UP if absf(axis.y)<.98 else Vector3.RIGHT)
	flare.position = a+axis
	flare.light_color = Color("ff994f")
	flare.light_energy = 8.
	muzzle_flash(a,b)
	_add(Kind.RING,a,axis*16.,Vector3(3.1,3.,3.1),HOT,.19,Basis(Quaternion(Vector3.UP,axis)))
	_add(Kind.CLOUD,a+axis*1.3,axis*5.,Vector3(3.1,3.1,5.1),Color("ff942571"),.135,frame)
	for i in 8:
		var arm := frame.x.rotated(axis,i*TAU/8.)
		var jet := (arm*_rng.randf_range(.33,.86)+axis).normalized()
		_add(Kind.STREAK,a+jet*2.,jet*_rng.randf_range(15.,26.),Vector3(.085,.085,1.93),HOT if i%2 else EMBER,
			.205,Basis.looking_at(jet,axis))
		if i%2==0:
			_add(Kind.CLOUD,a+arm*.94,arm*5.-axis*2.+Vector3.UP*2.,Vector3.ONE*2.15,
				Color("c1c9d08a"),.43)

# Emit at 64 ms intervals per live cannon. At the maximum setting both
# fans together use at most 60 of 96 streaks before the next batch.
func cutting(a: Vector3, b: Vector3, index: int) -> void:
	var axis := a.direction_to(b)
	var contact := b+Vector3.UP*.23
	arcs[index].position = contact+Vector3.UP*.77
	pools[index].position = b+Vector3.UP*.079
	arc_life[index] = .18
	_add(Kind.CLOUD,a+axis*.38,axis*.7,Vector3.ONE*1.95,Color("ff426fbd"),.11)
	_add(Kind.CLOUD,contact,Vector3.UP*3.7,Vector3(2.,2.8,2.),HOT,.144)
	_add(Kind.CLOUD,contact,Vector3.UP*4.+axis*1.5,Vector3.ONE*1.8,SOOT,.35)
	var count := 4+Rendering.level
	var phase := _rng.randf()*TAU
	for i in count:
		var out := Vector3.RIGHT.rotated(Vector3.UP,phase+TAU*i/count)
		var aim := (out+Vector3.UP*_rng.randf_range(.24,1.85)).normalized()
		var tint := HOT if i%3==0 else (YELLOW if i%3==1 else EMBER)
		var length := _rng.randf_range(1.3,3.55)
		_add(Kind.STREAK,contact+aim*length*.46,aim*_rng.randf_range(12.,27.),
			Vector3(.102,.102,length),tint,_rng.randf_range(.18,.31),Basis.looking_at(aim))
		if i==0:
			_add(Kind.SHARD,contact,aim*12.,Vector3(.19,.28,.32),EMBER,.46)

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
