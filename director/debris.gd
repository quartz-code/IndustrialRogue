extends Node3D
## Cosmetic wreckage shares the combat clock. No collision layers or damage.
const Modules = preload("res://director/modules.gd")
const Yard = preload("res://models/director_yard.gd")
const LIMIT := 8
class Fragment extends Node3D:
	var velocity: Vector3
	var spin: Vector3
	var bounds: AABB
	var age := 0.
	var socket: Node3D
	var smoke := 0.

var pieces: Array[Fragment] = []
signal bounce(point: Vector3, speed: float)
signal smoulder(point: Vector3)

func detach(part: Modules.Part, outward: Vector3) -> void:
	if pieces.size()==LIMIT:
		pieces.pop_front().queue_free()
	var piece := Fragment.new()
	pieces.append(piece)
	add_child(piece)
	piece.position = part.mount.to_global(part.bounds.get_center())
	piece.socket = part.mount
	# Keep the entire assembly around its centre, without running any
	# behaviour or copying transient muzzle flashes and exhaust.
	for source in part.surfaces:
		if source.is_in_group(&"transient"): continue
		var mesh := MeshInstance3D.new()
		mesh.mesh = source.mesh
		mesh.material_override = source.material_override
		piece.add_child(mesh)
		mesh.global_transform = source.global_transform
		piece.bounds = piece.bounds.merge(mesh.transform*mesh.get_aabb())
	var side := outward.cross(Vector3.UP)
	piece.velocity = outward*10.5+Vector3.UP*7.8+side*2.
	piece.spin = side*5.2+Vector3.UP*2.7+outward*1.6

func advance(dt: float) -> void:
	for i in range(pieces.size()-1,-1,-1):
		var piece := pieces[i]
		piece.age += dt
		if piece.age>=4.:
			piece.queue_free()
			pieces.remove_at(i)
			continue
		piece.smoke -= dt
		if piece.age<1.8 and piece.smoke<=0. and is_instance_valid(piece.socket):
			smoulder.emit(piece.socket.global_position)
			piece.smoke = .09
		if piece.age>3.25: piece.scale = Vector3.ONE*(1.-smoothstep(3.25,4.,piece.age))
		piece.velocity.y -= 24.*dt
		piece.position += piece.velocity*dt
		if piece.spin.length_squared()>.001:
			piece.rotate(piece.spin.normalized(),piece.spin.length()*dt)
		for axis in [0,2]:
			if absf(piece.position[axis])>59.:
				piece.position[axis] = signf(piece.position[axis])*59.
				piece.velocity[axis] *= -.45
		var floor_y := 0.
		if not Yard.clear_path(piece.position,piece.position):
			floor_y = Yard.COVER.y*.5
		var bottom := (piece.transform*piece.bounds).position.y
		if bottom>=floor_y: continue
		piece.position.y += floor_y-bottom
		if piece.velocity.y < -3. and piece.age<3.25:
			bounce.emit(Vector3(piece.position.x,floor_y,piece.position.z),-piece.velocity.y)
		piece.velocity *= Vector3(.81,-.32,.81)
		piece.spin *= .68

func throw_wheel(wheel: MeshInstance3D, outward: Vector3) -> void:
	var part := Modules.Part.new()
	part.mount = wheel
	part.bounds = wheel.get_aabb()
	part.surfaces.append(wheel)
	detach(part,outward.normalized())
	wheel.hide()
