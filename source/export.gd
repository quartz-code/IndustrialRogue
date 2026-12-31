extends SceneTree
const Game = preload("res://director/arena.gd")
var g: Game
var cat: Game.Field.Shustrik
var car: CharacterBody3D
var nodes: Array[MeshInstance3D] = []
var roles: Array[int]=[]
var dest := "res://.local-test/shu-film/"
var indices := {}
func _initialize()->void:
	run.call_deferred()

func scan(root_node:Node3D,base:int)->void:
	var r:=cat.rig
	for node: MeshInstance3D in root_node.find_children("*","MeshInstance3D",true,false):
		if not node.mesh or not node.is_visible_in_tree():continue
		if base==1 and node.mesh is BoxMesh:continue
		var role:=base
		if r.pilot.is_ancestor_of(node):role=3 if node in r.pilot._eyes else 2
		if node in r.tyres:role=4
		if node==r.hull:role=7
		if node in r.cells:role=8
		if node in r.hardpoints:role=11
		roles.append(role)
		nodes.append(node)
		if not node.mesh in indices:indices[node.mesh]=indices.size()
func write_geo()->void:
	var f:=FileAccess.open(dest+"geo",FileAccess.WRITE)
	f.store_32(indices.size())
	var count:=0
	for mesh:Mesh in indices:
		if mesh.get_surface_count()==0:print("!!")
		var arr:=mesh.surface_get_arrays(0)
		var pos:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
		var nor:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
		var cs:=PackedColorArray()
		if arr[Mesh.ARRAY_COLOR]!=null:cs=arr[Mesh.ARRAY_COLOR]
		if cs.size()==0:
			var mat:=mesh.surface_get_material(0) as StandardMaterial3D
			cs.resize(pos.size())
			cs.fill(mat.albedo_color if mat else Color.WHITE)
		var tri:=PackedInt32Array()
		if arr[Mesh.ARRAY_INDEX]!=null:tri=arr[Mesh.ARRAY_INDEX]
		if tri.size()==0:tri=range(pos.size())
		f.store_32(pos.size())
		f.store_32(tri.size())
		f.store_buffer(pos.to_byte_array())
		f.store_buffer(nor.to_byte_array())
		f.store_buffer(cs.to_byte_array())
		f.store_buffer(tri.to_byte_array())
		count+=tri.size()/3
		var k:=nodes.filter(func(n):return n.mesh==mesh)[0] as MeshInstance3D
		print(indices[mesh]," ",k.name," ",roles[nodes.find(k)]," ",pos.size()," ",tri.size()/3," ",cs[0]," ",k.global_position," ",k.mesh.get_aabb())
	f.store_32(nodes.size())
	for i in nodes.size():
		f.store_32(indices[nodes[i].mesh])
		f.store_32(roles[i])
	print("Nodes ",nodes.size()," meshes ",indices.size()," triangles ",count)
	f.close()

func run()->void:
	seed(812)
	change_scene_to_file("res://director/shustrik.tscn")
	await scene_changed
	g=current_scene
	g.set_physics_process(false)
	await physics_frame
	cat=g.battle.opponent
	car=g.actor
	g._release()
	cat.position=Vector3.ZERO
	cat.rotation.y=0.
	cat.rig.rotation.y=PI
	car.position=Vector3.ZERO
	car.rotation.y=PI
	var r:=cat.rig
	scan(r,1)
	scan(car,10)
	write_geo()
	var f:=FileAccess.open(dest+"motion",FileAccess.WRITE)
	var dt:=1./24.
	var pilot:=r.pilot
	for i in 864:
		var t:=i*dt
		var v:=clampf(24.*(t-6.74),0.,22.)
		if t>=19.5 and t<24.:v=11.*(1.-smoothstep(19.45,20.18,t))-23.*smoothstep(21.4,21.87,t)
		if t>32.:v*=1.-smoothstep(32.06,34.2,t)
		var turn:=.47*sin(6.31*(t-9.17))*smoothstep(9.,9.48,t)*(1.-smoothstep(10.43,11.,t))
		turn+=.62*sin(PI*smoothstep(12.,13.62,t))-.54*sin(PI*smoothstep(24.43,27.04,t))+.7*sin(PI*smoothstep(28.67,30.81,t))-.57*sin(PI*smoothstep(31.95,34.3,t))
		for shot:float in [13.95,15.38,16.25,21.45,24.14,27.65,28.53]:
			if t>=shot and t<shot+dt:
				r.strokes[0 if shot in [13.95,15.38,24.14,27.65] else 1]=.215
				if shot==21.45:r.strokes[0]=.215
		pilot.tap=sin(PI*smoothstep(4.46,5.08,t))+.71*sin(PI*smoothstep(5.17,5.52,t))+.81*sin(PI*smoothstep(19.89,20.43,t))+.62*sin(PI*smoothstep(20.51,20.88,t))+.63*sin(PI*smoothstep(35.4,35.84,t))
		pilot.look_up=.21*sin(PI*smoothstep(3.,4.67,t))+.27*smoothstep(34.56,35.36,t)
		r.pose(dt,t,v*dt,turn,t<11.,2)
		r.rotation.z=.074*turn
		r.position.y=.018*(1.+cos(t*16.1))*minf(1.,absf(v)*.25)
		pilot._head.rotation.z+=.27*smoothstep(34.65,35.35,t)
		pilot._head.rotation.y+=-.25+.51*smoothstep(3.12,4.18,t)-.26*smoothstep(4.26,4.62,t)
		for k in 2:
			var narrow:=1.-.84*exp(-pow((t-3.63)*18.,2.))-.82*exp(-pow((t-34.72)*17.,2.))
			pilot._upper[k].rotation.x=lerpf(-.09,.93,narrow)
			pilot._lower[k].rotation.x=lerpf(-.07,-.81,narrow)
			pilot._eyes[k].rotation.y=.037*(2*k-1)+.14*sin(t*4.12)
		g.profile.chassis.generator.animate(car,dt,16.,0.)
		if i==84:print("LOOK ",r.muzzle(0),pilot._eyes[0].global_position,pilot._eyes[1].global_position,pilot._paws[1].global_position)
		var all:=PackedVector3Array()
		for n in nodes:
			var tr:=n.global_transform
			all.append(tr.basis.x)
			all.append(tr.basis.y)
			all.append(tr.basis.z)
			all.append(tr.origin)
		for p in [r.global_transform.basis.x,r.global_transform.basis.y,r.global_transform.basis.z,r.global_position,r.muzzle(0),r.muzzle(1),r.hardpoints[2].global_position,r.wheels[0].global_position,r.wheels[2].global_position,pilot._eyes[0].global_position,pilot._eyes[1].global_position,pilot._paws[0].global_position,pilot._paws[1].global_position]:
			all.append(p)
		f.store_buffer(all.to_byte_array())
	f.close()
	unload_current_scene()
	await process_frame
	quit()
