extends RefCounted

const DEFAULTS := {"volume":0.75, "sensitivity":1.0, "fullscreen":false, "quality":2, "shake":0.55, "fov":78.0}
const LIMITS := {"volume":Vector2(0,1), "sensitivity":Vector2(.3,2), "quality":Vector2(0,2),
	"shake":Vector2(0,1), "fov":Vector2(68,90)}
var values := DEFAULTS.duplicate()
var path := "user://settings.cfg"

# Persist physical key positions so a layout switch doesn't change the controls.
# Mouse buttons use a separate bit above the Godot key and modifier masks.
const MOUSE := 1 << 32
const MODIFIERS := KEY_MASK_ALT | KEY_MASK_SHIFT | KEY_MASK_CTRL
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT:"ЛКМ", MOUSE_BUTTON_RIGHT:"ПКМ", MOUSE_BUTTON_MIDDLE:"СКМ",
	MOUSE_BUTTON_XBUTTON1:"Мышь 4", MOUSE_BUTTON_XBUTTON2:"Мышь 5"}
const ACTIONS := {
	"primary":"Основное орудие", "secondary":"Дополнительное орудие",
	"atgm":"Захват цели / запуск ПТУР", "cancel_atgm":"Сброс захвата ПТУР",
	"flanks":"Бортовые орудия", "auto":"СУО выбранного орудия",
	"mortar_aim":"Миномёт • навести", "mortar_fire":"Миномёт • выстрел", "mortar_cancel":"Миномёт • отмена"}
const DEFAULT_BINDINGS := {
	"primary":MOUSE | MOUSE_BUTTON_LEFT, "secondary":MOUSE | MOUSE_BUTTON_RIGHT,
	"atgm":KEY_R, "cancel_atgm":KEY_MASK_ALT | KEY_R,
	"flanks":MOUSE | MOUSE_BUTTON_MIDDLE, "auto":KEY_T,
	"mortar_aim":KEY_M,"mortar_fire":KEY_ENTER,"mortar_cancel":KEY_X}
const RESERVED := [KEY_ESCAPE,KEY_TAB,KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_E,
	KEY_Q,KEY_F,KEY_C,KEY_V,KEY_1,KEY_2,KEY_3,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F5]
const TRIGGERS := ["primary","secondary","flanks"]
const MODIFIER_KEYS := [KEY_ALT,KEY_SHIFT,KEY_CTRL,KEY_META]
var bindings := DEFAULT_BINDINGS.duplicate()

static func binding_code(event:InputEvent) -> int:
	var code:int
	if event is InputEventKey:
		code=event.physical_keycode if event.physical_keycode else event.keycode
		if code in MODIFIER_KEYS: return 0
	elif event is InputEventMouseButton:
		code=MOUSE | event.button_index
	else:
		return 0
	return code | (event as InputEventWithModifiers).get_modifiers_mask()

func binding_label(action:String) -> String:
	var chord:int=bindings[action]
	var code:=chord & ~MODIFIERS
	var prefix:=""
	if chord & KEY_MASK_CTRL: prefix+="Ctrl+"
	if chord & KEY_MASK_SHIFT: prefix+="Shift+"
	if chord & KEY_MASK_ALT: prefix+="Alt+"
	return prefix+(str(MOUSE_NAMES[code & ~MOUSE]) if code & MOUSE else OS.get_keycode_string(code))

static func conflict(action:String, chord:int, layout:Dictionary) -> String:
	var code:=chord & ~MODIFIERS
	if code & MOUSE:
		if not MOUSE_NAMES.has(code & ~MOUSE): return "Колесо управляет камерой. Выберите кнопку мыши или клавишу."
	elif code<=0 or code>=KEY_UNKNOWN or code in MODIFIER_KEYS or OS.get_keycode_string(code).is_empty():
		return "Выберите клавишу или кнопку мыши. Можно добавить Alt, Ctrl или Shift."
	elif code in RESERVED:
		return "Клавиша уже используется для управления машиной, камерой или боем."
	elif code==KEY_R and action in ["primary","secondary"]:
		return "R управляет СУО на машинах без комбинированного модуля."
	for other:String in layout:
		if action!=other and layout[other]==chord:
			return "Уже назначено для действия «%s». Выберите другую клавишу."%ACTIONS[other]
	return ""

func rebind(action:String, chord:int) -> String:
	var problem:=conflict(action,chord,bindings)
	if problem.is_empty(): bindings[action]=chord
	return problem

func held_weapons(module:bool) -> int:
	var mods:=0
	if Input.is_key_pressed(KEY_ALT): mods|=KEY_MASK_ALT
	if Input.is_key_pressed(KEY_SHIFT): mods|=KEY_MASK_SHIFT
	if Input.is_key_pressed(KEY_CTRL): mods|=KEY_MASK_CTRL
	var firing:=0
	for i in (3 if module else 2):
		var chord:int=bindings[TRIGGERS[i]]
		var code:=chord & ~MODIFIERS
		# Alt+R should not interrupt held fire. A bound modified chord
		# still wins over an unmodified trigger on the same button.
		if (chord & MODIFIERS) != mods:
			if chord!=code or bindings.values().has(code | mods): continue
		var down:=Input.is_mouse_button_pressed(code & ~MOUSE) if code & MOUSE else Input.is_physical_key_pressed(code)
		if down: firing|=1<<i
	return firing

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
	bindings=DEFAULT_BINDINGS.duplicate()
	if cfg.load(path)==OK:
		for key: String in DEFAULTS:
			update(key,cfg.get_value("game",key,DEFAULTS[key]))
		# Validate the complete mapping, including permutations of default buttons.
		var loaded:Dictionary={}
		for action:String in ACTIONS:
			if not cfg.has_section_key("controls",action): continue
			var code:Variant=cfg.get_value("controls",action)
			if not code is int or not conflict(action,code,loaded).is_empty(): return
			loaded[action]=code
		# Older settings may already use M, Enter or X. Keep all saved choices.
		for action:String in ACTIONS:
			if loaded.has(action): continue
			for key in [DEFAULT_BINDINGS[action],KEY_B,KEY_N,KEY_J,KEY_K,KEY_L,KEY_U,KEY_I,KEY_O,KEY_P]:
				if conflict(action,key,loaded).is_empty():
					loaded[action]=key
					break
		bindings=loaded

func save() -> bool:
	var cfg := ConfigFile.new()
	for key: String in values:
		cfg.set_value("game",key,values[key])
	for action:String in bindings:
		cfg.set_value("controls",action,bindings[action])
	if cfg.save(path+".tmp")!=OK:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK
