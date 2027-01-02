extends RefCounted
## Model-space +X runs aft in the three factory exports. Keep their meshes,
## materials and wheel pivots intact. All game sockets are in -Z forward space.
const Vehicle=preload("res://models/vehicle.gd")
const Yard=preload("res://models/scrapyard.gd")
var scene:PackedScene
var factor:float
var mounts:Dictionary

func _init(asset:PackedScene,scale_factor:float,sites:Dictionary) -> void:
	scene=asset
	factor=scale_factor
	mounts=sites

func setup(art,root:Node3D,mobile:=false,_parts:Dictionary={},_sites:Dictionary={},_hinge:=Vector3.ZERO,_exterior:=false) -> void:
	var pose:Node3D=art.group(root)
	pose.name="Suspension"
	var shell:=scene.instantiate() as Node3D
	pose.add_child(shell)
	shell.name="Shell"
	shell.rotation.y=-PI/2
	shell.scale=Vector3.ONE*factor
	for index in [40,41,42]:
		var site:Dictionary=mounts[index]
		var dock:=Vehicle.mesh_node(art,pose,preload("res://assets/models/dock.res"),"module")
		dock.position=site.pos
		if index==40:
			art.drum(pose,site.pos-Vector3.UP*.075,.32,.14,art.INK)
		else:
			art.box(pose,Vector3(site.pos.x*.83,site.pos.y-.105,site.pos.z),Vector3(.66,.16,.41),art.INK)
	for index in [3,4]:
		art.box(pose,mounts[index].pos-Vector3.UP*.055,Vector3(.58,.11,.61),art.INK)
	if not mobile:
		var frame:Node3D=art.group(pose)
		frame.name="ServiceFrame"
		frame.hide()
		art.box(frame,Vector3(0,.64,0),Vector3(1.65,.32,3.98),art.INK)
		art.box(frame,Vector3(0,.93,-1.66),Vector3(1.55,.31,.59),art.STEEL)
		for i in [12,14]:
			art.box(frame,Vector3(0,.56,mounts[i].pos.z),Vector3(2.,.16,.19),art.STEEL)
		return
	var rollers:Array[Node]=[]
	for pattern in ["Wheel_*","Road_*","Drive_*","Idler_*"]:
		rollers.append_array(shell.find_children(pattern,"MeshInstance3D",true,false))
	root.set_meta("rollers",rollers)

func animate(root:Node3D,dt:float,speed:float,turn:float) -> void:
	var pose:=root.get_node("Suspension") as Node3D
	var travel:float=root.get_meta("travel",0.)+speed*dt
	root.set_meta("travel",travel)
	for hub:MeshInstance3D in root.get_meta("rollers"):
		var yaw:=turn*.4 if hub.name.begins_with("Wheel_Front") else 0.
		var radius:=hub.mesh.get_aabb().size.y*.5*factor
		hub.basis=Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,travel/radius)
	if not root.get_parent().has_meta("scrapyard"): return
	var h:=PackedFloat32Array()
	for i in range(12,16):
		var contact:Vector3=root.to_global(mounts[i].pos)
		h.append(Yard.height(contact.x,contact.z)-root.global_position.y)
	var span:Vector3=mounts[15].pos-mounts[12].pos
	pose.rotation.x=atan2((h[0]+h[1]-h[2]-h[3])*.5,span.z)
	pose.rotation.z=atan2((h[1]+h[3]-h[0]-h[2])*.5,span.x)
	pose.position.y=(h[0]+h[1]+h[2]+h[3])*.25
