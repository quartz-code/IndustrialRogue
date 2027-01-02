extends RefCounted

const Parts=preload("res://parts.gd")
const Chassis=preload("res://chassis.gd")
const Coat=preload("res://livery.gd")
const BAYS:=[Vector3.ZERO,Vector3(14,0,0),Vector3(0,0,14),Vector3(14,0,14)]
const COLORS:=[Color("ffb838"),Color("45eee0"),Color("ff7982"),Color("b597ff")]

static func title(value:Variant,limit:int=24) -> bool:
	return value is String and value.length()>=1 and value.length()<=limit and Chassis.clean_title(value)==value

static func snapshot(p,cabin:=false) -> Dictionary:
	var car:Dictionary=p.current
	var style:=Coat.resolved(car.style,p.chassis)
	style.decals=[]
	return {drones=p.drones,linked=p.controls.has(p.held),modes=p.fire_modes(),perks=p.globals.duplicate(),id=car.id,model=car.model,title=car.title,style=style,hood=car.hood,
		mounted=p.resolve(car.mounted),held=p.catalog(p.held) if p.held>=0 else -1,cabin=cabin}

static func code(v:Variant) -> bool:
	return v is int and v>=-1 and v<Parts.INSTANCES.size()

static func valid(c:Variant) -> bool:
	if not c is Dictionary or c.size()!=12: return false
	if not c.get("drones") is int or c.drones<1 or c.drones>Parts.DRONE_PRICES.size()+1: return false
	if not c.get("linked") is bool or not c.get("modes") is int or c.modes<0 or c.modes>7 or not c.get("id") is int or c.id<=0 or c.id>2147483647: return false
	if not c.get("perks") is Array or c.perks.size()!=2 or not c.perks[0] is bool or not c.perks[1] is bool: return false
	if not c.get("model") is String or not Chassis.TYPES.has(c.model) or not title(c.get("title")): return false
	if not c.get("hood") is bool or not c.get("cabin") is bool or not code(c.get("held")): return false
	if c.linked and (c.held not in Parts.GUN_CODES or c.held in Parts.MORTARS): return false
	if not c.get("style") is Dictionary or c.style.size()!=7 or not c.style.get("decals") is Array or not c.style.decals.is_empty(): return false
	if not c.style.get("pattern") is String or c.style.pattern not in Coat.PATTERNS: return false
	for k in Coat.CHANNELS:
		if not c.style.get(k) is String or c.style[k].length()!=6: return false
	if not Coat.valid(c.style): return false
	var model:Dictionary=Chassis.TYPES[c.model]
	if not c.get("mounted") is Dictionary or c.mounted.size()!=model.mounts.size(): return false
	for site:Dictionary in model.mounts.values():
		var part:Variant=c.mounted.get(site.key)
		if not code(part) or (part>=0 and not Chassis.accepts(site,part)): return false
	for i in 3:
		if c.modes&(1<<i) and c.mounted[Parts.CONTROLS[i]]<0: return false
		if c.mounted[Parts.CONTROLS[i]]>=0:
			var code_id:int=c.mounted[Parts.GUNS[i]]
			if code_id not in Parts.GUN_CODES or code_id in Parts.MORTARS: return false
	return not c.cabin or available(c)

static func available(c:Dictionary) -> bool:
	return c.held<0 and Chassis.missing(c).is_empty()

static func transition(old:Dictionary,c:Dictionary,pos:Vector3) -> bool:
	if c.drones!=old.drones: return false
	if old.cabin: return c==old or c==old.merged({cabin=false},true)
	if c!=old and (absf(pos.x)>7 or absf(pos.z)>7) and not (old.held>=0 and c.held<0 and old.mounted==c.mounted): return false
	if c.id!=old.id: return old.held<0 and c.held<0 and not c.cabin
	if c.model!=old.model: return false
	if c.cabin: return c==old.merged({cabin=true},true)
	if c.hood!=old.hood and (c.held!=old.held or c.mounted!=old.mounted): return false
	var changes:=0
	for site:Dictionary in Chassis.TYPES[c.model].mounts.values():
		var a:int=old.mounted[site.key]
		var b:int=c.mounted[site.key]
		if a==b: continue
		if site.kind=="control":
			var key:String=site.key.trim_suffix("_ai")
			if old.mounted[key]!=c.mounted[key]: continue
		if site.kind=="gun":
			if a<0 and old.linked!=(c.mounted[site.key+"_ai"]==22): return false
			if b<0 and c.linked!=(old.mounted[site.key+"_ai"]==22): return false
		changes+=1
		if changes>1 or c.hood!=old.hood or c.cabin or (site.side=="bay" and not c.hood): return false
		if not ((a<0 and old.held==b and c.held<0) or (b<0 and old.held<0 and c.held==a)): return false
	if changes==0 and old.held!=c.held and old.held>=0 and c.held>=0: return false
	return true

static func pose_ok(pos:Vector3,look:Vector2,velocity:Vector3,slot:int) -> bool:
	var p:Vector3=pos+BAYS[slot]
	return pos.is_finite() and look.is_finite() and velocity.is_finite() and absf(look.x)<=3.15 and absf(look.y)<=1.41 and velocity.length()<6 and absf(p.x-7)<=14 and absf(p.z-7)<=14 and absf(p.y)<.5
