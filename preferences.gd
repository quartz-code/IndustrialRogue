extends RefCounted

const DEFAULTS := {"volume":0.75, "sensitivity":1.0, "fullscreen":false, "quality":2, "shake":0.55, "fov":78.0}
const LIMITS := {"volume":Vector2(0,1), "sensitivity":Vector2(.3,2), "quality":Vector2(0,2),
	"shake":Vector2(0,1), "fov":Vector2(68,90)}
var values := DEFAULTS.duplicate()
var path := "user://settings.cfg"

func update(key: String, value: Variant) -> void:
	if key=="fullscreen":
		if value is bool:
			values[key] = value
	elif LIMITS.has(key) and (value is float or value is int) and is_finite(value):
		var bound: Vector2 = LIMITS[key]
		values[key] = clampf(value,bound.x,bound.y)
		if key=="quality":
			values[key] = int(values[key])

func restore() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path)==OK:
		for key: String in DEFAULTS:
			update(key,cfg.get_value("game",key,DEFAULTS[key]))

func save() -> bool:
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("game",key,values[key])
	if cfg.save(path+".tmp")!=OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK
