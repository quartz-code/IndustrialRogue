extends Node3D
## Only the isolated yard owns these lights. Nothing touches shared surface materials.
const Art = preload("res://art.gd")
var lamps: Array[OmniLight3D] = []
var intensity := 0.
var clock := 0.
var glow := StandardMaterial3D.new()

func build(art: Art) -> void:
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for x: float in [-25.,25.]:
		for z: float in [-25.,25.]:
			var p := Vector3(x-signf(x)*4.7,4.86,z-signf(z)*3.95)
			art.drum(self,p,.66,.36,Art.INK)
			var lens := art.drum(self,p+Vector3.UP*.56,.42,.8,Art.RED)
			lens.material_override = glow
			var lamp := OmniLight3D.new()
			add_child(lamp)
			lamp.position = p+Vector3.UP*2.
			lamp.light_color = Color("ff4223")
			lamp.omni_range = 18.
			lamp.omni_attenuation = .56
			lamps.append(lamp)
	visible = false

func advance(dt: float, emergency: bool, sun: DirectionalLight3D) -> void:
	if not emergency and intensity<=0.: return
	intensity = move_toward(intensity,1. if emergency else 0.,dt*1.25)
	visible = intensity>0.
	clock += dt
	var env := get_world_3d().environment
	env.fog_light_color = Color("d7ac8e").lerp(Color("cb694d"),intensity)
	env.background_energy_multiplier = lerpf(1.,.64,intensity)
	sun.light_color = Color("ffe1c1").lerp(Color("ffb880"),intensity)
	var pulse := .5+.5*sin(clock*TAU*1.25)
	glow.albedo_color = Color("ff2820").lerp(Color("ffed8a"),pulse)
	for lamp in lamps:
		lamp.light_energy = intensity*(.8+3.1*pulse)
