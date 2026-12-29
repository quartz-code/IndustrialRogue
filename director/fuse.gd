extends Node3D
## A last-shot option, never a health gate. Local +Z faces the player.
const Art = preload("res://art.gd")
const Bot = preload("res://models/bots.gd")
const FACE := AABB(Vector3(-.94,-.94,-.18),Vector3(1.88,1.88,.5))
const CYAN := Color("44fff3")
var brackets := Node3D.new()

func mount(art: Art, body: Node3D, at: Vector3, size: float, reverse: bool) -> void:
	body.add_child(self)
	position = at
	scale = Vector3.ONE*size
	rotation.y = PI if reverse else 0.
	hide()
	art.box(self,Vector3(0,0,-.55),Vector3(1.87,1.87,1.52),Art.INK)
	var pad := art.box(self,Vector3(0,0,.24),Vector3(1.7,1.7,.1),Art.WHITE)
	pad.material_override = Bot._glow(CYAN)
	# Lightning bolt on the ceramic cover.
	for i in 2:
		var stroke := art.box(self,Vector3(.09 if i else -.09,.31 if i else -.31,.314),
			Vector3(.18,.83,.04),Art.INK)
		stroke.rotation.z = -.59
	art.box(self,Vector3(0,0,.318),Vector3(.78,.17,.04),Art.INK)
	add_child(brackets)
	for i in 4:
		var corner := art.group(brackets)
		corner.rotation.z = PI*.5*i
		for j in 2:
			var bar := art.box(corner,Vector3(.91,.91,.33)-(Vector3.UP if j else Vector3.RIGHT)*.28,
				Vector3(.13,.68,.07) if j else Vector3(.68,.13,.07),Art.WHITE)
			bar.material_override = Bot._glow(Color.WHITE)

func advance(clock: float, available: bool) -> void:
	visible = available
	if available: brackets.scale = Vector3.ONE*(1.33+.18*cos(clock*8.))

func intersection(a: Vector3, b: Vector3, nearest: Vector3) -> Vector3:
	if not visible: return nearest
	var hit: Variant = FACE.intersects_segment(to_local(a),to_local(b))
	if hit==null: return nearest
	var p := to_global(hit)
	return p if a.distance_squared_to(p)<a.distance_squared_to(nearest) else nearest

func struck(point: Vector3) -> bool:
	return visible and FACE.grow(.004).has_point(to_local(point))
