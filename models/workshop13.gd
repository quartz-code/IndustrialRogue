extends Node3D
const Rig = preload("res://models/kuzma.gd")
const Art = preload("res://art.gd")
var shell := preload("res://models/mill_shell.gd").new()
var floor_mat := ShaderMaterial.new()
var prints := PackedVector4Array()
var night := -1.
var strobe := OmniLight3D.new()

func build(art: Art) -> void:
	var floor_body := art.solid(self,Vector3.DOWN*.5,Vector3(90,1,118),shell.INK)
	floor_body.collision_layer = 4
	floor_body.collision_mask = 0
	prints.resize(8)
	floor_mat.shader = preload("res://assets/shaders/workshop13.gdshader")
	floor_body.get_child(0).material_override = floor_mat
	shell.build(self,art)
	add_child(strobe)
	strobe.light_color = Color("ff3455")
	strobe.omni_range = 19.
	strobe.light_energy = 0.

func lighting(env: Environment, sun: DirectionalLight3D, value: float, rig: Rig) -> void:
	floor_mat.set_shader_parameter("spider",rig.global_position)
	for i in 8:
		var at := rig.to_global(rig.feet[i])
		var height := 1.-smoothstep(.01,1.97,at.y)
		prints[i] = Vector4(at.x,at.z,height,1. if rig.gait.sliding and i%4 in [1,2] else 0.)
	floor_mat.set_shader_parameter("prints",prints)
	rig.steel.set_shader_parameter("detail",Art.Rendering.level)
	if night==value: return
	night = value
	rig.steel.set_shader_parameter("night",night)
	floor_mat.set_shader_parameter("night",night)
	var outage := smoothstep(.7,1.,night)
	sun.light_energy = lerpf(1.25,.49,night)*(1.-.989*outage)
	sun.light_color = Color("fff2d6").lerp(Color("8badff"),night)
	env.ambient_light_color = Color("acbdcc").lerp(Color("7ba8e9"),night)
	env.ambient_light_energy = lerpf(.88,.39,night)*(1.-.975*outage)
	env.fog_enabled = true
	env.fog_light_color = Color("476069").lerp(Color("02050b"),night)
	shell.power(value)
	env.fog_density = .004
