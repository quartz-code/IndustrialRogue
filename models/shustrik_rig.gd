extends Node3D
## Локальный нос −Z. Прицел, повреждения и дульные эффекты используют оси реальной модели.
const Art = preload("res://art.gd")
const Body = preload("res://models/shustrik_body.gd")
const SIDES := [-1.,1.]
enum Part { LEFT, RIGHT, BATTERY }
const LABELS := ["Левый рельсотрон","Правый рельсотрон","Накопитель"]
const DURABILITY := [220,220,56]
const SHAPES := [
	AABB(Vector3(-.68,.22,-3.18),Vector3(1.36,.41,1.05)),
	AABB(Vector3(-.87,.25,-2.13),Vector3(1.74,.79,1.06)),
	AABB(Vector3(-1.33,.29,-1.07),Vector3(2.66,1.22,2.1)),
	AABB(Vector3(-.99,.23,1.03),Vector3(1.98,1.23,1.98)),
	AABB(Vector3(-.77,1.51,-.61),Vector3(1.54,1.27,2.11))]
const DISCHARGE := """
shader_type spatial;
render_mode unshaded, shadows_disabled;
uniform float charge;
uniform float tick;
varying vec3 local;
void vertex() { local = VERTEX; }
float wave(float x) { return 4.0*abs(fract(x)-.5)-1.0; }
void fragment() {
	float t = floor(19.0*tick);
	float z = local.z;
	float y = .036*wave(2.53*z+.15*t)+.021*wave(5.41*z-.31*t)+.014*wave(13.71*z+.11*t);
	float core = 1.0-smoothstep(.011,.026+.019*charge,abs(local.y-y));
	float glow = 1.0-smoothstep(.0,.13,abs(local.y-y));
	vec3 aura = mix(vec3(.029,.36,1.),vec3(.27,.79,1.),charge);
	ALBEDO = mix(aura,vec3(.92,.99,1.),core);
	ALPHA = (.25+.73*charge)*glow+.72*core;
}
"""
var pilot := preload("res://models/shustrik_pilot.gd").new()
var hull: MeshInstance3D
var wheels: Array[Node3D] = []
var tyres: Array[MeshInstance3D] = []
var hardpoints: Array[Node3D] = []
var boxes: Array[AABB] = []
var integrity: Array[int] = []
var strokes: Array[float] = [0.,0.]
var cells: Array[MeshInstance3D] = []
var arcs: Array[ShaderMaterial] = []
var warning: MeshInstance3D

func _part(parent: Node3D, art: Art, mesh: ArrayMesh, p: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.position = p
	part.mesh = mesh
	art.surface(part,Color.WHITE,"crawler")
	return part

func _target(node: Node3D, size: Vector3) -> void:
	hardpoints.append(node)
	boxes.append(AABB(-size*.5,size))
	integrity.append(DURABILITY[integrity.size()])

func build(art: Art) -> void:
	hull = _part(self,art,Body.new().chassis(),Vector3.ZERO)
	_part(self,art,Body.new().glass(),Vector3.ZERO)
	add_child(pilot)
	pilot.scale = Vector3.ONE*.4
	pilot.position = Vector3(0,.38,2.88)
	pilot.build(art)
	warning = art.box(self,Vector3(0,1.513,-.706),Vector3(.227,.083,.176),Body.ORANGE)
	art.surface(warning,Color("ff9119"),"indicator")
	warning.hide()
	var tyre := Body.new().wheel()
	var rail := Body.new().gun()
	var spark := Shader.new()
	spark.code = DISCHARGE
	for s: float in SIDES:
		for z: float in [-2.03,2.03]:
			var knuckle := art.group(self,Vector3(1.91*s,.76,z))
			wheels.append(knuckle)
			tyres.append(_part(knuckle,art,tyre,Vector3.ZERO))
		var gun := _part(self,art,rail,Vector3(1.24*s,1.94,-.48))
		_target(gun,Vector3(.684,.64,3.598))
		var slit := art.box(gun,Vector3(0,0,-1.04),Vector3(.278,.225,1.476),Color.WHITE)
		slit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var arc := ShaderMaterial.new()
		arc.shader = spark
		slit.material_override = arc
		arcs.append(arc)
	var rear := _part(self,art,Body.new().accumulator(),Vector3(0,1.88,2.64))
	_target(rear,Vector3(2.09,.873,.848))
	var winding := Body.new().winding()
	for s: float in SIDES:
		var coil := _part(rear,art,winding,Vector3.ZERO)
		coil.rotation.y = 0. if s>0. else PI
		art.surface(coil,Color("ff992f"),"indicator")
		cells.append(coil)
	pose(0.,0.,0.,0.,false,2)

func alive(index: int) -> bool:
	return integrity[index]>0

func break_part(index: int) -> void:
	integrity[index] = 0
	hardpoints[index].hide()

func muzzle(i: int) -> Vector3:
	return hardpoints[i].to_global(Vector3(0,0,-1.802))

func pose(dt: float, clock: float, distance: float, steer: float, crab: bool,
		charge: int, primed: int = -1) -> void:
	var turn := clampf(steer,-.75,.75)
	pilot.steer = turn
	pilot.pose(clock,1,clampf(absf(distance)/maxf(dt*22.,.001),0.,1.))
	for i in wheels.size():
		var wheel := wheels[i]
		var angle := turn if crab or wheel.position.z<0. else -turn
		wheel.rotation.y = move_toward(wheel.rotation.y,angle,dt*6.8)
		tyres[i].rotate_x(-distance/.76)
	for i in 2:
		cells[i].visible = charge>i and alive(Part.BATTERY)
		strokes[i] = move_toward(strokes[i],0.,dt*1.17)
		hardpoints[i].position.z = -.48+strokes[i]
		arcs[i].set_shader_parameter("tick",clock+.54*i)
		arcs[i].set_shader_parameter("charge",1. if primed==i or primed==2 or strokes[i]>0. else .03)
