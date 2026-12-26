extends RefCounted

# One material per palette entry, including every instance of the same enemy.
const FINISH := {
	"paint": 1, "metal": 2, "rubber": 3, "glass": 4, "plastic": 5,
	"concrete": 6, "concrete_grid": 6, "yard": 7, "rock": 8, "display": 9, "indicator": 10, "scrapyard_ground": 11
}
const OUTLINED := ["painted_mesh","rover","module","drone","crawler","cog",
	"kit0","kit1","kit2","kit3","paint","metal","rubber","glass","plastic"]
static var level := 2
static var _palette := {}
static var _ink: ShaderMaterial

static func light(environment: Environment, sun: DirectionalLight3D) -> void:
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("bec9e5")
	environment.ambient_light_energy = .55
	environment.fog_density = .0042
	environment.fog_light_color = Color("d7ac8e")
	sun.light_color = Color("ffe6be")
	sun.light_energy = .78
	sun.shadow_bias = .055
	sun.shadow_normal_bias = 1.15
	sun.directional_shadow_max_distance = 68
	sun.directional_shadow_blend_splits = true

static func surface(node: MeshInstance3D, paint: Color, kind: String, grit: ImageTexture) -> void:
	var key := kind+paint.to_html()
	if not _palette.has(key):
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://surface.gdshader")
		mat.set_shader_parameter("grit",grit)
		if kind=="scrapyard_ground":
			mat.set_shader_parameter("roads",preload("res://assets/yard_roads.png"))
		mat.set_shader_parameter("paint",paint)
		mat.set_shader_parameter("finish",FINISH.get(kind, 0))
		mat.set_shader_parameter("facility",kind=="facility")
		mat.set_shader_parameter("grid",kind=="concrete_grid")
		mat.set_shader_parameter("scenery",kind in ["quarry","horizon"])
		mat.set_shader_parameter("horizon",kind=="horizon")
		mat.set_meta("outlined",kind in OUTLINED)
		_palette[key] = mat
		_configure(mat)
	node.material_override = _palette[key]

static func quality(value: int) -> void:
	level = clampi(value,0,2)
	for mat: ShaderMaterial in _palette.values():
		_configure(mat)

static func _configure(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("detail", level)
	if level>0 and mat.get_meta("outlined"):
		if not _ink:
			_ink = ShaderMaterial.new()
			_ink.shader = preload("res://assets/shaders/ink.gdshader")
		_ink.set_shader_parameter("width_px",1.58 if level==2 else .92)
		mat.next_pass = _ink
	else:
		mat.next_pass = null
