extends SceneTree

# Vertex colors preserve the Blender finishes in the shared comic shader.
func cook(source: MeshInstance3D, path: String) -> bool:
	var mesh := source.mesh
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var colors := PackedColorArray()
	for i in mesh.get_surface_count():
		var material := mesh.surface_get_material(i) as StandardMaterial3D
		if not material:
			return false
		# Alpha stores the panel ID. Keep RGB for unmounted parts.
		var tint := material.albedo_color
		var zone:int = {"body":1,"wing":2,"trim":3,"rim":4}.get(material.resource_name,0)
		tint.a = 1.0-zone*.125
		var surface := mesh.surface_get_arrays(i)
		var offset := vertices.size()
		for position: Vector3 in surface[Mesh.ARRAY_VERTEX]:
			vertices.append(source.global_transform * position)
			colors.append(tint)
		for normal: Vector3 in surface[Mesh.ARRAY_NORMAL]:
			normals.append((source.global_basis * normal).normalized())
		for index: int in surface[Mesh.ARRAY_INDEX]:
			indices.append(offset+index)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	if indices.is_empty() or vertices.size() != normals.size():
		return false
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	print(path, "  AABB ", result.get_aabb(), "  triangles ", indices.size()/3)
	return ResourceSaver.save(result,path,ResourceSaver.FLAG_COMPRESS)==OK

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var folder := OS.get_cmdline_user_args()[0]
	var parts:=OS.get_cmdline_user_args().slice(1)
	if parts.is_empty(): parts=PackedStringArray(["cab","wheel","trail","hood","engine","mk2","battery","cell","cooler","dual","armor","strut"])
	for part: String in parts:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(folder.path_join(part+".glb"),state)!=OK:
			quit(1)
			return
		var scene := doc.generate_scene(state)
		root.add_child(scene)
		var items := scene.find_children("*","MeshInstance3D",true,false)
		var success := items.size()==1 and cook(items.front(),folder.path_join(part+".res"))
		scene.free()
		if not success:
			push_error("GLB import failed for "+part)
			quit(1)
			return
	quit(0)
