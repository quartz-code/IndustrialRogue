extends SceneTree

const Boss = preload("res://models/burmalda/burmalda.tscn")
var failed := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed += 1
		push_error(label)

func exercise() -> void:
	var boss := Boss.instantiate()
	root.add_child(boss)
	var count := 0
	var surfaces := 0
	var bounds := AABB()
	for part: MeshInstance3D in boss.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(part.global_transform * part.get_aabb())
		for index in part.mesh.get_surface_count():
			surfaces += 1
			var mat := part.mesh.surface_get_material(index) as BaseMaterial3D
			check(mat != null and mat.vertex_color_use_as_albedo, part.name + " lost enamel")
			check(bool(part.mesh.surface_get_format(index) & Mesh.ARRAY_FORMAT_COLOR), part.name + " missing colour data")
			count += part.mesh.surface_get_array_index_len(index) / 3
	check(surfaces <= 16 and surfaces >= 7, "unexpected surface count")
	check(count > 70000 and count < 120000, "missing or excessive geometry")
	check(absf(bounds.position.y) < .01 and bounds.end.y > 5.3, "floor or crown height")
	check(bounds.position.z < -4.4 and bounds.end.z < 4., "carrier direction")
	check(absf(boss.get_node("Queen").position.y - 1.94) < .01, "dais contact")
	boss.pose(.16, -.22, .1)
	check(is_equal_approx(boss.mask.rotation.y, .16), "mask pivot")
	check(is_equal_approx(boss.left.rotation.y, -.22) and is_equal_approx(boss.right.rotation.y, .1), "independent emitters")
	check(boss.left.position.x < -1.5 and boss.right.position.x > 1.5, "emitter mounts")
	boss.pose(1., -1., 1.)
	check(absf(boss.mask.rotation.y) < .27 and absf(boss.left.rotation.y) < .33 and absf(boss.right.rotation.y) < .33, "angle limits")
	print("BURMALDA triangles=", count, " surfaces=", surfaces, " bounds=", bounds, " failed=", failed)
	boss.free()
	quit(1 if failed else 0)
