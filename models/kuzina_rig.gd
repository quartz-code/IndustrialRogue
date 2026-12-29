extends Node3D
## KV-02, negative Z forward. The battery targets and their collision volumes
## share one set of local coordinates, including when the platform settles.
const Art = preload("res://art.gd")
const Builder = preload("res://models/mesh_builder.gd")
const Bot = preload("res://models/bots.gd")
const CELLS := [Vector3(0,2.1,-3.15),Vector3(-4.65,3.8,-2.14),Vector3(4.65,3.8,-2.14)]
const CELL_SIZE := Vector3(1.95,2.48,1.12)
const HALO := Vector3(0,4.99,1.17)
const VIOLET := Color("bd93ff")
const AMBER := Color("ffae24")
var pilot := preload("res://models/kuzina_pilot.gd").new()
var hull: MeshInstance3D
var wheel: MeshInstance3D
var rotors: Array[MeshInstance3D] = []
var cells: Array[Node3D] = []
var bars: Array[MeshInstance3D] = []
var wings: Array[Node3D] = []
var lights := StandardMaterial3D.new()
var turn := 0.
var spin := 0.
var settled := 0.

func _part(parent: Node3D, art: Art, mesh: ArrayMesh, p: Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.position = p
	part.mesh = mesh
	art.surface(part,Color.WHITE,"crawler")
	return part

func build(art: Art) -> void:
	hull = _part(self,art,preload("res://assets/models/kv_platform.res"),Vector3.ZERO)
	add_child(pilot)
	pilot.position = Vector3(0,-.49,6.51)
	pilot.scale = Vector3.ONE*1.16
	pilot.build(art)
	wheel = _part(self,art,preload("res://assets/models/kv_wheel.res"),HALO)
	lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var trim := Builder.new()
	for i in 12:
		var a := TAU*i/12.
		trim.plate(Vector3(cos(a),sin(a),0)*3.42+Vector3.FORWARD*.32,
			Vector3(.85 if i%3==0 else .58,.161,.1),Color.WHITE,.03,Vector3(0,0,a))
	_part(wheel,art,trim.bake(),Vector3.ZERO).material_override = lights
	var glyph := Builder.new()
	for side: float in [-1.,1.]:
		var p := Vector3(4.65*side,2.49,0)
		rotors.append(_part(self,art,preload("res://assets/models/kv_rotor.res"),p))
		art.drum(self,p-Vector3.UP*2.03,1.14,.21,Color.WHITE).material_override = lights
		art.drum(self,p-Vector3.UP*1.34,1.76,.11,Color.WHITE).material_override = lights
		glyph.rod(Vector3(-.34,.4*side,0),Vector3(.34,.4*side,0),.064,Color.WHITE)
		glyph.rod(Vector3(-.32,.37*side,0),Vector3(.32,-.37*side,0),.064,Color.WHITE)
	_part(self,art,glyph.bake(),Vector3(0,1.43,-2.58)).material_override = lights
	_wings(art)
	for p: Vector3 in CELLS:
		var cell := art.group(self,p)
		cells.append(cell)
		art.box(cell,Vector3.ZERO,CELL_SIZE,Art.INK)
		var core := art.box(cell,Vector3.FORWARD*.06,CELL_SIZE-Vector3(.21,.56,-.1),Color.WHITE)
		core.material_override = Bot._glow(AMBER)
		for side: float in [-1.,1.]:
			art.box(cell,Vector3.UP*side*.99,Vector3(2.06,.22,1.25),Art.STEEL)
		for j in 3:
			var bar := art.box(cell,Vector3(0,(j-1)*.52,-.69),Vector3(1.26,.27,.09),Color.WHITE)
			bar.material_override = Bot._glow(Color("fffbd3"))
			bars.append(bar)
		cell.hide()
	pose(0.,0.,1,false,0.)

func battery_level(i: int, fraction: float) -> void:
	for j in 3:
		bars[3*i+j].visible = fraction>float(j)/3.

# Three folding vanes per duct. The silhouette stays different after
# resurrection even when emergency lighting and shadows are off.
func _wings(art: Art) -> void:
	for side: float in [-1.,1.]:
		var root := art.group(self,Vector3(2.62*side,2.1,1.64))
		wings.append(root)
		var blades := Builder.new()
		var edges := Builder.new()
		for i in 3:
			var rot := Vector3(0,0,-side*(.56+.265*i))
			var axis := Vector3.UP.rotated(Vector3.BACK,rot.z)
			var length := 6.7-i*.67
			blades.plate(axis*length*.5,Vector3(.68,length,.5),Art.INK,.13,rot)
			blades.plate(axis*(length-.54),Vector3(.73,.7,.56),Art.GOLD,.1,rot)
			blades.rod(axis*(length-.05),axis*(length+.85),.37,Art.WHITE,4,.015)
			edges.plate(axis*length*.59+Vector3.FORWARD*.256,
				Vector3(.39,length*.49,.105),Color.WHITE,.05,rot)
		_part(root,art,blades.bake(),Vector3.ZERO)
		_part(root,art,edges.bake(),Vector3.ZERO).material_override = lights

func pose(dt: float, clock: float, stage: int, dormant: bool, charge: float) -> void:
	settled = move_toward(settled,1. if dormant else 0.,dt*2.6)
	var lift := 1.-settled
	var awake := stage==2
	for i in 2:
		wings[i].visible = awake
		if awake:
			wings[i].scale = Vector3.ONE*maxf(.01,lift)
			wings[i].rotation.z = (1. if i else -1.)*(.06*sin(clock*3.)-.47*settled+.095*charge)
	position.y = lerpf(-.35,(1.08 if awake else .36)+sin(2.8*clock)*.14,lift)
	rotation.z = .028*sin(2.05*clock)*lift
	lights.albedo_color = (Color("ff4769") if awake else VIOLET).lerp(Color("fff5ce"),charge)*(.12+.88*lift)
	pilot.asleep = settled
	pilot.pose(clock,stage,charge)
	turn += dt*(-1.45 if awake else .42)*(1.+charge*2.)*lift
	wheel.rotation.z = turn
	spin += dt*(15.+8.*charge)*lift
	rotors[0].rotation.y = spin
	rotors[1].rotation.y = -spin
