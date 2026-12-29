extends RefCounted
## Damage volumes stay in the local space of animated hardpoints.
## The first two mounts are always guns. Each enemy owns a fresh bank.
const Bot = preload("res://models/bots.gd")
class Part:
	var label: String
	var mount: Node3D
	var bounds: AABB
	var hp: int
	var capacity: int
	var flash := 0.
	var surfaces: Array[MeshInstance3D] = []

	func active() -> bool:
		return hp>0 and mount.is_visible_in_tree()

	func paint(material: Material) -> void:
		for mesh in surfaces: mesh.material_overlay = material

var parts: Array[Part] = []
signal hit(part: Part, point: Vector3)
signal broken(index: int)

func add(label: String, mount: Node3D, bounds: AABB, hp: int) -> void:
	var part := Part.new()
	part.label = label
	part.mount = mount
	part.bounds = bounds
	part.hp = hp
	part.capacity = hp
	if mount is MeshInstance3D: part.surfaces.append(mount)
	for mesh: MeshInstance3D in mount.find_children("*","MeshInstance3D",true,false):
		part.surfaces.append(mesh)
	parts.append(part)

func gun_count() -> int:
	return int(parts[0].hp>0)+int(parts[1].hp>0)

func intersection(a: Vector3, b: Vector3, hull: Vector3) -> Vector3:
	var nearest := hull
	for part in parts:
		if not part.active(): continue
		var point: Variant = part.bounds.intersects_segment(part.mount.to_local(a),part.mount.to_local(b))
		if point==null: continue
		var world := part.mount.to_global(point)
		if a.distance_squared_to(world)<a.distance_squared_to(nearest): nearest = world
	return nearest

func damage(point: Vector3, amount: int) -> bool:
	if amount<=0: return false
	for i in parts.size():
		var part := parts[i]
		if not part.active() or not part.bounds.grow(.003).has_point(part.mount.to_local(point)): continue
		part.hp = maxi(0,part.hp-amount)
		if part.hp==0:
			part.paint(null)
			part.mount.hide()
			broken.emit(i)
		else:
			part.flash = .09
			part.paint(Bot._glow(Color("fff3bba0")))
		hit.emit(part,point)
		return true
	return false

func tick(dt: float) -> void:
	for part in parts:
		if part.flash<=0. or part.hp==0: continue
		part.flash = maxf(0.,part.flash-dt)
		if part.flash==0.:
			part.paint(Bot._glow(Color("ec4a1f4b")) if part.hp*2<=part.capacity else null)
