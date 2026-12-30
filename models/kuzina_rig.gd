extends Node3D
## KV-02. Local -Z forward. All moving hit targets use these same transforms.
const Art = preload("res://art.gd")
const Builder = preload("res://models/mesh_builder.gd")
const Bot = preload("res://models/bots.gd")
const ORANGE := Color("ff811c")
const SIDES := [-1.,1.]
enum Part { TWIN, LEFT, RIGHT, PORT, STARBOARD, WINCH, ROCKET_L, ROCKET_R, ARM_L, ARM_R }
const LABELS := ["ЗМ-223","РМ-127 Л","РМ-127 П","Левый двигатель","Правый двигатель",
	"Лебёдка","Левая кассета","Правая кассета","Гидравлика Л","Гидравлика П"]
const DURABILITY := [152,80,80,112,112,60,56,56,64,64]
var pilot := preload("res://models/kuzina_pilot.gd").new()
var hull: MeshInstance3D
var rotors: Array[Node3D] = []
var spinners: Array[Node3D] = []
var blades: Array[Node3D] = []
var wheels: Array[MeshInstance3D] = []
var guns: Array[MeshInstance3D] = []
var barrels: Array[MeshInstance3D] = []
var hardpoints: Array[Node3D] = []
var boxes: Array[AABB] = []
var integrity: Array[int] = []
var strokes: Array[float] = [0.,0.,0.]
var wakes: Array[MeshInstance3D] = []
var spin := 0.
var rpm := 0.
var spread := 0.
var blade_angles: Array[float] = [0.,0.]
var extensions: Array[MeshInstance3D] = []
var joints: Array[MeshInstance3D] = []
var skirts: Array[MeshInstance3D] = []
var winch: Node3D

func _part(parent: Node3D, art: Art, mesh: ArrayMesh, p: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.position = p
	part.mesh = mesh
	art.surface(part,Color.WHITE,"crawler")
	return part

func _target(node: Node3D, size: Vector3, offset := Vector3.ZERO) -> void:
	hardpoints.append(node)
	boxes.append(AABB(offset-size*.5,size))
	integrity.append(DURABILITY[integrity.size()])

func build(art: Art) -> void:
	hull = _part(self,art,preload("res://assets/models/kv_platform.res"),Vector3.ZERO)
	add_child(pilot)
	pilot.position = Vector3(0,2.23,1.28)
	pilot.scale = Vector3.ONE*.565
	pilot.build(art)
	_cockpit(art)
	for i in 3:
		var mount := Vector3(0,.87,-5.32) if i==0 else Vector3(SIDES[i-1]*3.39,3.17,-5.04)
		var base := _part(self,art,preload("res://assets/models/kv_zm223.res") if i==0 else
			preload("res://assets/models/kv_rm127.res"),mount)
		base.scale = Vector3.ONE*(1.055 if i==0 else 1.58)
		guns.append(base)
		# A rotating armoured mantlet surrounds the borrowed gun's traverse ring.
		var mantlet := Builder.new()
		var width := .694 if i==0 else .354
		var h := .601 if i==0 else .286
		for side: float in SIDES:
			var p := Vector3(side*width,h,-.14)
			mantlet.plate(p,Vector3(width*.48,h*1.72,width*1.57),Art.INK,width*.14)
			mantlet.plate(p+Vector3.FORWARD*(width*.81),Vector3(width*.27,h*.68,.066),ORANGE,width*.034)
		_part(base,art,mantlet.bake(),Vector3.ZERO)
		var axis := Vector3.UP*(.77 if i==0 else .576)
		barrels.append(_part(base,art,preload("res://assets/models/kv_zm223_barrel.res") if i==0 else
			preload("res://assets/models/kv_rm127_barrel.res"),axis))
		_target(base,Vector3(1.82,1.49,1.69) if i==0 else Vector3(1.,.84,.96),axis*.84)
	for s: float in SIDES:
		for z: float in [-3.22,0.,3.22]:
			var wheel := _part(self,art,preload("res://assets/models/kv_wheel.res"),Vector3(s*3.39,1.49,z))
			wheels.append(wheel)
		var rotor := _part(self,art,preload("res://assets/models/kv_hub.res"),Vector3.ZERO)
		rotors.append(rotor)
		_target(rotor,Vector3(2.26,2.4,2.26))
		var hub := art.group(rotor,Vector3.UP*1.22)
		spinners.append(hub)
		var disc := PlaneMesh.new()
		disc.size = Vector2(11.12,11.12)
		var wake := art.mesh(hub,Vector3.ZERO,disc,Color.WHITE)
		var wash := ShaderMaterial.new()
		wash.shader = preload("res://assets/shaders/kv_blades.gdshader")
		wash.set_shader_parameter("direction",s)
		wake.material_override = wash
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wakes.append(wake)
		for j in 4:
			blades.append(_part(hub,art,preload("res://assets/models/kv_rotor.res"),Vector3.ZERO))
	# Both rails reach the keel at full extension. The plate follows the turret.
	var rail := Builder.new()
	rail.plate(Vector3(0,.61,.89),Vector3(1.97,1.52,1.11),Art.INK,.21)
	rail.plate(Vector3(0,.58,.49),Vector3(1.69,1.37,.68),Color("393f48"),.145)
	rail.plate(Vector3.ZERO,Vector3(2.07,.3,2.62),Art.INK,.09)
	for s: float in SIDES:
		rail.plate(Vector3(s*.82,.51,.91),Vector3(.32,1.19,.57),Art.STEEL,.06)
		rail.plate(Vector3(s*.85,.03,-1.31),Vector3(.24,.09,.08),ORANGE,.02)
		rail.plate(Vector3(1.031*s,.52,.62),Vector3(.37,1.18,1.92),Color("353944"),.126)
		art.box(self,Vector3(.86*s,1.36,-4.32),Vector3(.52,1.51,.85),Art.INK)
	# The sponson closes over each bank of retracted tyres.
	for s: float in SIDES:
		var skirt := Builder.new()
		for z: float in [-3.22,0.,3.22]:
			skirt.plate(Vector3(0,-.52,z),Vector3(1.674,1.66,3.151),Art.INK,.236)
			skirt.plate(Vector3(.787*s,-.446,z),Vector3(.223,.96,2.789),Color("424956"),.103)
			skirt.plate(Vector3(.913*s,-.54,z),Vector3(.053,.43,2.24),Color("161c25"),.022)
			skirt.plate(Vector3(.958*s,-.54,z),Vector3(.075,.176,1.78),ORANGE,.025)
			skirt.plate(Vector3(0,-1.35,z),Vector3(.917,.12,1.75),Color("50535a"),.067)
		skirts.append(_part(self,art,skirt.bake(),Vector3(s*3.35,3.23,0)))
	var cradle := _part(self,art,rail.bake(),Vector3(0,.72,-5.19))
	cradle.name = "Cradle"
	winch = art.group(self,Vector3(0,.69,-1.7))
	art.box(winch,Vector3.ZERO,Vector3(2.,.73,1.4),Art.INK)
	for j in 10:
		var coil := art.drum(winch,Vector3((j-4.5)*.16,-.15,-.43),.36,.134,Art.STEEL)
		coil.rotation.z = PI*.5
	_target(winch,Vector3(2.3,1.24,2.))
	for s: float in SIDES:
		art.box(self,Vector3(s*3.36,2.722,-4.927),Vector3(1.28,.21,.94),Art.INK)
		var rack := _part(self,art,preload("res://assets/models/kv_rack.res"),Vector3(s*3.36,2.142,-5.01))
		_target(rack,Vector3(1.86,1.16,2.))
	for s: float in SIDES:
		var arm := Builder.new()
		arm.plate(Vector3.ZERO,Vector3(.68,.57,1.),ORANGE,.077)
		arm.plate(Vector3(0,.29,0),Vector3(.43,.11,.95),Art.INK,.034)
		arm.rod(Vector3(0,-.39,-.5),Vector3(0,-.39,.5),.096,Art.STEEL)
		arm.rod(Vector3(0,-.39,.02),Vector3(0,-.39,.5),.143,Art.INK)
		for sign_z: float in SIDES:
			arm.plate(Vector3(0,0,.37*sign_z),Vector3(.74,.61,.082),Art.INK,.025)
		_target(_part(self,art,arm.bake(),Vector3.ZERO),Vector3(1.,1.24,1.))
		extensions.append(_part(self,art,arm.bake(),Vector3.ZERO))
		var pivot := Builder.new()
		pivot.rod(Vector3(0,0,-.48),Vector3(0,0,.48),.43,Art.INK,12)
		pivot.rod(Vector3(0,0,-.53),Vector3(0,0,.53),.334,ORANGE,12)
		pivot.rod(Vector3(0,0,-.57),Vector3(0,0,.57),.168,Art.STEEL,10)
		joints.append(_part(self,art,pivot.bake(),Vector3.ZERO))
	pose(0.,0.,1,0.,0.,0.,0.,0.)

func _cockpit(art: Art) -> void:
	var bubble := art.mesh(self,Vector3(0,3.98,-1.99),SphereMesh.new(),Color.WHITE)
	bubble.scale = Vector3(3.65,4.87,4.43)
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),1.85);
	float rim = smoothstep(.44,.55,ray.y)*(1.-smoothstep(.59,.62,ray.y));
	float glint = smoothstep(0.962,0.999,dot(NORMAL,normalize(vec3(-0.45,0.66,0.6))));
	ALBEDO = mix(vec3(.12,.21,.33),vec3(.99,.88,.72),min(1.,glint+rim*.68));
	ALPHA = 0.097 + 0.69*edge + 0.51*glint + 0.10*rim;
}"""
	bubble.material_override = glass
	for s: float in SIDES:
		var lever := art.drum(self,Vector3(s*.54,4.26,-3.31),.092,.47,Art.INK)
		lever.rotation.x = .33
		art.box(self,Vector3(.54*s,4.42,-3.33),Vector3(.44,.16,.19),Art.INK)
		var text := Label3D.new()
		add_child(text)
		text.text = "02"
		text.font_size = 58
		text.pixel_size = .0126
		text.outline_size = 3
		text.position = Vector3(s*4.334,4.301,-2.143)
		text.rotation.y = s*PI*.5
		text.modulate = Art.WHITE

func alive(index: int) -> bool:
	return integrity[index]>0

func break_part(index: int) -> void:
	if index<=Part.RIGHT or index in [Part.ROCKET_L,Part.ROCKET_R]:
		hardpoints[index].hide()
	elif index!=Part.WINCH:
		var part := hardpoints[index] as MeshInstance3D
		var burnt := StandardMaterial3D.new()
		burnt.albedo_color = Color("292328")
		part.material_override = burnt
		if index>=Part.ARM_L:
			extensions[index-Part.ARM_L].material_override = burnt
	else: winch.hide()

func muzzle(i: int, side := 1.) -> Vector3:
	return barrels[i].to_global(Vector3(side*.35,0,-2.24) if i==0 else Vector3(0,0,-1.126))

func aim(dt: float, point: Vector3) -> void:
	for i in 3:
		var dir := (to_local(point)-guns[i].position-Vector3.UP*barrels[i].position.y*guns[i].scale.y).normalized()
		guns[i].rotation.y = rotate_toward(guns[i].rotation.y,atan2(-dir.x,-dir.z),dt*4.)
		barrels[i].rotation.x = clampf(asin(dir.y),-1.47,.65)
		strokes[i] = move_toward(strokes[i],0.,dt*1.4)
		barrels[i].position.z = strokes[i]

func pose(dt: float, clock: float, stage: int, altitude: float, deploy: float,
		roll: float, distance: float, tilt: float, diving := false) -> void:
	var retract := smoothstep(.5,4.,altitude)
	position.y = altitude+absf(sin(roll))*3.39*(1.-retract)
	rotation.z = roll
	pilot.pose(clock,stage,rpm)
	guns[0].position.y = .87-.41*retract
	$Cradle.position.y = guns[0].position.y-.16
	winch.position.y = .69-1.14*retract
	spin += distance/1.49
	var rate := 1.45 if alive(Part.ARM_L) and alive(Part.ARM_R) else .62
	# Brake before stacking the blades. A spinning pack cannot move inboard.
	if deploy>=spread or rpm<=.001:
		spread = move_toward(spread,deploy,dt*rate)
	rpm = move_toward(rpm,(.32 if diving else 1.) if spread>.91 and deploy>.9 else 0.,dt*1.85)
	for i in 2:
		var s: float = SIDES[i]
		var close := smoothstep(.51,1.,retract)
		skirts[i].visible = close>.001
		skirts[i].position.y = 3.23-.63*close
		skirts[i].scale.y = maxf(.001,close)
		for k in 3:
			var wheel := wheels[i*3+k]
			wheel.rotation = Vector3(-spin*s,PI if i==0 else 0.,0.)
			wheel.position.x = s*(3.39-1.76*retract)
			wheel.position.y = 1.49+.87*retract
		var start := Vector3(s*3.64,4.86,-.06)
		var joint := Vector3(s*(4.41+1.88*spread),4.63+.59*spread,-.06)
		var end := Vector3(s*(5.17+3.6*spread),5.36+.78*spread,-.06)
		joints[i].position = joint
		_connect_arm(hardpoints[Part.ARM_L+i],start,joint)
		_connect_arm(extensions[i],joint,end)
		rotors[i].position = end
		rotors[i].rotation.z = tilt
		var open := smoothstep(.42,.98,spread)
		wakes[i].visible = alive(Part.PORT+i) and rpm>.7 and open>.98
		if alive(Part.PORT+i):
			blade_angles[i] += s*dt*rpm*16.8
		# Once stopped, park the nearest of four equivalent blade orientations.
		var park := wrapf(blade_angles[i],-PI*.25,PI*.25)
		spinners[i].rotation.y = blade_angles[i] if open==1. else park*open
		for j in 4:
			var blade := blades[i*4+j]
			blade.position.y = (j-1.5)*lerpf(.147,.01,open)
			blade.rotation.y = lerpf((j-1.5)*.043,(j-1.5)*PI*.5,open)

func _connect_arm(link: Node3D, a: Vector3, b: Vector3) -> void:
	var basis_arm := Basis.looking_at(b-a).scaled_local(Vector3(1,1,a.distance_to(b)))
	link.transform = Transform3D(basis_arm,(a+b)*.5)
