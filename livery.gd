extends RefCounted

const CHANNELS := ["primary","secondary","accent","rims"]
const PATTERNS := ["plain","line","twin","hazard","vector","camo"]
const LABELS := ["Чистый кузов","Продольная","Двойная","Разметка","Концерн","Камуфляж"]
const NAMES := ["Заводской","Графит","Полярный","Аварийный","Гарнизон","Кобальт","Пустынный","Прототип"]
const PRESETS := [
	["efa22c","dc7624","f4e7c5","efa22c","plain","07"],
	["424a56","20232d","ff4236","a4acb5","line","13"],
	["e2eef2","789eaf","2b7cba","52637b","twin","02"],
	["ffcc19","f59319","21232b","383940","hazard","42"],
	["697655","373f3d","c5b485","737756","camo","61"],
	["2054bf","172f68","f3f6ea","e0e7f3","vector","24"],
	["dcb47a","a54e34","523430","723d2d","camo","85"],
	["d7ded6","333744","ee2757","44eccc","vector","00"]
]

static func preset(index:int) -> Dictionary:
	var row:Array=PRESETS[index]
	return {primary=row[0],secondary=row[1],accent=row[2],rims=row[3],pattern=row[4],plate=row[5],decals=[]}

static func valid(data:Dictionary) -> bool:
	for key in CHANNELS:
		var value:Variant=data.get(key)
		if not value is String: return false
		if value!="" and (value.length()!=6 or not value.is_valid_hex_number(false)): return false
	if data.get("pattern")!="" and data.get("pattern") not in PATTERNS: return false
	var plate:Variant=data.get("plate")
	if not plate is String or not data.get("decals") is Array: return false
	for item in data.decals:
		if not item is String: return false
	return plate=="" or (plate.length()==2 and plate[0] in "0123456789" and plate[1] in "0123456789")

static func resolved(data:Dictionary, model:Dictionary) -> Dictionary:
	var out:=preset(model.finish.factory)
	for key in CHANNELS+["pattern"]:
		if data[key]!="": out[key]=data[key]
	if data.primary!="" or data.plate!="": out.plate=data.plate
	out.decals=data.decals.duplicate()
	return out

static func uniforms(mat:ShaderMaterial, style:Dictionary) -> void:
	for key in CHANNELS:
		mat.set_shader_parameter("coat_"+key,Color(style[key]))
	mat.set_shader_parameter("design",PATTERNS.find(style.pattern))

static func apply(root:Node3D, model:Dictionary, data:Dictionary) -> void:
	var style:=resolved(data,model)
	var seen:={}
	for node in root.find_children("*","MeshInstance3D",true,false):
		var mat:Material=node.material_override
		if mat is ShaderMaterial and mat.has_meta("local_coat") and not seen.has(mat):
			uniforms(mat,style)
			seen[mat]=true
	for label in root.find_children("FleetMark*","Label3D",true,false):
		label.text="ЗН  /  "+style.plate
		label.visible=style.plate!=""

static func markings(art,root:Node3D,model:Dictionary) -> void:
	for i in model.finish.marks.size():
		var mark:Array=model.finish.marks[i]
		var label:Label3D=art.sign3(root,mark[0],"",Color("fff1cf"),mark[2])
		label.name="FleetMark%d"%i
		label.rotation.y=mark[1]
		label.outline_size=9
