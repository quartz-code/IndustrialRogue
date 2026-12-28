extends RefCounted

const Parts=preload("res://parts.gd")
const ZENIT := {
	finish={factory=0,zones=["primary","secondary","accent","rims"],marks=[
		[Vector3(-1.352,.803,-.04),-PI/2,.00245],[Vector3(1.352,.803,-.04),PI/2,.00245],
		[Vector3(0,.40,-1.998),PI,.0021]]},
	id="zenit", title="Зенит", maker="Концерн Зенит", price=250,
	description="Универсальная платформа для карьера. Штатный комплект уже установлен.",
	mass=1145., reference_mass=1550., hull=100, radius=10, reach=19., handling=1.,
	mounts=Parts.MOUNTS, kit=Parts.BASE, generator=preload("res://models/vehicle.gd"),
	eye=Vector3(0,1.65,-.48), service=Vector3.ZERO, bounds=Vector3(2.92,2,4.04),
	body_radius=1.28, body_height=1.6, hinge=Parts.HINGE, preview=Vector3(-3.9,2.7,-5.7)
}
const TYPES:={"zenit":ZENIT}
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
