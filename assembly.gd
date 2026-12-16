extends RefCounted

var carried: Node3D
var swing := Vector2.ZERO
var phase := 0.0
var lift := 0.0

func pickup(art: RefCounted, camera: Camera3D, part: int, origin: Vector3) -> void:
	carried = art.module(camera,Vector3.ZERO,part)
	carried.global_position = origin-Vector3.UP*.265
	carried.global_rotation = Vector3(0,PI/2,0)
	carried.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lift = .25
	var t := carried.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(carried,"position",rest(camera),lift)
	t.tween_property(carried,"rotation",Vector3(.1,-.38,-.1),lift)
	t.tween_property(carried,"scale",Vector3.ONE*.245,lift)

func rest(camera: Camera3D) -> Vector3:
	var h := tan(deg_to_rad(camera.fov*.5))*.66
	return Vector3(h*1.08,-h*.64,-.66)

func follow(delta: float, camera: Camera3D, velocity: Vector3) -> void:
	if not is_instance_valid(carried):
		return
	lift -= delta
	if lift>0:
		return
	phase += delta*velocity.length()*2.2
	swing = swing.limit_length(.048).lerp(Vector2.ZERO,1-exp(-delta*9))
	var off := Vector3(swing.x,swing.y+sin(phase)*.011,0)
	carried.position = carried.position.lerp(rest(camera)+off,1-exp(-delta*14))

func release() -> Vector3:
	var pos := carried.global_position
	carried.hide()
	carried.queue_free()
	carried = null
	return pos

func travel(node: Node3D, source: Vector3, locking: bool) -> void:
	var dest := node.global_position
	node.global_position = source
	var t := node.create_tween().set_trans(Tween.TRANS_QUAD)
	var peak := dest+Vector3.UP*.26 if locking else source+Vector3.UP*.32
	if locking:
		node.scale = Vector3.ONE*.245
		t.parallel().tween_property(node,"scale",Vector3.ONE,.17)
	t.parallel().tween_property(node,"global_position",peak,.17).set_ease(Tween.EASE_OUT)
	t.tween_property(node,"global_position",dest,.13).set_ease(Tween.EASE_IN)
	t.tween_property(node,"global_position:y",dest.y+.035,.046)
	t.tween_property(node,"global_position",dest,.055)

func marks(art: RefCounted, rack: Node3D, point: Vector3, free: bool) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("4cd7d0") if free else Color("e84c42")
	for side in [-1,1]:
		var bar: MeshInstance3D = art.box(rack,point+Vector3(.39*side,-.21,.402),Vector3(.095,.064,.11),Color.WHITE)
		bar.material_override = mat
	var tag: Label3D = art.sign3(rack,point+Vector3.UP*.88,"СВОБОДНО" if free else "ЗАНЯТО",mat.albedo_color,.0024)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.outline_size = 13
