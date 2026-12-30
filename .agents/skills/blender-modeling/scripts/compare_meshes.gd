extends SceneTree

# Сверяем массивы cook.gd после декодирования, без записи ресурсов на диск.
const LABELS := {
	Mesh.ARRAY_VERTEX: "вершины",
	Mesh.ARRAY_NORMAL: "нормали",
	Mesh.ARRAY_TANGENT: "касательные",
	Mesh.ARRAY_COLOR: "цвета и зоны",
	Mesh.ARRAY_INDEX: "индексы",
}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("Передай пути к пробным .res из cook.gd")
		quit(2)
		return
	var failed := false
	for path in args:
		var mesh := load_mesh(path)
		if not mesh:
			failed = true
			continue
		var original := "res://assets/models/".path_join(path.get_file())
		var arrays := mesh.surface_get_arrays(0)
		var count: int = arrays[Mesh.ARRAY_INDEX].size() / 3
		print(path.get_file(), "  треугольники ", count, "  AABB ", mesh.get_aabb())
		if not ResourceLoader.exists(original):
			print("  Новый ресурс, нет ", original)
			continue
		var before := load_mesh(original)
		if not before:
			failed = true
			continue
		var old := before.surface_get_arrays(0)
		var changes := PackedStringArray()
		for i in Mesh.ARRAY_MAX:
			if typeof(old[i]) != typeof(arrays[i]) or old[i] != arrays[i]:
				changes.append(LABELS.get(i, "канал %d" % i))
		var old_count: int = old[Mesh.ARRAY_INDEX].size() / 3
		if changes.is_empty():
			print("  Массивы совпадают")
		else:
			print("  Изменились ", ", ".join(changes), "  треугольники Δ ", count-old_count, "  AABB до ", before.get_aabb())
	quit(int(failed))

func load_mesh(path: String) -> ArrayMesh:
	if not path.ends_with(".res") or not FileAccess.file_exists(path):
		push_error("Нет .res по пути "+path)
		return null
	var mesh := ResourceLoader.load(path, "ArrayMesh", ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
	if (not mesh or mesh.get_surface_count() != 1
			or mesh.surface_get_primitive_type(0) != Mesh.PRIMITIVE_TRIANGLES
			or mesh.surface_get_array_index_len(0) <= 0):
		push_error("Ожидается одна индексированная поверхность cook.gd в "+path)
		return null
	return mesh
