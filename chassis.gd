extends RefCounted

const Parts=preload("res://parts.gd")
const ZENIT := {
	finish={factory=0,zones=["primary","secondary","accent","rims"],marks=[
		[Vector3(-1.352,.803,-.04),-PI/2,.00245],[Vector3(1.352,.803,-.04),PI/2,.00245],
		[Vector3(0,.40,-1.998),PI,.0021]]},
	id="zenit", title="Зенит", maker="Концерн Зенит", price=250, hull_price=0,
	category="Универсальная платформа",feature="Стартовый корпус",
	description="Универсальная платформа для карьера. Штатный комплект уже установлен.",
	mass=1145., reference_mass=1550., hull=100, radius=10, reach=19., handling=1.,
	mounts=Parts.MOUNTS, kit=Parts.BASE, generator=preload("res://models/vehicle.gd"),
	eye=Vector3(0,1.65,-.48), service=Vector3.ZERO, bounds=Vector3(2.92,2,4.04),
	body_radius=1.28, body_height=1.6, hinge=Parts.HINGE, preview=Vector3(-3.9,2.7,-5.7)
}
const Hull=preload("res://models/hull.gd")
static var TYPES:Dictionary=_models()

static func _models() -> Dictionary:
	var models:={"zenit":ZENIT}
	var configs:=[
		{id="ba07",title="БА-07",maker="ЗУБР",hull_price=320,mass=1400.,reference_mass=1550.,hull=145,handling=.93,
			category="Бронеавтомобиль",feature="усиленная защита",asset=preload("res://models/hulls/ba07.glb"),
			factor=.84,bounds=Vector3(2.54,2.11,4.83),roof=Vector3(0,2.16,-.08),axle=1.43,
			flank=Vector3(1.31,1.42,.19),rear=Vector3(.46,2.11,1.57),eye=Vector3(0,1.64,-.6)},
		{id="br04",title="БР-04",maker="ВОЛК",hull_price=410,mass=1100.,reference_mass=1800.,hull=115,handling=1.18,
			category="Разведчик",feature="быстрый разгон и поворот",asset=preload("res://models/hulls/br04.glb"),
			factor=.77,bounds=Vector3(2.1,1.78,5.02),roof=Vector3(0,1.8,-.146),axle=1.35,
			flank=Vector3(1.23,1.33,.23),rear=Vector3(.46,1.68,1.54),eye=Vector3(0,1.45,-1.17)},
		{id="gk06",title="ГК-06",maker="ВОЛК",hull_price=560,mass=1950.,reference_mass=1580.,hull=210,handling=.78,
			category="Гусеничная платформа",feature="запас прочности",asset=preload("res://models/hulls/gk06.glb"),
			factor=.73,bounds=Vector3(2.52,1.48,5.41),roof=Vector3(0,1.49,-.1),axle=1.68,
			flank=Vector3(1.5,1.2,.34),rear=Vector3(.54,1.45,1.72),eye=Vector3(0,1.31,-1.17)}]
	for cfg:Dictionary in configs:
		var model:=ZENIT.merged(cfg,true)
		model.description=cfg.category+" • "+cfg.feature
		var sites:=Parts.MOUNTS.duplicate(true)
		sites[40].pos=cfg.roof
		sites[40].service_frame=true
		for i in 2:
			var side:=Vector3(-1 if i==0 else 1,1,1)
			sites[41+i].pos=cfg.flank*side
			sites[3+i].pos=cfg.rear*side
			sites[12+i].pos.z=-cfg.axle
			sites[14+i].pos.z=cfg.axle
		for i in 3:
			sites[43+i].pos=sites[40+i].pos+Vector3(0,.4,.09)
		sites[11].pos=Vector3(0,.79,cfg.bounds.z*.5-.12)
		model.mounts=sites
		model.finish=ZENIT.finish.merged({marks=[]},true)
		model.body_radius=cfg.bounds.x*.5+.15
		model.body_height=cfg.bounds.y
		model.generator=Hull.new(cfg.asset,cfg.factor,sites)
		models[cfg.id]=model
	return models

static func driving_hitbox(hit:CollisionShape3D,model:Dictionary) -> void:
	if model.id=="zenit":
		var drum:=CylinderShape3D.new()
		drum.radius=model.body_radius
		drum.height=model.body_height
		hit.shape=drum
	else:
		var box:=BoxShape3D.new()
		box.size=model.bounds
		hit.shape=box
	hit.position.y=model.body_height*.5+.02

static func valid_hulls(ids:Variant) -> bool:
	if not ids is Array or ids.size()>TYPES.size() or "zenit" not in ids: return false
	for id in ids:
		if not id is String or not TYPES.has(id) or ids.count(id)!=1: return false
	return true
const LOG:={outings=0,wins=0,losses=0,kills=0,best_kills=0,seconds=0.,best_time=0.,earned=0,meters=0.}
const STYLE:={primary="",secondary="",accent="",rims="",pattern="",decals=[],plate=""}

static func create(id:int, model:Dictionary=ZENIT) -> Dictionary:
	return {id=id,model=model.id,title="%s №%d"%[model.title,id],mounted=model.kit.duplicate(),
		removed={},hood=false,history=LOG.duplicate(),style=STYLE.duplicate(true)}

static func sockets(model:Dictionary, kind:String) -> Array[int]:
	var result:Array[int]=[]
	for index:int in model.mounts:
		if model.mounts[index].kind==kind: result.append(index)
	return result

static func accepts(site:Dictionary, catalog:int) -> bool:
	return Parts.spec(catalog).kind==site.kind and (not site.has("allowed") or catalog in site.allowed)

static func missing(car:Dictionary) -> PackedStringArray:
	var result:=PackedStringArray()
	for site:Dictionary in TYPES[car.model].mounts.values():
		if site.required and car.mounted[site.key]<0: result.append(site.title)
	if car.mounted.has("roof") and car.mounted.roof<0 and car.mounted.port<0 and car.mounted.starboard<0:
		result.append("Установите хотя бы одно оружие")
	if car.hood: result.append("Закройте капот")
	return result

# Workshop and garage show one actionable step. The build view lists all issues.
static func next_task(car:Dictionary) -> String:
	var pending:=missing(car)
	if pending.is_empty(): return ""
	var first:=pending[0]
	if first.begins_with("Закройте") or first.begins_with("Установите"): return first
	return "Установите "+first.to_lower()

static func clean_title(value:String) -> String:
	var result:=""
	for c in value:
		var n:=c.unicode_at(0)
		if n>=32 and (n<127 or n>=160) and not (n>=0x200b and n<=0x200f) and not (n>=0x2028 and n<=0x202e) and not (n>=0x2060 and n<=0x206f) and n!=0xfeff:
			result+=c
	return result.strip_edges().left(24).strip_edges()
