extends RefCounted

const INK := Color("272924")
const STEEL := Color("666752")
const GOLD := Color("e9a43c")
const WHITE := Color("ffe6bb")
const MINT := Color("ffda88")
const RED := Color("c04625")
var materials := {}

func group(parent: Node, pos := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	parent.add_child(node)
	node.position = pos
	return node

func mesh(parent: Node, pos: Vector3, shape: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	if not materials.has(color):
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
		if color == MINT:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = .42
		if color.a < 1:
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		materials[color] = mat
	shape.material = materials[color]
	node.mesh = shape
	parent.add_child(node)
	node.position = pos
	return node

func box(parent: Node, pos: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return mesh(parent, pos, shape, color)

func drum(parent: Node, pos: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.radial_segments = 10
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	return mesh(parent, pos, shape, color)

func solid(parent: Node, pos: Vector3, size: Vector3, color: Color) -> StaticBody3D:
	var body := StaticBody3D.new()
	parent.add_child(body)
	body.position = pos
	box(body, Vector3.ZERO, size, color)
	collider(body, size)
	return body

func collider(body: CollisionObject3D, size: Vector3) -> CollisionShape3D:
	var hit := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	hit.shape = shape
	body.add_child(hit)
	return hit

func sign3(parent: Node, pos: Vector3, title: String, tint := WHITE, scale_px := 0.006) -> Label3D:
	var label := Label3D.new()
	parent.add_child(label)
	label.position = pos
	label.text = title
	label.font_size = 59
	label.pixel_size = scale_px
	label.modulate = tint
	label.outline_size = 5
	label.shaded = false
	return label

const Machines = preload("res://models/machines.gd")
static var models := {}

func model(root: Node3D, id: String, pos := Vector3.ZERO) -> MeshInstance3D:
	if not models.has(id):
		var builder: Variant = preload("res://models/quarry.gd").new() if id=="quarry" else Machines.new()
		match id:
			"quarry": builder.landscape()
			"workshop": builder.workshop()
			"dash": builder.dash()
			"cog": builder.cog()
			"kit0","kit1","kit2","kit3": builder.supply(int(id.right(1)))
			"rover": builder.rover()
			"crawler","drone": builder.robot(id=="crawler")
			_: builder.module(int(id))
		models[id] = builder.bake()
	var node := MeshInstance3D.new()
	node.mesh = models[id]
	surface(node,Color.WHITE,"painted_mesh")
	root.add_child(node)
	node.position = pos
	return node

func module(parent: Node, pos: Vector3, part: int, ghost := false) -> Node3D:
	var node := model(parent,str(part),pos)
	if ghost:
		var preview := StandardMaterial3D.new()
		preview.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		preview.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		preview.albedo_color = Color(1,.8,.39,.25)
		node.material_override = preview
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func chassis(root: Node3D) -> void:
	model(root,"rover")
	sign3(root,Vector3(0,.72,1.87),"ЗН • 07",WHITE,.0021)

func garage(root: Node3D) -> void:
	model(root,"workshop")
	var floor_body := solid(root,Vector3(0,-.2,0),Vector3(18,.4,18),STEEL)
	surface(floor_body.get_child(0),Color("958775"),"concrete")
	scenery(root)
	box(root,Vector3(0,-.14,-28),Vector3(50,.25,39),Color("a67c56"))
	var key := OmniLight3D.new()
	root.add_child(key)
	key.position = Vector3(-1,4,3)
	key.omni_range = 11
	key.light_color = Color("ffdeb5")
	key.light_energy = 1.65
	key.shadow_enabled = true
	var rim := OmniLight3D.new()
	root.add_child(rim)
	rim.position = Vector3(3,3,-4)
	rim.light_color = Color("ffebbd")
	rim.light_energy = 1.65
	rim.omni_range = 10
	box(root,Vector3(0,6,0),Vector3(18,.3,18),INK)
	solid(root,Vector3(0,3,9),Vector3(18,6,.5),INK)
	for s in [-1,1]:
		solid(root,Vector3(9*s,3,0),Vector3(.5,6,18),STEEL)
		solid(root,Vector3(6*s,3,-9),Vector3(6,6,.5),INK)
		box(root,Vector3(3*s,2.5,-8.7),Vector3(.38,5,.55),GOLD)
		box(root,Vector3(2.78*s,2.5,-8.6),Vector3(.08,5,.55),MINT)
		box(root,Vector3(2*s,.01,-2),Vector3(.09,.02,13),GOLD)
		for z in range(-8,9,4):
			box(root,Vector3(8.5*s,3,z),Vector3(.5,6,.65),INK)
			box(root,Vector3(4*s,5.7,z),Vector3(8,.4,.6),STEEL)
			box(root,Vector3(4*s,5.48,z),Vector3(5,.08,.28),MINT)
			box(root,Vector3(5*s,.015,z),Vector3(7,.02,.035),INK)
		for z in range(-7,-2):
			box(root,Vector3(.38*s,.025,z),Vector3(.9,.03,.17),WHITE).rotation.y = -s*.49
	for s in [-1,1]:
		for i in 12:
			box(root,Vector3(2.28*s,.023,-1+i*.5),Vector3(.39,.025,.18),GOLD).rotation.y = s*.5
		for i in 3:
			box(root,Vector3(6*s,1+i*.44,-8.66),Vector3(5,.16,.12),STEEL)
	box(root,Vector3(0,5,-8.8),Vector3(6,2,.55),INK)
	sign3(root,Vector3(0,4.7,-8.4),"↑   ВЫЕЗД   /   07",MINT,.009)
	solid(root,Vector3(-4.4,.51,0),Vector3(1.4,1.02,6),INK)
	solid(root,Vector3(-5.1,1.65,0),Vector3(.18,3.3,6),STEEL)
	sign3(root,Vector3(-4.80,2.85,0),"ОСНАСТКА",WHITE,.006).rotation.y = PI/2
	solid(root,Vector3(4.5,.9,1),Vector3(1.35,1.8,1.3),GOLD)
	box(root,Vector3(4.5,1.42,1),Vector3(1.45,.94,1.45),INK)
	sign3(root,Vector3(4.5,1.5,1.74),"Z   /   07",MINT,.0036)
	sign3(root,Vector3(3.75,1.5,1),"КРЕДИТЫ\n[ E ]",MINT,.0036).rotation.y = -PI/2

var needles: Array[Node3D] = []

func cockpit(camera: Camera3D) -> void:
	var dash := model(camera,"dash")
	dash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dash.material_override = mat
	needles.clear()
	for i in 3:
		var pivot := group(camera,Vector3((i-1)*.178,-.374 if i!=1 else -.356,-.572))
		var length := .074 if i==1 else .05
		var hand := box(pivot,Vector3(0,length*.5,0),Vector3(.005,length,.003),RED)
		var enamel := StandardMaterial3D.new()
		enamel.albedo_color = Color("e3461e")
		enamel.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hand.material_override = enamel
		needles.append(pivot)
	sign3(camera,Vector3(0,-.394,-.568),"КМ / Ч",WHITE,.0002)
	sign3(camera,Vector3(-.178,-.4,-.568),"КОРПУС",WHITE,.00016)
	sign3(camera,Vector3(.178,-.4,-.568),"ОПЫТ",WHITE,.00016)
	gauges(0,1,0)

func gauges(speed: float,hull: float,xp: float) -> void:
	needles[0].rotation.z = 2.2-hull*4.4
	needles[1].rotation.z = 2.2-absf(speed)*.19
	needles[2].rotation.z = 2.2-xp*4.4

static var grit: ImageTexture

func scenery(root: Node3D) -> void:
	model(root,"quarry")

func surface(node: MeshInstance3D,paint: Color,kind: String) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://surface.gdshader")
	mat.set_shader_parameter("grit",grit)
	mat.set_shader_parameter("paint",paint)
	mat.set_shader_parameter(kind,true)
	node.material_override = mat

func sky(env: Environment) -> void:
	if not grit:
		var noise := FastNoiseLite.new()
		noise.frequency = .028
		noise.fractal_octaves = 5
		var img := noise.get_seamless_image(512,512)
		img.generate_mipmaps()
		grit = ImageTexture.create_from_image(img)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://sky.gdshader")
	mat.set_shader_parameter("weather",grit)
	env.sky = Sky.new()
	env.sky.sky_material = mat
	env.background_mode = Environment.BG_SKY
	env.fog_enabled = true
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_density = .0038
	env.fog_light_color = Color("d0ab90")
	env.fog_sky_affect = .08

func arena(root: Node3D) -> void:
	var ground := solid(root,Vector3(0,-.2,0),Vector3(100,.4,100),STEEL)
	surface(ground.get_child(0),Color("a67c56"),"yard")
	scenery(root)
	for j in 4:
		var wall := StaticBody3D.new()
		root.add_child(wall)
		wall.rotation.y = j*PI/2
		collider(wall,Vector3(91,2.6,1)).position = Vector3(0,1.3,-45)
		box(wall,Vector3(0,1.42,-44.3),Vector3(7,1.92,.1),INK)
		sign3(wall,Vector3(0,1.45,-44.2),"СЕКТОР   0%d"%(j+1),WHITE,.015)

func robot(root: Node3D, heavy: bool) -> void:
	model(root,"crawler" if heavy else "drone")
