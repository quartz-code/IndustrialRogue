extends Node3D
## World-space markers belong to the attacker. No timers run outside advance().
const Art = preload("res://art.gd")
const Ground = preload("res://models/director_yard.gd")
const Bot = preload("res://models/bots.gd")
const HOT := Color("fff3ae")
const PINK := Color("ff2866")
const FIRE := Color("ff591e")
signal cue(id: String, point: Vector3, db: float)
signal harm(amount: int, from: Vector3)
signal impact(point: Vector3, size: float)
var art: Art

func build(source: Art) -> void:
	art = source
	top_level = true
	global_transform = Transform3D.IDENTITY

func clear_parts() -> void:
	for part in get_children():
		part.hide()
		part.queue_free()

func line(tint: Color) -> MeshInstance3D:
	var mesh := art.box(self,Vector3.ZERO,Vector3.ONE,Color.WHITE)
	mesh.material_override = Bot._glow(tint)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.hide()
	return mesh

func span(mesh: MeshInstance3D, a: Vector3, b: Vector3, width: float, height: float) -> void:
	var axis := b-a
	mesh.visible = axis.length_squared()>.0001
	if not mesh.visible: return
	var up := Vector3.RIGHT if absf(axis.normalized().y)>.99 else Vector3.UP
	mesh.transform = Transform3D(Basis.looking_at(axis,up).scaled_local(Vector3(width,height,axis.length())),(a+b)*.5)

func disc(point: Vector3, radius: float, pink := true) -> MeshInstance3D:
	var mark := art.drum(self,point+Vector3.UP*.195,radius,.045,Color.WHITE)
	(mark.mesh as CylinderMesh).radial_segments = 48
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://assets/shaders/director_danger.gdshader")
	paint.set_shader_parameter("jump",true)
	paint.set_shader_parameter("dash",pink)
	paint.set_shader_parameter("extent",radius)
	mark.material_override = paint
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mark

static func charge(mark: MeshInstance3D, t: float) -> void:
	mark.material_override.set_shader_parameter("charge",clampf(t,0.,1.))

static func flat(point: Vector3) -> Vector3:
	return Vector3(point.x,0.,point.z)

# Clip at the first bunker wall, even when both endpoints are outside it.
static func clip(a: Vector3, b: Vector3) -> Vector3:
	a = flat(a)
	b = flat(b)
	for x: float in [-25.,25.]:
		for z: float in [-25.,25.]:
			var box := AABB(Vector3(x,0,z)-Ground.COVER*.5,Ground.COVER)
			var hit: Variant = box.intersects_segment(a,b)
			if hit!=null: b = hit
	return b

static func on_line(p: Vector3, a: Vector3, b: Vector3, radius: float) -> bool:
	if a.distance_squared_to(b)<.001: return false
	var nearest := Geometry3D.get_closest_point_to_segment(flat(p),a,b)
	return flat(p).distance_to(nearest)<=radius and Ground.clear_path(nearest,p)

# Local +Y along the trajectory. The glowing warhead and stabilisers stay
# legible even when the projectile is travelling towards the camera.
func projectile(guided: bool) -> MeshInstance3D:
	var core := art.drum(self,Vector3.UP*.1,.48,1.34,Art.WHITE)
	(core.mesh as CylinderMesh).top_radius = .34
	core.material_override = Bot._glow(HOT)
	var fins := preload("res://models/mesh_builder.gd").new()
	fins.rod(Vector3.DOWN*.72,Vector3.DOWN*.19,.51,Art.INK,8,.54)
	fins.rod(Vector3.DOWN*.41,Vector3.DOWN*.24,.56,Art.GOLD,8)
	fins.rod(Vector3.UP*.61,Vector3.UP*.74,.42,Art.INK,8)
	fins.rod(Vector3.UP*.74,Vector3.UP*1.08,.38,PINK if guided else Art.GOLD,8,.12)
	for i in 4:
		var outer := Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)
		fins.rod(outer*.42,outer*.73-Vector3.UP*.82,.17,PINK if guided else Art.GOLD,5,.075)
	var shell := MeshInstance3D.new()
	shell.mesh = fins.bake()
	core.add_child(shell)
	return core
