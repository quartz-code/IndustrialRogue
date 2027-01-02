extends RefCounted

const Parts=preload("res://parts.gd")
const Chassis=preload("res://chassis.gd")
const MAX_BYTES:=16*1024*1024

static func write(p) -> bool:
	var inventory:=[]
	for id:int in p.stock: inventory.append([id,p.stock[id]])
	var temp:String=p.path+".tmp"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if not file: return false
	file.store_var({v=p.VERSION,drones=p.drones,hulls=p.hulls,credits=p.credits,outings=p.outings,blueprint=p.blueprint,
		controls=p.controls,automatic=p.automatic,receipts=p.receipts.keys(),globals=p.globals,inventory=inventory,cars=p.cars.values(),active=p.active})
	file.flush()
	var ok:=file.get_error()==OK and file.get_position()<=MAX_BYTES
	file.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(p.path))==OK

static func load_profile(p) -> bool:
	var file:=FileAccess.open(p.path,FileAccess.READ)
	if not file or file.get_length()<4 or file.get_length()>MAX_BYTES: return false
	var data:Variant=file.get_var(false)
	if file.get_position()!=file.get_length(): return false
	file.close()
	if not data is Dictionary or data.get("v") not in [1,2,3,p.VERSION]: return false
	for key in ["credits","outings"]:
		if not data.get(key) is int or data[key]<0: return false
	if not data.get("blueprint") is bool: return false
	if not Chassis.valid_hulls(data.get("hulls",["zenit"])): return false
	p.hulls=data.get("hulls",["zenit"])
	var count:Variant=data.get("drones",1)
	if not count is int or count<1 or count>Parts.DRONE_PRICES.size()+1: return false
	p.drones=count
	p.credits=data.credits
	p.outings=data.outings
	p.blueprint=data.blueprint
	if data.v>=3:
		if not read_fleet(p,data): return false
		var ids:Variant=data.get("receipts",[])
		if not ids is Array or ids.size()>p.outings: return false
		for id in ids:
			if not id is String or id.length()!=32 or not id.is_valid_hex_number() or p.receipts.has(id): return false
			p.receipts[id]=true
	elif not migrate(p,data): return false
	if data.v==4:
		if not data.get("controls") is Dictionary or not data.get("automatic") is Dictionary: return false
		p.controls=data.controls
		p.automatic=data.automatic
	elif data.v>=2:
		for car in p.cars.values():
			if not car.get("mounted") is Dictionary: return false
			for key in Parts.GUNS+Parts.CONTROLS:
				if car.mounted.has(key): return false
				car.mounted[key]=-1
			car.mounted.roof=p.issue(18)
	if not validate(p): return false
	if data.v==p.VERSION: return true
	# Never replace a different backup, including after a manual rollback.
	var original:=ProjectSettings.globalize_path(p.path)
	var digest:=FileAccess.get_sha256(original)
	var backup:=original+".v%d.bak"%data.v
	if FileAccess.file_exists(backup) and FileAccess.get_sha256(backup)!=digest:
		backup+="."+digest
	if not FileAccess.file_exists(backup) and DirAccess.copy_absolute(original,backup)!=OK: return false
	return not digest.is_empty() and FileAccess.get_sha256(backup)==digest and write(p)

static func migrate(p,data:Dictionary) -> bool:
	var v1:bool=data.v==1
	if not data.get("owned") is Array or data.owned.size() not in ([5] if v1 else [9,10]): return false
	for flag in data.owned:
		if not flag is bool: return false
	if not data.owned[0] or not data.owned[1]: return false
	p.globals=[data.owned[3],data.owned[4]]
	for code in Parts.INSTANCES.size():
		var product:int=Parts.spec(code).buy
		if product>=2 and product<data.owned.size() and data.owned[product]: p.issue(code)
	p.current.history.outings=p.outings
	if v1:
		if not data.get("slots") is Array or data.slots.size()!=p.slots.size(): return false
		for i in data.slots.size():
			if not data.slots[i] is int or not p.fit(i,data.slots[i]): return false
	else:
		p.stock.erase(18)
		if data.get("inventory")!=p.inventory() or not data.get("mounted") is Dictionary: return false
		p.current.mounted=data.mounted
		p.current.hood=data.get("hood")
		p.current.removed=data.get("removed",{})
	return true

static func read_fleet(p,data:Dictionary) -> bool:
	if not data.get("globals") is Array or data.globals.size()!=2: return false
	for flag in data.globals:
		if not flag is bool: return false
	p.globals=data.globals
	if not data.get("inventory") is Array or not data.get("cars") is Array or data.cars.is_empty(): return false
	p.stock.clear()
	for pair in data.inventory:
		if not pair is Array or pair.size()!=2 or not pair[0] is int or not pair[1] is int: return false
		if pair[0]<0 or pair[1]<0 or pair[1]>=Parts.INSTANCES.size() or p.stock.has(pair[0]): return false
		if data.v==3 and pair[1]>=18: return false
		if pair[0]<Parts.INSTANCES.size() and pair[0]!=pair[1]: return false
		p.stock[pair[0]]=pair[1]
	p.cars.clear()
	for car in data.cars:
		if not car is Dictionary or not car.get("id") is int or car.id<1 or p.cars.has(car.id): return false
		p.cars[car.id]=car
	var selected:Variant=data.get("active")
	p.active=selected if selected is int and p.cars.has(selected) else p.cars.keys().min()
	return true

static func validate(p) -> bool:
	if p.globals[1] and not p.blueprint: return false
	if p.controls.size()!=p.automatic.size(): return false
	var attached:={}
	for gun in p.controls:
		var chip:Variant=p.controls[gun]
		if not gun is int or not chip is int or not p.owns(gun) or not p.owns(chip): return false
		if p.catalog(gun) not in Parts.GUN_CODES or p.catalog(gun) in Parts.MORTARS or p.catalog(chip)!=22 or attached.has(chip): return false
		if not p.automatic.get(gun) is bool: return false
		attached[chip]=true
	var used:={}
	var minimum:={}
	var total:=0
	for car:Dictionary in p.cars.values():
		if not car.get("model") is String or car.model not in p.hulls: return false
		if not car.get("title") is String or car.title.is_empty() or Chassis.clean_title(car.title)!=car.title: return false
		if not car.get("hood") is bool or not car.get("mounted") is Dictionary or not car.get("removed") is Dictionary: return false
		if not car.get("history") is Dictionary or not car.get("style") is Dictionary: return false
		for key in Chassis.LOG:
			var value:Variant=car.history.get(key)
			if typeof(value)!=typeof(Chassis.LOG[key]) or value<0 or not is_finite(float(value)): return false
		if car.history.wins+car.history.losses>car.history.outings: return false
		total+=car.history.outings
		if not preload("res://livery.gd").valid(car.style): return false
		var model:Dictionary=Chassis.TYPES[car.model]
		if car.mounted.size()!=model.mounts.size(): return false
		for key in car.removed:
			if not model.kit.has(key): return false
		for site:Dictionary in model.mounts.values():
			var base:int=model.kit[site.key]
			if base>=0: minimum[base]=minimum.get(base,0)+1
			var serial:Variant=car.mounted.get(site.key)
			if not serial is int: return false
			if serial!=-1:
				if not p.owns(serial) or used.has(serial) or not Chassis.accepts(site,p.catalog(serial)): return false
				used[serial]=true
			if car.removed.has(site.key):
				var last:Variant=car.removed[site.key]
				if not last is int or not p.owns(last) or not Chassis.accepts(site,p.catalog(last)): return false
		for i in 3:
			if car.mounted[Parts.CONTROLS[i]]!=p.controls.get(car.mounted[Parts.GUNS[i]],-1): return false
	for code:int in p.stock.values():
		if minimum.has(code): minimum[code]-=1
	for remaining:int in minimum.values():
		if remaining>0: return false
	return total==p.outings and p.owns(0) and p.owns(1)
