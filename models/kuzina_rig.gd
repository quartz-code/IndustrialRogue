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
	pilot.position = Vector3(0,1.3,3.54)
	pilot.scale = Vector3.ONE*.86
	pilot.build(art)
	_cockpit(art)
	for i in 3:
		var mount := Vector3(0,.8,-5.24) if i==0 else Vector3(SIDES[i-1]*3.42,3.19,-4.94)
		var base := _part(self,art,preload("res://assets/models/kv_zm223.res") if i==0 else
			preload("res://assets/models/kv_rm127.res"),mount)
		base.scale = Vector3.ONE*(1.15 if i==0 else 1.64)
		guns.append(base)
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
		var halo := TorusMesh.new()
		halo.inner_radius = 4.96
		halo.outer_radius = 5.2
		halo.rings = 56
		halo.ring_segments = 5
		var wake := art.mesh(hub,Vector3.ZERO,halo,Color("ffb64f60"))
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake.scale.y = .32
		wakes.append(wake)
		for j in 4:
			blades.append(_part(hub,art,preload("res://assets/models/kv_rotor.res"),Vector3.UP*(j-1.5)*.165))
	var cradle := art.box(self,Vector3(0,.64,-4.75),Vector3(2.4,.33,2.52),Art.INK)
	cradle.name = "Cradle"
	art.box(cradle,Vector3(0,-.54,.87),Vector3(1.7,1.05,.68),Art.STEEL)
	winch = art.group(self,Vector3(0,.69,-1.7))
	art.box(winch,Vector3.ZERO,Vector3(2.,.73,1.4),Art.INK)
	for j in 10:
		var coil := art.drum(winch,Vector3((j-4.5)*.16,-.15,-.43),.36,.134,Art.STEEL)
		coil.rotation.z = PI*.5
	_target(winch,Vector3(2.3,1.24,2.))
	for s: float in SIDES:
		var rack := _part(self,art,preload("res://assets/models/kv_rack.res"),Vector3(s*3.36,1.84,-5.))
		_target(rack,Vector3(1.86,1.16,2.))
	for s: float in SIDES:
		var arm := Builder.new()
		arm.plate(Vector3.ZERO,Vector3(.66,.65,1.),ORANGE,.08)
		arm.plate(Vector3(0,.36,0),Vector3(.38,.16,.82),Art.INK,.05)
		arm.rod(Vector3(0,-.52,-.45),Vector3(0,-.52,.47),.13,Art.STEEL)
		arm.rod(Vector3(0,-.52,.02),Vector3(0,-.52,.45),.18,Art.INK)
		var link := _part(self,art,arm.bake(),Vector3.ZERO)
		_target(link,Vector3(1.,1.24,1.))
	pose(0.,0.,1,0.,0.,0.,0.,0.)

func _cockpit(art: Art) -> void:
	var bubble := art.mesh(self,Vector3(0,5.25,-1.54),SphereMesh.new(),Color.WHITE)
	bubble.scale = Vector3(4.44,4.92,5.34)
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glass := ShaderMaterial.new()
	glass.shader = Shader.new()
	glass.shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled;
void fragment() {
	float edge = pow(1.0-clamp(dot(NORMAL,VIEW),0.0,1.0),2.6);
	float glint = smoothstep(0.962,0.999,dot(NORMAL,normalize(vec3(-0.45,0.66,0.6))));
	ALBEDO = mix(vec3(0.41,0.62,0.74),vec3(1.),glint);
	ALPHA = 0.045 + 0.58*edge + 0.36*glint;
}"""
	bubble.material_override = glass
	for s: float in SIDES:
		var lever := art.drum(self,Vector3(s*.82,4.29,-3.22),.104,.61,Art.INK)
		lever.rotation.x = .33
		art.box(self,Vector3(s*1.89,2.94,-5.226),Vector3(.89,.15,.08),Art.MINT).rotation.z = s*.24
		var text := Label3D.new()
		add_child(text)
		text.text = "02"
		text.font_size = 58
		text.pixel_size = .008
		text.position = Vector3(s*4.39,3.71,-1.7)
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
	else: winch.hide()

func muzzle(i: int, side := 1.) -> Vector3:
	return barrels[i].to_global(Vector3(side*.35,0,-2.24) if i==0 else Vector3(0,0,-1.126))

func aim(dt: float, point: Vector3) -> void:
	for i in 3:
		var dir := (to_local(point)-guns[i].position).normalized()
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
	guns[0].position.y = .8-1.1*retract
	$Cradle.position.y = guns[0].position.y-.16
	winch.position.y = .69-1.14*retract
	spin += distance/1.49
	var rate := 1.45 if alive(Part.ARM_L) and alive(Part.ARM_R) else .62
	spread = move_toward(spread,deploy,dt*rate)
	rpm = move_toward(rpm,(.32 if diving else 1.) if spread>.91 and deploy>.9 else 0.,dt*1.85)
	for i in 2:
		var s: float = SIDES[i]
		for k in 3:
			var wheel := wheels[i*3+k]
			wheel.rotation = Vector3(-spin*s,PI if i==0 else 0.,0.)
			wheel.position.x = s*(3.39-1.76*retract)
			wheel.position.y = 1.49+.87*retract
		var start := Vector3(s*3.42,4.45,.31)
		var end := Vector3(s*(4.59+4.18*spread),4.52+1.62*spread,-.93+.97*spread)
		var link := hardpoints[Part.ARM_L+i]
		link.transform = Transform3D(Basis.looking_at(end-start).scaled_local(Vector3(1,1,end.distance_to(start))),(start+end)*.5)
		rotors[i].position = end
		rotors[i].rotation.z = tilt
		var open := smoothstep(.42,.98,spread)
		wakes[i].visible = alive(Part.PORT+i) and rpm>.8 and open>.98
		if alive(Part.PORT+i):
			blade_angles[i] += s*dt*rpm*24.
		spinners[i].rotation.y = wrapf(blade_angles[i],-PI,PI)*open
		for j in 4:
			blades[i*4+j].rotation.y = lerpf((j-1.5)*.095,(j-1.5)*PI*.5,open)
