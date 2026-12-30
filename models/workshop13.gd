extends Node3D
const Rig = preload("res://models/kuzma.gd")
const Plant = preload("res://director/foundry.gd")
const Builder = preload("res://models/mesh_builder.gd")
const Art = preload("res://art.gd")
const Bot = preload("res://models/bots.gd")
const INK := Color("172337")
const TRUSS := Color("38516c")
const STEEL := Color("61809a")
const WHITE := Color("cbfaff")
const EXIT := Color("fd324d")
var floor_mat := ShaderMaterial.new()
var panels: Array[MeshInstance3D] = []
var prints := PackedVector4Array()
var night := 0.
var beacons: MeshInstance3D
var signs: Array[Label3D] = []
var strobe := OmniLight3D.new()

func build(art: Art) -> void:
	var floor_body := art.solid(self,Vector3.DOWN*.5,Vector3(90,1,118),INK)
	floor_body.collision_layer = 4
	floor_body.collision_mask = 0
	prints.resize(8)
	floor_mat.shader = preload("res://assets/shaders/workshop13.gdshader")
	floor_body.get_child(0).material_override = floor_mat
	var walls := StaticBody3D.new()
	add_child(walls)
	var steel := Builder.new()
	var bright := Builder.new()
	var red := Builder.new()
	for side: float in [-1.,1.]:
		art.collider(walls,Vector3(1,8,114)).position = Vector3(38.5*side,4,0)
		art.collider(walls,Vector3(78,8,1)).position = Vector3(0,4,54.5*side)
		steel.plate(Vector3(0,12,56.*side),Vector3(86,28,1.),TRUSS)
		steel.plate(Vector3(42.*side,12,0),Vector3(1.,28,114),INK)
		steel.plate(Vector3(0,6,55.*side),Vector3(18,12,1),INK)
		for j in 17:
			steel.plate(Vector3(0,.35+j*.665,54.46*side),Vector3(17,.61,.12),TRUSS if j%3 else STEEL)
		for s: float in [-1.,1.]:
			steel.plate(Vector3(s*9.5,6,54.4*side),Vector3(1.4,12,2),INK)
			red.plate(Vector3(s*9.5,6,53.35*side),Vector3(.16,10.,.15),EXIT)
			for j in 5:
				steel.plate(Vector3(s*(12+j*6),12,55.*side),Vector3(1.,24,2.),INK)
				for k in 3:
					bright.plate(Vector3(s*(15+j*6),16+k*1.8,54.28*side),Vector3(5.,1.36,.1),WHITE)
			for x: float in [12.4,17.4]:
				steel.plate(Vector3(s*x,Rig.DECK+.38,side*27),Vector3(1.,.79,54),STEEL)
				steel.plate(Vector3(s*x,Rig.DECK+.47,side*27),Vector3(1.57,.14,54),INK)
		var number := art.sign3(self,Vector3(0,14.4,54.*side),"Ц Е Х    /    1 3",WHITE,.082)
		signs.append(number)
		if side>0: number.rotation.y = PI
		steel.plate(Vector3(38.8*side,8,0),Vector3(6.,.81,111.),TRUSS)
		for j in 3: steel.plate(Vector3(35.9*side,8.7+j*.51,0),Vector3(.12,.12,111),STEEL)
		for j in 37: steel.plate(Vector3(35.9*side,9.,j*3-54),Vector3(.12,1.87,.14),STEEL)
		for j in 10:
			var z := j*12.-54.
			steel.plate(Vector3(39.6*side,12,z),Vector3(2.6,25,1.85),TRUSS,.28)
			steel.plate(Vector3(38.4*side,2.,z),Vector3(2.,4.,3.),STEEL,.34)
			steel.rod(Vector3(40*side,10,z),Vector3(27*side,22,z),.71,STEEL,6)
			steel.plate(Vector3(0,21.+side,z),Vector3(82,.42,.67),TRUSS)
			red.plate(Vector3(37.32*side,4.35,z),Vector3(.43,.36,1.6),EXIT)
			if j==9: continue
			for i in 4:
				steel.plate(Vector3(40*side,3.8,z+2+i*2.35),Vector3(2.5,7.6,1.91),TRUSS)
				steel.plate(Vector3(38.65*side,3.8,z+2+i*2.35),Vector3(.36,6.6,1.3),INK)
			steel.rod(Vector3(side*39,20,z),Vector3(side*39,10,z+12),.36,STEEL,6)
			steel.rod(Vector3(side*39,10,z),Vector3(side*39,20,z+12),.36,STEEL,6)
			# Park the hoists beside the kiln mouths.
			var hook_z := z+4.
			var kiln: float = Plant.LANES[0 if side>0. else 1]
			if absf(hook_z-Plant.LANES[0])<6.: hook_z = Plant.LANES[0]+9.
			if absf(hook_z-kiln)<7.: hook_z = kiln+9.*signf(hook_z-kiln)
			steel.plate(Vector3(24*side,19,hook_z),Vector3(4.,1.4,2.),TRUSS,.32)
			var hook := Vector3(24*side,12.+j%3,hook_z)
			steel.rod(hook,hook+Vector3.UP*7.,.12,INK)
			steel.plate(hook,Vector3(1.7,1.3,1.),STEEL,.26)
			for t: float in [-1.,1.]:
				var elbow := hook+Vector3(1.51*t,-1.2,0)
				steel.rod(hook,elbow,.38,INK,7)
				steel.rod(elbow,hook+Vector3(.58*t,-2.61,0),.43,TRUSS,7,.065)
			for k in 6:
				steel.rod(Vector3(6*k*side,20,z),Vector3((6*k+3)*side,22,z),.18,STEEL,5)
				steel.rod(Vector3((6*k+3)*side,22,z),Vector3((6*k+6)*side,20,z),.18,STEEL,5)
			var bars := Builder.new()
			bars.plate(Vector3(18*side,19.41,z+6),Vector3(1.3,.14,8.),WHITE)
			bars.plate(Vector3(38.62*side,6.5,z+6),Vector3(.15,.43,8.7),WHITE)
			panels.append(Rig.part(self,bars.bake(),"Lighting"))
	steel.plate(Vector3(0,25,0),Vector3(86,.65,114),INK)
	var frame := Rig.part(self,steel.bake(),"Factory")
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panels.append(Rig.part(self,bright.bake(),"Skylights"))
	beacons = Rig.part(self,red.bake(),"Beacons")
	add_child(strobe)
	strobe.light_color = Color("ff3455")
	strobe.omni_range = 19.
	strobe.light_energy = 0.

func lighting(env: Environment, sun: DirectionalLight3D, value: float, rig: Rig) -> void:
	floor_mat.set_shader_parameter("spider",rig.global_position)
	for i in 8:
		var at := rig.to_global(rig.feet[i])
		var height := 1.-smoothstep(.01,1.97,at.y)
		prints[i] = Vector4(at.x,at.z,height,1. if rig.gait.sliding and i%4 in [1,2] else 0.)
	floor_mat.set_shader_parameter("prints",prints)
	rig.steel.set_shader_parameter("detail",Art.Rendering.level)
	if night==value and panels[0].material_override!=null: return
	night = value
	rig.steel.set_shader_parameter("night",night)
	floor_mat.set_shader_parameter("night",night)
	var outage := smoothstep(.7,1.,night)
	sun.light_energy = lerpf(1.25,.49,night)*(1.-.989*outage)
	sun.light_color = Color("e1f4ff").lerp(Color("8badff"),night)
	env.ambient_light_color = Color("bfdcff").lerp(Color("7ba8e9"),night)
	env.ambient_light_energy = lerpf(.88,.39,night)*(1.-.975*outage)
	env.fog_enabled = true
	env.fog_light_color = Color("577d98").lerp(Color("02050b"),night)
	beacons.material_override = Bot._glow(Color("310616") if outage>.5 else EXIT)
	for signboard in signs:
		signboard.modulate = WHITE.lerp(Color("030711"),outage)
	env.fog_density = .0046
	for i in panels.size():
		var lamp := panels[i]
		var dark := night>(i%9+.5)/9.
		lamp.material_override = Bot._glow(Color("030611") if dark else WHITE)
