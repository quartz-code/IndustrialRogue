extends Node3D
## Dorsal actuators and thrust vectoring, in the chassis frame.
const Builder = preload("res://models/mesh_builder.gd")
const Art = preload("res://art.gd")
const INK := Color("151923")
const STEEL := Color("697580")
const GOLD := Color("f4a62a")
const RED := Color("cc3528")
const HOT := Color("ff3977")
const PITCH := 1.52
var links: Array[MeshInstance3D] = []
var online: Array[bool] = [true,true]
var pods: Array[Node3D] = []
var jets: Array[MeshInstance3D] = []

func _mesh(art: Art, parent: Node3D, shape: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.mesh = shape
	art.surface(part, Color.WHITE, "crawler")
	return part

func _vertebra(tip: bool) -> ArrayMesh:
	var b := Builder.new()
	b.rod(Vector3.ZERO,Vector3.FORWARD*PITCH,.6,STEEL,8,.52)
	b.rod(Vector3.BACK*.13,Vector3.FORWARD*1.12,.8,INK,8,.71)
	b.rod(Vector3.FORWARD*.16,Vector3.FORWARD*.47,.86,GOLD,8,.82)
	b.rod(Vector3.FORWARD*1.11,Vector3.FORWARD*1.29,.7,HOT,8)
	if tip:
		for s: float in [-1.,1.]:
			var elbow := Vector3(.94*s,.13,-2.14)
			b.rod(Vector3.FORWARD*.84,elbow,.51,GOLD,7,.4)
			b.rod(elbow,elbow+Vector3(-.43*s,-.14,-1.58),.41,HOT,7,.04)
	return b.bake()

func _booster() -> ArrayMesh:
	var b := Builder.new()
	# Paired turbine nacelles on a hinged pylon. Local +Z points aft.
	b.plate(Vector3(0,2.4,.15),Vector3(1.38,6.,2.85),INK,.26)
	b.plate(Vector3(0,2.54,-1.12),Vector3(1.16,4.52,.62),GOLD,.14)
	b.plate(Vector3(0,6.9,.55),Vector3(.58,6.5,2.66),RED,.22,Vector3(.33,0,0))
	b.plate(Vector3(0,8.85,1.22),Vector3(.66,1.9,2.79),GOLD,.13,Vector3(.33,0,0))
	b.plate(Vector3(0,9.89,1.56),Vector3(.68,.46,2.73),INK,.08,Vector3(.33,0,0))
	b.plate(Vector3(0,7.99,-.48),Vector3(.26,4.14,.28),HOT,.08,Vector3(.33,0,0))
	var hub := Vector3.UP*5.2
	b.rod(hub+Vector3.FORWARD*2.7,hub+Vector3.BACK*2.8,1.33,INK,10)
	for d: float in [-2.64,.81]:
		b.rod(hub+Vector3.BACK*d,hub+Vector3.BACK*(d+.98),1.44,GOLD,10)
	b.rod(hub+Vector3.FORWARD*2.72,hub+Vector3.FORWARD*2.9,1.14,STEEL,10)
	b.rod(hub+Vector3.FORWARD*2.9,hub+Vector3.FORWARD*2.95,.92,INK,10)
	for i in 3:
		b.plate(hub+Vector3(0,(i-1)*.39,-2.99),Vector3(1.29,.19,.12),HOT,.045)
	b.rod(hub+Vector3.BACK*2.,hub+Vector3.BACK*3.1,1.04,STEEL,10,1.37)
	b.rod(hub+Vector3.BACK*3.1,hub+Vector3.BACK*3.16,1.19,HOT,10)
	return b.bake()

func build(art: Art) -> void:
	var link := _vertebra(false)
	for i in 11:
		links.append(_mesh(art,self,_vertebra(true) if i==10 else link))
	var booster := _booster()
	var exhaust := Builder.new()
	exhaust.rod(Vector3.ZERO,Vector3.BACK*5.6,.93,Color("fff4b6"),8,.05)
	for j in 6:
		var outer := Vector3.UP.rotated(Vector3.BACK,j*PI/3.)
		exhaust.rod(outer*.92,outer*.33+Vector3.BACK*3.6,.28,HOT,5,.015)
	var flame := exhaust.bake()
	var mat := flame.surface_get_material(0) as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for side: float in [-1.,1.]:
		var arm := art.group(self,Vector3(side*4.48,2.34,2.55))
		_mesh(art,arm,booster)
		pods.append(arm)
		var jet := MeshInstance3D.new()
		jet.mesh = flame
		jet.add_to_group(&"transient")
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		arm.add_child(jet)
		jet.position = Vector3(0,5.2,3.17)
		jets.append(jet)

func pose(time: float, unfold: float, rage: float, brace: float, thrust: float, turn: float) -> void:
	visible = unfold>0.
	if not visible: return
	var p := Vector3(0,0,6.4)
	for i in links.size():
		var part := links[i]
		var extension := smoothstep(i*.061,i*.061+.38,unfold)
		part.visible = extension>.01
		if not part.visible: continue
		# Distal joints follow the base with a delay, the fork counterbalances the lunge.
		var a := .37+.223*i+.29*rage+.15*sin(time*2.9-.38*i)+brace*.28-thrust*.52
		var sway := .36*sin(time*1.96-.24*i)+.28-.45*turn
		var axis := Vector3(sway,sin(a),cos(a)).normalized()
		part.position = p
		part.basis = Basis.looking_at(axis,Vector3.RIGHT).scaled_local(Vector3(1,1,extension))
		p += axis*PITCH*extension
	for i in 2:
		var arm := pods[i]
		arm.visible = online[i] and rage>.01
		if not arm.visible: continue
		var side := 1. if i else -1.
		arm.scale = Vector3.ONE*maxf(rage,.01)
		arm.rotation = Vector3(.04+.17*brace-.18*thrust,side*.13,
			-side*(1.34-.72*rage+.28*thrust-.12*brace))
		var ignition := sin(PI*smoothstep(.35+i*.13,.87+i*.13,rage))
		arm.rotation.z += side*.18*ignition
		var power := .14+.53*brace+1.54*thrust+1.83*ignition
		jets[i].scale = Vector3(.74+.26*thrust,.74+.26*thrust,power*(1.+.14*sin(time*64.+i)))

# Uncoil from the root, with the tip trailing behind the hull's rotation.
func sweep(weight: float) -> void:
	var p := Vector3(0,0,6.4)
	for i in links.size():
		var part := links[i]
		var dir := Vector3(-.045*i,-.37,1.).normalized()
		var straight := Basis.looking_at(dir,Vector3.RIGHT)
		part.basis = part.basis.orthonormalized().slerp(straight,weight)
		part.position = p
		p -= part.basis.z*PITCH
