extends SceneTree

# Read-only workshop audit. Populate the shop inventory in memory without a save file.
const Art = preload("res://art.gd")
const Service = preload("res://models/service.gd")
const Profile = preload("res://profile.gd")
const Parts = preload("res://parts.gd")
const DIR := "res://assets/models/"
var failed := false

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)

func exercise() -> void:
	var profile := Profile.new()
	for page: Array in Parts.SHOP:
		for product: int in page:
			var code: int = Parts.PRODUCTS[product]
			if code >= 0 and not profile.owns(code):
				profile.issue(code)

	var art := Art.new()
	var world := art.group(root)
	art.garage(world)
	Service.shelves(art, world)
	var car := art.group(world)
	profile.chassis.generator.setup(art, car)
	Service.bay(art, car, profile.mounts, profile.chassis.hinge)
	var objects := {}
	Service.storage(art, art.group(world), profile, -1, objects)
	Service.mounts(art, art.group(car), profile, -1, objects)
	await physics_frame

	var counts := {}
	for node: MeshInstance3D in world.find_children("*", "MeshInstance3D", true, false):
		var mesh := node.mesh as ArrayMesh
		if mesh == null or not mesh.resource_path.begins_with(DIR):
			continue
		var file := mesh.resource_path.get_file()
		var triangles := 0
		for i in mesh.get_surface_count():
			var indices := mesh.surface_get_array_index_len(i)
			check(mesh.surface_get_primitive_type(i) == Mesh.PRIMITIVE_TRIANGLES, file)
			check(mesh.surface_get_array_len(i) >= 3 and indices > 0 and indices % 3 == 0, file)
			triangles += indices / 3
		check(triangles > 0 and mesh.get_aabb().has_volume(), "Empty geometry: " + file)
		if not counts.has(file):
			print(file, " | triangles ", triangles, " | ", node.get_path())
		counts[file] = counts.get(file, 0) + 1

	var expected := 0
	for file in DirAccess.get_files_at(DIR):
		if file.ends_with(".res"):
			expected += 1
			check(counts.has(file), "Missing in workshop: " + file)
	# The starter weapon is on the roof. The rest of the arsenal is on the rack.
	var arsenal := ["hornet", "hammer", "blizzard", "hail", "mk1"]
	for i in arsenal.size():
		var slot := 40 if i == 0 else Parts.storage(18 + i)
		var item := objects.get(slot) as MeshInstance3D
		check(item != null and item.mesh != null and item.mesh.resource_path == DIR + arsenal[i] + ".res",
			"Expected %s at slot %d" % [arsenal[i], slot])
		if item and i < 4:
			var ring := item.get_node_or_null("Ring") as MeshInstance3D
			check(ring != null and ring.mesh != null and ring.mesh.resource_path == DIR + "ring.res",
				"Missing ring at slot %d" % slot)
	check(counts.get("ring.res", 0) == 4, "Expected four rings")
	check(expected == 21 and counts.size() == expected, "Unexpected model inventory")
	print("Workshop models: %d/%d | rings: %d | %s" % [
		counts.size(), expected, counts.get("ring.res", 0), "FAIL" if failed else "PASS"])
	world.free()
	quit(1 if failed else 0)
