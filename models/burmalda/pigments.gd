@tool
extends EditorScenePostImport

# Both GLBs carry linear enamel colours in COLOR_0, also on non-emissive surfaces.
func _post_import(scene: Node) -> Object:
	for part: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		for index in part.mesh.get_surface_count():
			var material := part.mesh.surface_get_material(index) as BaseMaterial3D
			if material and part.mesh.surface_get_format(index) & Mesh.ARRAY_FORMAT_COLOR:
				material.vertex_color_use_as_albedo = true
	return scene
