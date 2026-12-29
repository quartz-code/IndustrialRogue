extends Node3D
## The prototype GLBs face -Z. Keep their original pivots, with +Z forward
## in combat space. Aim and tracking beams use the same local muzzle points.
const Art = preload("res://art.gd")
const CARRIER := preload("res://models/burmalda/carrier.glb")
const REGENT := preload("res://models/burmalda/regent.glb")
const TIP := Vector3(0,.628,-1.589)
var chassis := CARRIER.instantiate() as Node3D
var throne := REGENT.instantiate() as Node3D
var guns: Array[Node3D] = []
var sockets: Array[Vector3] = []
var cores: Array[MeshInstance3D] = []
var mask: Node3D
var kick := Vector2.ZERO
var lean := Vector2.ZERO
var spring := Vector2.ZERO
var last_speed := 0.

func suspension(dt: float, speed: float, turn: float) -> void:
	# Transfer load on acceleration, stopping and countersteering.
	spring.x -= clampf(speed-last_speed,-40.,40.)*.054
	last_speed = speed
	var target := Vector2(0.,clampf(-turn*speed*.006,-.14,.14))
	spring += (target-lean)*dt*154.
	spring *= exp(-dt*8.6)
	lean = (lean+spring*dt).clampf(-.16,.16)

func discharge(i: int) -> void:
	kick[i] = 1.
	spring += Vector2(-.87,1.03 if i==0 else -1.03)

func build(art: Art) -> void:
	add_child(chassis)
	add_child(throne)
	chassis.rotation.y = PI
	throne.rotation.y = PI
	throne.position = Vector3(0,1.935,-.38)
	mask = throne.get_node("Mask")
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("fff3ac")
	for label: String in ["EmitterL","EmitterR"]:
		var gun := chassis.get_node("Carrier/"+label) as Node3D
		guns.append(gun)
		sockets.append(gun.position)
		var core := art.drum(gun,TIP,.25,.04,Art.WHITE)
		core.rotation.x = PI/2.
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		core.material_override = glow
		core.add_to_group(&"transient")
		core.hide()
		cores.append(core)

func pivot(i: int) -> Vector3:
	return chassis.transform*sockets[i]

func line(i: int) -> Vector3:
	return -(chassis.basis*guns[i].basis.z).normalized()

func muzzle(i: int) -> Vector3:
	return chassis.transform*(guns[i].transform*TIP)

func focus(distance: float) -> void:
	for i in guns.size():
		var p := pivot(i)
		guns[i].rotation.y = clampf(atan2(-p.x,distance-p.z),-.35,.35)

func pose(dt: float, clock: float, charge: float, recoil: float, plough: float, rage: bool) -> void:
	kick *= exp(-dt*10.)
	throne.rotation.z = lean.y
	mask.rotation.z = -.48*lean.y
	mask.rotation.y = .22*sin(clock*1.7)*(1.-charge)*(1.-plough)
	mask.rotation.x = -.13*charge+.18*recoil+.04*sin(clock*3.)-.47*lean.x
	throne.position.y = 1.935 + .022*sin(clock*4.)-.1*plough-.64*absf(lean.x)
	throne.rotation.x = lerpf(throne.rotation.x,.065*plough-.075*recoil+lean.x,1.-exp(-dt*20.))
	for i in guns.size():
		var gun := guns[i]
		var impulse := maxf(recoil,kick[i])
		gun.position = sockets[i]+gun.basis.z*.41*impulse
		cores[i].visible = charge>0. or impulse>.01
		cores[i].scale = Vector3.ONE*(.15+.94*charge+1.6*impulse)
		cores[i].material_override.albedo_color = Color("ff9258") if rage else Color("fff3ac")
