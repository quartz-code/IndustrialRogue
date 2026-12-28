extends Node3D
## Overhead induction press. Its lock is a fixed world point, never a homing hit.
const Art = preload("res://art.gd")
const Steel = preload("res://models/yard_plant.gd")
const ANCHOR := 4.
const DWELL := 2.45
const WARNING := 1.8
const RADIUS := 6.5
const DAMAGE := 46
const LIFT := .9
const HEIGHT := 34.
signal locked(point: Vector3)
signal dropped(point: Vector3)
var anchor := Vector3.INF
var elapsed := 0.
var remaining := 0.
var recovery := 0.
var bridge := Node3D.new()
var trolley := Node3D.new()
var hammer: MeshInstance3D
var piston: MeshInstance3D
var ring: MeshInstance3D
var beacon: MeshInstance3D

func _steel(parent: Node3D, steel: Steel, art: Art) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	parent.add_child(mesh)
	mesh.mesh = steel.bake()
	art.surface(mesh,Color.WHITE,"workshop")
	return mesh

func build(art: Art) -> void:
	add_child(bridge)
	bridge.add_child(trolley)
	var rails := Steel.new()
	var frame := Steel.new()
	for side: float in [-1.,1.]:
		var x := 62.*side
		rails.girder(Vector3(x,HEIGHT-2.,-63),Vector3(x,HEIGHT-2.,63),2.,24)
		for z in [-60,-17,17,60]:
			rails.plate(Vector3(x,HEIGHT*.5-1,z),Vector3(1.34,HEIGHT-2.,1.34),Steel.BEAM)
			rails.plate(Vector3(x,HEIGHT-3,z),Vector3(2.,2.,3.),Steel.GOLD)
		frame.girder(Vector3(-62,HEIGHT,2.4*side),Vector3(62,HEIGHT,2.4*side),2.7,30)
		frame.plate(Vector3(0,HEIGHT,2.4*side),Vector3(125,.42,.55),Steel.BEAM)
	_steel(self,rails,art)
	_steel(bridge,frame,art)
	var winch := Steel.new()
	winch.plate(Vector3(0,HEIGHT,0),Vector3(8,3,7),Steel.GOLD,.53)
	winch.rod(Vector3.UP*(HEIGHT-4),Vector3.UP*HEIGHT,1.9,Steel.BLACK,12)
	_steel(trolley,winch,art)
	var plate := Steel.new()
	plate.rod(Vector3.ZERO,Vector3.UP*1.35,3.8,Steel.BLACK,16)
	plate.rod(Vector3.UP*.43,Vector3.UP*1.12,3.91,Steel.GOLD,16)
	plate.rod(Vector3.UP*1.35,Vector3.UP*2.7,3.2,Steel.BEAM,12,1.62)
	for i in 16:
		var angle := TAU*i/16.
		var pos := Vector3.BACK.rotated(Vector3.UP,angle)*3.83
		plate.plate(pos+Vector3.UP*.74,Vector3(.61,.71,.22),Steel.BLACK,.04,Vector3(0,angle,.4))
	hammer = _steel(trolley,plate,art)
	piston = art.drum(trolley,Vector3.ZERO,1.13,1.,Steel.SILVER)
	beacon = art.drum(hammer,Vector3.DOWN*.06,3.48,.23,Color.WHITE)
	beacon.material_override = preload("res://models/bots.gd")._glow(Color("ff3659"))
	ring = art.drum(self,Vector3.ZERO,RADIUS,.04,Color.WHITE)
	(ring.mesh as CylinderMesh).radial_segments = 56
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/shaders/director_danger.gdshader")
	material.set_shader_parameter("jump",true)
	material.set_shader_parameter("dash",true)
	material.set_shader_parameter("extent",RADIUS)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.hide()
	_pose(0.)

func _pose(load: float) -> void:
	# Leave the cockpit and external camera clear even on a direct hit.
	hammer.position.y = lerpf(HEIGHT-7.,5.8,load)
	piston.scale.y = HEIGHT-2.-hammer.position.y
	piston.position.y = hammer.position.y + piston.scale.y*.5
	beacon.visible = remaining>0. or recovery>.43

func advance(dt: float, point: Vector3, can_lock: bool) -> bool:
	if dt<=0.: return false
	var car := Vector3(point.x,0,point.z)
	if recovery>0.:
		recovery = maxf(0.,recovery-dt)
		_pose(smoothstep(0.,LIFT,recovery))
		return false
	if remaining>0.:
		remaining = maxf(0.,remaining-dt)
		var charge := 1.-remaining/WARNING
		ring.material_override.set_shader_parameter("charge",charge)
		_pose(.25*charge+.75*smoothstep(.78,1.,charge))
		if remaining>0.: return false
		var hit := car.distance_to(anchor)<=RADIUS
		recovery = LIFT
		ring.hide()
		dropped.emit(anchor)
		anchor = Vector3.INF
		return hit
	bridge.position.z = move_toward(bridge.position.z,car.z,dt*34.)
	trolley.position.x = move_toward(trolley.position.x,car.x,dt*34.)
	if not can_lock or anchor.distance_to(car)>ANCHOR:
		elapsed = 0.
		anchor = car
	if not can_lock: return false
	elapsed += dt
	if elapsed>=DWELL and absf(bridge.position.z-car.z)<.01 and absf(trolley.position.x-car.x)<.01:
		elapsed = 0.
		remaining = WARNING
		anchor = car
		ring.position = car+Vector3.UP*.21
		ring.material_override.set_shader_parameter("charge",0.)
		ring.show()
		_pose(0.)
		locked.emit(anchor)
	return false
