extends Node3D
## One projected marker. Its coordinates and clock come from the attack.
const Art = preload("res://art.gd")
enum Mode { LISTEN, STRIKE, RAM }
const HEIGHT := .19
var mark: MeshInstance3D
var paint := ShaderMaterial.new()

func build(art: Art) -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*2.
	mark = art.mesh(self,Vector3.ZERO,plane,Color.WHITE)
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint.shader = preload("res://assets/shaders/kuzma_signals.gdshader")
	mark.material_override = paint
	reset()

func reset() -> void:
	hide()

func listen(at: Vector3, radius: float, progress: float, loud: bool) -> void:
	_show(Mode.LISTEN,at,radius,progress,loud)

func strike(at: Vector3, radius: float, progress: float, echo: bool) -> void:
	_show(Mode.STRIKE,at,radius,progress,echo)

func ram(start: Vector3, end: Vector3, half_width: float, progress: float, returning: bool) -> void:
	var axis := end-start
	axis.y = 0.
	if axis.length_squared()<.001:
		reset()
		return
	_show(Mode.RAM,(start+end)*.5,half_width,progress,returning,axis)

func _show(mode: Mode, centre: Vector3, radius: float, progress: float, alternate: bool, axis := Vector3.ZERO) -> void:
	if radius<=0.:
		reset()
		return
	var half_span := axis.length()*.5
	var facing := Basis.looking_at(axis) if mode==Mode.RAM else Basis.IDENTITY
	# Include a radius beyond each endpoint, as in the swept collision test.
	var size := Vector3(radius,1.,half_span+radius)
	mark.transform = Transform3D(facing.scaled_local(size),Vector3(centre.x,HEIGHT,centre.z))
	paint.set_shader_parameter("phase",mode)
	paint.set_shader_parameter("half_span",half_span/radius)
	paint.set_shader_parameter("progress",clampf(progress,0.,1.))
	paint.set_shader_parameter("alternate",alternate)
	show()
