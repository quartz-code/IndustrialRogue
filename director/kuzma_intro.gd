extends Node3D
## The driver's sight hits the canopy. Only the opening owns this light.
const Boss = preload("res://director/kuzma.gd")
const Foley = preload("res://director/foley.gd")
var dot := MeshInstance3D.new()
var glow := OmniLight3D.new()
var beam: MeshInstance3D

func setup(k: Boss) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = .046
	mesh.height = .092
	dot.mesh = mesh
	dot.material_override = k._glow(Color("fff7e2"))
	# A soft additive halo on the dark coat. Keep the centre depth tested.
	var halo := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(.76,.76)
	halo.mesh = quad
	var material := ShaderMaterial.new()
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never;
void vertex() {
	MODELVIEW_MATRIX = mat4(vec4(1,0,0,0),vec4(0,1,0,0),vec4(0,0,1,0),MODELVIEW_MATRIX[3]);
}
void fragment() {
	float r = length(UV-.5);
	ALBEDO = vec3(1.,.017,.043);
	ALPHA = exp(-10.*r) + .75 * (1.-smoothstep(.049,.111,r));
}"""
	material.shader = shader
	halo.material_override = material
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dot.add_child(halo)
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dot)
	glow.light_color = Color("ff1027")
	glow.omni_range = .92
	glow.light_energy = 5.
	add_child(glow)
	beam = k.markers.line(Color("ff2345"))
	beam.reparent(self)
	beam.show()

func aim(point: Vector3, origin: Vector3) -> void:
	dot.global_position = point
	glow.global_position = point+Vector3.BACK*.14
	var axis := origin-point
	beam.global_transform = Transform3D(Basis.looking_at(axis).scaled_local(Vector3(.007,.007,axis.length())),point+axis*.5)

func compose(dt: float, t: float, k: Boss, camera: Camera3D, sound: Foley, driver: Vector3) -> void:
	var rig := k.rig
	var pilot := rig.pilot
	var pull := smoothstep(1.19,1.42,t)-smoothstep(1.55,1.91,t)
	var recoil := sin((t-1.68)*20.)*exp(-maxf(t-1.68,0.)*4.) if t>1.68 else 0.
	rig.danger = smoothstep(1.24,1.48,t)*.86
	rig.pose(dt,t*.68,0.,.86*pull,.76*pull,[driver,driver],t>1.2)
	pilot.spot(t)
	visible = t<1.04
	if visible:
		var x := -.97+.97*smoothstep(.04,.44,t)
		var nose := pilot._head.to_global(Vector3(x,-.29-absf(x)*.28,-1.62+x*x*.38))
		aim(nose,driver+Vector3(0,2.4,0))
	if t-dt<.42 and t>=.42: sound.at("relay",rig.pod.global_position,-10.)
	if t-dt<1.4 and t>=1.4: sound.at("press_lock",rig.pod.global_position,-6.)
	if t-dt<1.68 and t>=1.68: sound.at("land",k.position,-4.)
	if t<1.04:
		var eyes := pilot._head.global_position
		camera.fov = lerpf(39.,33.,smoothstep(.44,.9,t))
		camera.position = eyes+Vector3(-1.06+t*.91,.06,6.-t*1.52)
		camera.look_at(eyes+Vector3(0,-.08,.72))
	elif t<1.64:
		var paws := (pilot._paws[0].global_position+pilot._paws[1].global_position)*.5
		camera.position = paws+Vector3(1.53-2.*(t-1.),.53,4.2)
		camera.fov = 34.-4.*pull
		camera.look_at(paws)
	else:
		var travel := smoothstep(1.64,2.18,t)
		camera.fov = 47.+6.*travel
		camera.position = k.position+Vector3(-1.2,1.5,13.7).lerp(Vector3(-13.+t*1.6,-4.7,27.),travel)
		camera.look_at(k.position+Vector3(0,1.25,4.4).lerp(Vector3(3.55,.61,2.),travel))
		camera.rotate_object_local(Vector3.BACK,.065*travel+.033*recoil)
