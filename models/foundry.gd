extends Node3D
## Production equipment is batched once. The drive clock comes from the fight.
const Plant = preload("res://director/foundry.gd")
const Rig = preload("res://models/kuzma.gd")
const MeshBatch = preload("res://models/mesh_builder.gd")
const Art = preload("res://art.gd")
const Bot = preload("res://models/bots.gd")
const DARK := Color("111923")
const IRON := Color("344658")
const GREY := Color("74889a")
const PALE := Color("b1c7d2")
const PAINT := Color("e49f32")
const HOT := Color("ff7137")
const SIDES := [-1.,1.]
var loads: Array[MeshInstance3D] = []
var wheels: Array[MeshInstance3D] = []
var pits: Array[OmniLight3D] = []
var panels: Array[MeshInstance3D] = []
var indicators: Array[Label3D] = []
var feed_signs: Array[Label3D] = []
var pour := ShaderMaterial.new()
var flare := ShaderMaterial.new()
var floor_mat: ShaderMaterial
var lines := PackedVector4Array()

func build(art: Art, plant: Plant, floor_shader: ShaderMaterial) -> void:
	floor_mat = floor_shader
	floor_mat.set_shader_parameter("limits",Vector3(Plant.EDGE,Plant.HALF,Plant.VAT))
	floor_mat.set_shader_parameter("service_radius",Plant.RADIUS)
	floor_mat.set_shader_parameter("service",PackedVector2Array([Vector2(Plant.PADS[0].x,Plant.PADS[0].z),Vector2(Plant.PADS[1].x,Plant.PADS[1].z)]))
	lines.resize(2)
	pour.shader = preload("res://assets/shaders/pour.gdshader")
	flare.shader = preload("res://assets/shaders/foundry_sparks.gdshader")
	var rotor := _rotor()
	for i in 2:
		var frame := art.group(self,Vector3(0,0,Plant.LANES[i]))
		if i==1: frame.rotation.y = PI
		_line(frame,art,rotor,i)
		_dock(art,Plant.PADS[i],i)
	var pieces := [_gear(),_motor(),_crank()]
	for cargo in plant.cargo:
		var part := Rig.part(self,pieces[cargo.kind],"Salvage")
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		loads.append(part)
	animate(plant)

func _line(frame: Node3D, art: Art, rotor: ArrayMesh, i: int) -> void:
	var steel := MeshBatch.new()
	var hot := MeshBatch.new()
	# Feed aperture and two ribbed columns stand outside the driving surface.
	steel.plate(Vector3(-39.6,4.7,0),Vector3(2.,9.4,13.2),DARK,.23)
	steel.plate(Vector3(-37.9,6.54,0),Vector3(3.2,3.54,12.),IRON,.45)
	for j in 9:
		steel.plate(Vector3(-38.46,.21+j*.53,0),Vector3(.32,.23,10.),IRON)
	for s: float in SIDES:
		steel.plate(Vector3(-38.4,3.42,s*5.45),Vector3(1.6,7.3,1.3),PAINT,.19)
		hot.plate(Vector3(-37.59,2.4,s*5.45),Vector3(.08,3.12,.25),HOT)
		for j in 3:
			var x := -29.+j*23.
			steel.plate(Vector3(x,.027,s*4.82),Vector3(22.84,.054,.21),GREY)
		for j in 33:
			var x := -37.+1.92*j
			steel.plate(Vector3(x,.061,s*5.08),Vector3(1.52,.12,.34),DARK,.04)
			steel.plate(Vector3(x,.125,s*5.08),Vector3(.73,.057,.22),PAINT if j%3==0 else GREY)
		# Twin kiln towers support a refractory spout and cooling manifolds.
		steel.rod(Vector3(38.86,0,5.45*s),Vector3(38.86,18.,5.45*s),1.83,DARK,12)
		for j in 8:
			var y := 1.24+j*2.15
			steel.rod(Vector3(38.86,y,s*5.45),Vector3(38.86,y+.43,s*5.45),2.02,IRON,12)
			steel.plate(Vector3(37.09,y+.92,s*5.45),Vector3(.38,1.04,1.7),PAINT,.16)
		steel.rod(Vector3(38.39,12.,s*5.45),Vector3(33.64,8.35,s*3.1),.68,GREY,10)
		steel.rod(Vector3(33.64,8.35,s*3.1),Vector3(33.64,6.,s*3.1),.68,DARK,10)
		steel.plate(Vector3(36.,5.9,s*3.12),Vector3(6.6,2.,.79),PAINT,.17)
		hot.plate(Vector3(39.16,2.42,s*3.25),Vector3(.36,4.69,.55),HOT)
		for j in 6:
			steel.plate(Vector3(27.+j*1.95,.16,s*6.86),Vector3(1.86,.32,.49),IRON,.08)
	# Behind the falling metal the mould turns on a horizontal axle.
	steel.plate(Vector3(36.,5.71,0),Vector3(6.4,1.03,6.1),DARK,.23)
	steel.plate(Vector3(33.34,5.28,0),Vector3(1.43,.46,5.77),GREY,.18)
	hot.plate(Vector3(33.38,5.14,0),Vector3(1.55,.33,4.46),HOT)
	var wheel := Rig.part(frame,rotor,"Drive")
	wheel.position = Vector3(36.76,11.38,0)
	wheels.append(wheel)
	steel.plate(Vector3(35.62,16.,0),Vector3(7.5,2.15,13.54),DARK,.25)
	var signboard := art.sign3(frame,Vector3(31.8,15.92,0),"ПЛАВКА   /   0%d"%(i+1),Color("ffc477"),.019)
	signboard.rotation.y = -PI*.5
	var label := art.sign3(frame,Vector3(-36.22,6.53,0),"ПОДАЧА   /   0%d"%(i+1),PALE,.019)
	label.rotation.y = PI*.5
	feed_signs.append(label)
	Rig.part(frame,steel.bake(),"CastingLine")
	Rig.part(frame,hot.bake(),"Tuyeres").material_override = Bot._glow(HOT)
	var flow := art.box(frame,Vector3(33.22,2.57,0),Vector3(1.41,5.31,4.21),HOT)
	var stream := flow.mesh as BoxMesh
	stream.subdivide_height = 30
	stream.subdivide_depth = 18
	flow.extra_cull_margin = 1.4
	flow.material_override = pour
	flow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var molten := OmniLight3D.new()
	frame.add_child(molten)
	molten.position = Vector3(30.2,2.47,0)
	molten.light_color = Color("ff7536")
	molten.omni_range = 22.
	molten.omni_attenuation = .91
	pits.append(molten)
	var motes := MeshBatch.new()
	for j in 72:
		var origin := Vector3((j%9)*.81-3.24,0,(j/9-3.5)*1.25)
		motes.rod(origin,origin+Vector3.UP*(.1+.05*(j%5)),.033,HOT,4)
	var sparks := Rig.part(frame,motes.bake(),"Spatter")
	sparks.material_override = flare
	sparks.position = Vector3(31.7,.1,0)
	sparks.extra_cull_margin = 8.
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _dock(art: Art, at: Vector3, i: int) -> void:
	var deck := MeshBatch.new()
	var lamps := MeshBatch.new()
	for j in 24:
		var a := j*TAU/24.
		var r := Vector3(sin(a),0,cos(a))
		deck.plate(r*5.18,Vector3(1.28,.14,.49),GREY if j%3==0 else DARK,.054,Vector3(0,a,0))
		lamps.plate(r*5.19+Vector3.UP*.082,Vector3(.61,.022,.14),PALE,.01,Vector3(0,a,0))
	# A suspended switch cabinet leaves the marked service pad traversable.
	for s: float in SIDES:
		deck.rod(Vector3(1.18*s,6.6,0),Vector3(1.18*s,20.,0),.087,GREY,6)
		deck.plate(Vector3(1.7*s,6.16,0),Vector3(.35,2.9,1.2),PAINT,.11)
	deck.plate(Vector3(0,6.16,0),Vector3(3.48,2.72,1.12),IRON,.13)
	for s: float in SIDES:
		deck.plate(Vector3(0,6.21,s*.57),Vector3(2.94,1.65,.18),DARK)
		lamps.plate(Vector3(0,5.05,.59*s),Vector3(2.67,.17,.1),PALE)
		var signboard := art.sign3(self,at+Vector3(0,6.22,s*.7),"ЩИТ   0%d"%(i+1),Rig.ICE,.008)
		if s<0.: signboard.rotation.y = PI
		indicators.append(signboard)
	Rig.part(self,deck.bake(),"PowerRelay").position = at
	var lamps_node := Rig.part(self,lamps.bake(),"ServiceLights")
	lamps_node.position = at
	panels.append(lamps_node)

func _rotor() -> ArrayMesh:
	var b := MeshBatch.new()
	b.rod(Vector3.LEFT*.1,Vector3.RIGHT*.7,3.47,IRON,28)
	b.rod(Vector3.LEFT*.19,Vector3.ZERO,2.87,DARK,24)
	b.rod(Vector3.LEFT*.68,Vector3.ZERO,1.05,PAINT,12)
	for i in 16:
		var a := i*TAU/16.
		var axis := Vector3(0,cos(a),sin(a))
		b.plate(axis*3.56,Vector3(.71,.74,.72),GREY,.11,Vector3(a,0,0))
		if i%2==0:
			b.plate(axis*1.87+Vector3.LEFT*.31,Vector3(.49,2.09,.49),GREY,.12,Vector3(a,0,0))
	return b.bake()

func _gear() -> ArrayMesh:
	var b := MeshBatch.new()
	b.rod(Vector3.ZERO,Vector3.UP*.5,1.05,IRON,16)
	b.rod(Vector3.UP*.5,Vector3.UP*.64,.87,GREY,16)
	b.rod(Vector3.UP*.64,Vector3.UP*.83,.45,DARK,8)
	for i in 12:
		var a := TAU*i/12.
		b.plate(Vector3(sin(a)*1.13,.27,cos(a)*1.13),Vector3(.36,.51,.44),PAINT if i%4==0 else GREY,.067,Vector3(0,a,0))
	return b.bake()

func _motor() -> ArrayMesh:
	var b := MeshBatch.new()
	b.plate(Vector3(0,.15,0),Vector3(2.28,.25,1.65),IRON)
	b.rod(Vector3(-1,.78,0),Vector3(1,.78,0),.65,PAINT,10)
	for i in 6:
		b.rod(Vector3(-.69+.24*i,.78,0),Vector3(-.55+.24*i,.78,0),.7,IRON,10)
	b.rod(Vector3(1.,.78,0),Vector3(1.46,.78,0),.31,PALE,8)
	b.plate(Vector3(0,1.42,0),Vector3(.77,.33,.79),GREY,.06)
	return b.bake()

func _crank() -> ArrayMesh:
	var b := MeshBatch.new()
	b.rod(Vector3(0,.48,-1.34),Vector3(0,.48,1.34),.28,PALE)
	for s: float in SIDES:
		b.rod(Vector3(0,.48,s*.42),Vector3(0,.48,s*.93),.49,IRON)
		b.rod(Vector3(0,.48,s*.56),Vector3(0,.48,s*.71),.54,PAINT)
		b.plate(Vector3(.31*s,.51,.33*s),Vector3(1.23,.86,.27),GREY,.13)
	return b.bake()

func animate(plant: Plant) -> void:
	pour.set_shader_parameter("clock",plant.time)
	flare.set_shader_parameter("clock",plant.time)
	var cut := plant.night and not plant.restored()
	for i in 2:
		lines[i] = Vector4(Plant.LANES[i],Plant.SIGNS[i],plant.metres[i],plant.speed(i))
		wheels[i].rotation.x = plant.metres[i]*(TAU*5./Plant.PERIOD)
		pits[i].light_energy = 4.7+.51*sin(plant.time*6.+i*PI)+.14*sin(plant.time*12.7)
		feed_signs[i].modulate = Color("081422") if cut else PALE
		panels[i].material_override = Bot._glow(Rig.ICE if cut else Color("28495e"))
		for j in 2: indicators[2*i+j].modulate = Rig.ICE if cut else Color("4d6c7d")
	floor_mat.set_shader_parameter("belts",lines)
	floor_mat.set_shader_parameter("plant_time",plant.time)
	floor_mat.set_shader_parameter("charge",plant.power/Plant.REPAIR)
	floor_mat.set_shader_parameter("blackout",cut)
	for j in loads.size():
		var load := plant.cargo[j]
		var part := loads[j]
		part.visible = not load.taken and load.falling<Plant.FALL
		if not part.visible: continue
		var drop := load.falling/Plant.FALL
		part.position = load.point()+Vector3.UP*(.06-2.27*drop*drop)
		part.rotation.z = -Plant.SIGNS[load.lane]*drop*2.57
		part.rotation.y = .4*(j%4)
