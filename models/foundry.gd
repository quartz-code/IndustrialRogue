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
const CREAM := Color("ded0ac")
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
var shadows := PackedVector2Array()

func build(art: Art, plant: Plant, floor_shader: ShaderMaterial) -> void:
	floor_mat = floor_shader
	floor_mat.set_shader_parameter("limits",Vector3(Plant.EDGE,Plant.HALF,Plant.VAT))
	floor_mat.set_shader_parameter("service_radius",Plant.RADIUS)
	floor_mat.set_shader_parameter("service",PackedVector2Array([Vector2(Plant.PADS[0].x,Plant.PADS[0].z),Vector2(Plant.PADS[1].x,Plant.PADS[1].z)]))
	lines.resize(2)
	shadows.resize(plant.cargo.size())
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

# The pair of angled cheeks carries the main feed sprocket. The entire
# assembly stays behind the loading gate except for the elevated drive.
func _feed(frame: Node3D, art: Art, steel: MeshBatch, rotor: ArrayMesh, i: int) -> void:
	steel.plate(Vector3(-39.6,7.8,0),Vector3(2.,15.6,18.),DARK,.3)
	steel.plate(Vector3(-37.45,5.86,0),Vector3(4.,2.68,13.4),IRON,.26)
	steel.plate(Vector3(-35.43,5.88,0),Vector3(.32,1.53,11.46),DARK,.12)
	var label := art.sign3(frame,Vector3(-35.24,5.86,0),"ПОДАЧА   /   0%d"%(i+1),PALE,.018)
	label.rotation.y = PI*.5
	feed_signs.append(label)
	for j in 8:
		steel.plate(Vector3(-38.46,.21+j*.53,0),Vector3(.32,.23,10.),IRON)
	var centre := Vector3(-35.5,11.25,0)
	steel.rod(centre+Vector3.LEFT*4.,centre,4.62,IRON,20)
	steel.rod(centre+Vector3.LEFT*.06,centre+Vector3.RIGHT*.24,4.26,DARK,20)
	var wheel := Rig.part(frame,rotor,"Drive")
	wheel.position = centre+Vector3.RIGHT*1.03
	wheel.rotation.y = PI
	wheels.append(wheel)
	for s: float in SIDES:
		steel.plate(Vector3(-38.69,2.38,s*5.79),Vector3(1.97,4.88,1.89),PAINT,.2)
		steel.plate(Vector3(-38.7,2.42,s*8.01),Vector3(1.91,5.,2.19),IRON,.13)
		steel.plate(Vector3(-36.84,8.1,s*7.26),Vector3(3.44,6.,3.19),CREAM,.34)
		steel.plate(Vector3(-35.27,8.36,s*7.26),Vector3(.69,3.8,2.06),DARK,.21)
		for j in 5:
			steel.plate(Vector3(-34.82,6.99+j*.65,s*7.26),Vector3(.43,.21,1.68),GREY,.045,Vector3(0,0,-.38))
		steel.plate(Vector3(-36.88,13.,s*5.98),Vector3(3.65,7.55,2.17),PAINT,.24,Vector3(-s*.48,0,0))
		var axle := Vector3(-36.7,11.97,s*6.66)
		steel.rod(axle,axle+Vector3.RIGHT*2.08,1.13,DARK,10)
		steel.rod(axle,axle+Vector3.RIGHT*2.26,.66,GREY,8)
		steel.rod(Vector3(-37.,9.,s*8.42),Vector3(-37.,19.,s*8.42),.74,IRON,10)
		steel.rod(Vector3(-37.,18.5,s*8.42),Vector3(-41.,21.,s*8.42),.76,GREY,10)
	steel.plate(Vector3(-36.5,16.18,0),Vector3(4.31,1.37,11.3),IRON,.31)

# A tapered refractory crucible, segmented outer jacket and twin gas mains.
# Leave the overhead crane a clear throat at the middle of the crown.
func _kiln(frame: Node3D, art: Art, steel: MeshBatch, hot: MeshBatch, i: int) -> void:
	var axis := Vector3(37.72,0,0)
	steel.rod(axis+Vector3.UP*5.23,axis+Vector3.UP*9.3,3.61,DARK,20,6.17)
	steel.rod(axis+Vector3.UP*9.,axis+Vector3.UP*14.23,6.,IRON,20)
	steel.rod(axis+Vector3.UP*14.,axis+Vector3.UP*16.5,6.14,DARK,20,4.31)
	steel.rod(axis+Vector3.UP*16.4,axis+Vector3.UP*22.,4.31,IRON,16,3.2)
	for y: float in [9.,13.75]:
		steel.rod(axis+Vector3.UP*y,axis+Vector3.UP*(y+.58),6.58,DARK,20)
		steel.rod(axis+Vector3.UP*(y+.13),axis+Vector3.UP*(y+.34),6.7,GREY,20)
	hot.rod(axis+Vector3.UP*7.64,axis+Vector3.UP*8.2,5.29,HOT,20,5.66)
	hot.rod(axis+Vector3.UP*9.45,axis+Vector3.UP*13.85,6.04,HOT,20)
	for j in range(-5,6):
		var a := j*TAU/20.
		var r := Vector3(-cos(a),0,sin(a))
		var p := axis+r*6.08+Vector3.UP*11.63
		steel.plate(p,Vector3(.83,4.08,1.62),DARK if j%2 else IRON,.18,Vector3(0,a,0))
		steel.plate(p+r*.44,Vector3(.22,2.86,1.04),CREAM if abs(j)>=3 else PAINT,.095,Vector3(0,a,0))
	steel.plate(Vector3(31.07,11.68,0),Vector3(.99,2.06,9.37),DARK,.21)
	var signboard := art.sign3(frame,Vector3(30.52,11.66,0),"ПЛАВКА   /   0%d"%(i+1),Color("ffce79"),.019)
	signboard.rotation.y = -PI*.5
	steel.plate(Vector3(36.,5.8,0),Vector3(7.46,1.32,7.58),IRON,.32)
	steel.plate(Vector3(33.34,5.37,0),Vector3(2.26,.48,6.06),DARK,.12)
	hot.plate(Vector3(33.22,5.13,0),Vector3(1.79,.44,5.19),HOT,.08)
	for s: float in SIDES:
		var stack := Vector3(35.56,0,s*8.7)
		steel.rod(stack+Vector3.UP*6.6,stack+Vector3.UP*21.84,1.75,IRON,12)
		for y: float in [7.3,10.5,14.,18.5,20.72]:
			steel.rod(stack+Vector3.UP*y,stack+Vector3.UP*(y+.49),1.99,PAINT if y==14. else DARK,12)
		var knee := Vector3(32.8,16.84,s*7.84)
		var inlet := Vector3(35.33,10.92,s*4.68)
		steel.rod(inlet,knee,1.04,CREAM,12)
		steel.rod(knee,stack+Vector3.UP*19.75,1.03,CREAM,12)
		steel.rod(knee.lerp(inlet,.12),knee.lerp(stack+Vector3.UP*19.75,.11),1.24,DARK,12)
		steel.rod(knee,knee.lerp(stack+Vector3.UP*19.75,.22),1.26,DARK,12)
		steel.plate(Vector3(38.97,3.7,s*7.99),Vector3(2.39,7.85,5.06),DARK,.32)
		steel.plate(Vector3(36.76,6.94,s*7.91),Vector3(6.47,1.17,5.81),IRON,.21)
		steel.rod(Vector3(38.,4.17,s*7.88),Vector3(34.56,6.67,s*7.88),.51,GREY,8)
		steel.plate(Vector3(35.6,6.16,s*3.47),Vector3(6.83,2.,1.16),PAINT,.23)
		steel.plate(Vector3(38.51,2.95,s*4.74),Vector3(1.86,6.,1.43),IRON,.17)
		hot.plate(Vector3(37.51,2.28,s*4.74),Vector3(.18,4.92,.56),HOT)
		for j in 6:
			steel.plate(Vector3(27.+j*1.95,.16,s*6.86),Vector3(1.86,.32,.49),IRON,.08)

func _line(frame: Node3D, art: Art, rotor: ArrayMesh, i: int) -> void:
	var steel := MeshBatch.new()
	var hot := MeshBatch.new()
	_feed(frame,art,steel,rotor,i)
	_kiln(frame,art,steel,hot,i)
	for s: float in SIDES:
		for j in 3:
			var x := -29.+j*23.
			steel.plate(Vector3(x,.027,s*4.82),Vector3(22.84,.054,.21),GREY)
		for j in 33:
			var x := -37.+1.92*j
			steel.plate(Vector3(x,.061,s*5.08),Vector3(1.52,.12,.34),DARK,.04)
			steel.plate(Vector3(x,.125,s*5.08),Vector3(.73,.057,.22),PAINT if j%3==0 else GREY)
	Rig.part(frame,steel.bake(),"CastingLine")
	Rig.part(frame,hot.bake(),"Tuyeres").material_override = Bot._glow(HOT)
	var flow := art.box(frame,Vector3(33.22,2.57,0),Vector3(1.41,5.31,5.07),HOT)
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
		for j in 7:
			lamps.plate(Vector3((j-3)*.391,5.05,.59*s),Vector3(.326,.21,.1),PALE)
		for t: float in SIDES:
			deck.plate(Vector3(t*1.69,6.85,s*.59),Vector3(.46,.22,.21),GREY,.03)
			deck.plate(Vector3(t*1.69,5.41,s*.59),Vector3(.46,.22,.21),GREY,.03)
		deck.rod(Vector3(s*1.18,7.36,0),Vector3(s*1.18,8.,0),.24,DARK,8)
		var signboard := art.sign3(self,at+Vector3(0,6.22,s*.7),"ЩИТ 0%d"%(i+1),Rig.ICE,.012)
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
		for j in 2: indicators[2*i+j].modulate = Rig.ICE if cut else Color("93bece")
	floor_mat.set_shader_parameter("belts",lines)
	floor_mat.set_shader_parameter("plant_time",plant.time)
	floor_mat.set_shader_parameter("charge",plant.power/Plant.REPAIR)
	floor_mat.set_shader_parameter("blackout",cut)
	for j in loads.size():
		var load := plant.cargo[j]
		var part := loads[j]
		part.visible = not load.taken and load.falling<Plant.FALL
		shadows[j] = Vector2(load.along,load.across) if part.visible else Vector2(1000.,0.)
		if not part.visible: continue
		var drop := load.falling/Plant.FALL
		part.position = load.point()+Vector3.UP*(.06-2.27*drop*drop)
		part.rotation.z = -Plant.SIGNS[load.lane]*drop*2.57
		part.rotation.y = .4*(j%4)
	floor_mat.set_shader_parameter("parts",shadows)
