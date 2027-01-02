extends RefCounted

const Parts=preload("res://parts.gd")
const Engineering=preload("res://engineering.gd")
const Chassis=preload("res://chassis.gd")
const Codec=preload("res://profile_codec.gd")
const VERSION:=4
var controls:Dictionary={}
var automatic:Dictionary={}
var path:="user://profile.save"
var blocked:=false
var credits:=0
var drones:=1
var outings:=0
var receipts:Dictionary={}
var blueprint:=false
var globals:=[false,false]
var hulls:Array=["zenit"]
var active:=1
var cars:Dictionary={1:Chassis.create(1)}
# Serial -> catalogue entry. Only the mount maps and hand determine location.
var stock:Dictionary={}
var held:=-1
var buying:=false
var current:Dictionary:
	get: return cars[active]
var chassis:Dictionary:
	get: return Chassis.TYPES[current.model]
var mounts:Dictionary:
	get: return chassis.mounts
var mounted:Dictionary:
	get: return current.mounted
var removed:Dictionary:
	get: return current.removed
var hood_open:bool:
	get: return current.hood
	set(value): current.hood=value
var slots:Array[int]:
	get:
		var ids:Array[int]=[]
		for i in Chassis.sockets(chassis,"aux"):
			ids.append(catalog(at(i)))
		return ids

# Compatibility view for the original ten product flags and combat upgrades.
var owned:Array[bool]:
	get:
		var flags:Array[bool]=[true,true,false,globals[0],globals[1],false,false,false,false,false]
		for code:int in stock.values():
			var product:int=Parts.spec(code).buy
			if product>=0 and product<flags.size(): flags[product]=true
		return flags

func _init() -> void:
	for code in Parts.INSTANCES.size():
		if code==18 or Parts.spec(code).buy<2: stock[code]=code

func catalog(serial:int) -> int:
	return stock.get(serial,serial)

func owns(serial:int) -> bool:
	return stock.has(serial)

func inventory() -> Array[int]:
	var ids:Array[int]=[]
	ids.assign(stock.keys())
	ids.sort()
	return ids

func at(index:int) -> int:
	return mounted[mounts[index].key]

func owner_of(serial:int) -> int:
	if serial<0: return -1
	for car:Dictionary in cars.values():
		if serial in car.mounted.values(): return car.id
	return -1

func shelves() -> Dictionary:
	var used:={}
	for car:Dictionary in cars.values():
		for serial:int in car.mounted.values(): used[serial]=true
	var result:={}
	for serial:int in stock:
		if serial in controls.values() or used.has(serial) or serial==held: continue
		var code:=catalog(serial)
		if not result.has(code): result[code]=[]
		result[code].append(serial)
	return result

func counts(code:int) -> Dictionary:
	var total:=0
	var installed:=0
	var kind:int=Parts.INSTANCES[code]
	for c:int in stock.values():
		if Parts.INSTANCES[c]==kind: total+=1
	for car:Dictionary in cars.values():
		for serial:int in car.mounted.values():
			if serial>=0 and Parts.INSTANCES[catalog(serial)]==kind: installed+=1
	if code==22: installed=controls.size()
	var hand:=int(held>=0 and Parts.INSTANCES[catalog(held)]==kind)
	return {total=total,installed=installed,free=total-installed-hand}

func accessible(index:int) -> bool:
	return mounts.has(index) and (hood_open or (mounts[index].side!="bay" and not (mounts[index].side=="wheel" and mounts[40].has("service_frame"))))

func compatible(index:int, serial:int) -> bool:
	if index in [43,44,45] and (catalog(at(index-3)) not in Parts.GUN_CODES or catalog(at(index-3)) in Parts.MORTARS): return false
	return accessible(index) and owns(serial) and Chassis.accepts(mounts[index],catalog(serial))

func can_fit(index:int, serial:int) -> bool:
	return compatible(index,serial) and at(index)<0 and owner_of(serial)<0 and serial not in controls.values()

func commit_mount(index:int, serial:int, taking:bool) -> bool:
	if not compatible(index,serial): return false
	if taking:
		if held!=-1 or at(index)!=serial: return false
	elif held!=serial or not can_fit(index,serial): return false
	var key:String=mounts[index].key
	var old_links:=controls.duplicate()
	var old_modes:=automatic.duplicate()
	var old_config:=mounted.duplicate()
	if index in [43,44,45]:
		var gun:=at(index-3)
		if taking:
			controls.erase(gun)
			automatic.erase(gun)
		else:
			controls[gun]=serial
			automatic[gun]=false
	elif index in [40,41,42]:
		mounted[mounts[index+3].key]=-1 if taking else controls.get(serial,-1)
	var old_removed:=removed.duplicate()
	if taking: removed[key]=serial
	mounted[key]=-1 if taking else serial
	held=serial if taking else -1
	if save(): return true
	held=-1 if taking else serial
	current.removed=old_removed
	current.mounted=old_config
	controls=old_links
	automatic=old_modes
	return false

func fit(index:int, serial:int) -> bool:
	var aux:=Chassis.sockets(chassis,"aux")
	if index<0 or index>=aux.size() or (serial!=-1 and not can_fit(aux[index],serial)): return false
	mounted[mounts[aux[index]].key]=serial
	return true

func missing() -> PackedStringArray:
	return Chassis.missing(current)

func resolve(config:Dictionary) -> Dictionary:
	var codes:={}
	for key in config: codes[key]=catalog(config[key])
	return codes

func stats(config:Dictionary, model:Dictionary={}) -> Dictionary:
	return Engineering.calculate(resolve(config),owned,chassis if model.is_empty() else model)

func speed() -> float:
	return stats(mounted).speed

func radius() -> int:
	return stats(mounted).radius

func hull() -> int:
	return stats(mounted).hull

func save() -> bool:
	return not blocked and Codec.write(self)

func restore() -> bool:
	if not FileAccess.file_exists(path): return not blocked
	blocked=true
	var candidate:=new()
	candidate.path=path
	if not Codec.load_profile(candidate): return false
	for key in ["hulls","drones","credits","outings","blueprint","globals","active","cars","stock","receipts","controls","automatic"]:
		set(key,candidate.get(key))
	held=-1
	blocked=false
	return true

func issue(code:int) -> int:
	# Leave unclaimed v2 serials available for the first copy of each part.
	var serial:=code if not stock.has(code) else Parts.INSTANCES.size()+stock.size()
	while stock.has(serial): serial+=1
	stock[serial]=code
	return serial

func _pay(price:int,grant:Callable) -> bool:
	if blocked or buying or price<=0 or credits<price: return false
	buying=true
	var old_hulls:=hulls.duplicate()
	var old_stock:=stock.duplicate()
	var old_cars:=cars.duplicate()
	var old_drones:=drones
	var old_globals:=globals.duplicate()
	credits-=price
	grant.call()
	var ok:=save()
	if not ok:
		credits+=price
		hulls=old_hulls
		stock=old_stock
		cars=old_cars
		globals=old_globals
		drones=old_drones
	buying=false
	return ok

func price(id:int) -> int:
	return Parts.drone_cost(drones) if id==Parts.DRONE_PRODUCT else Parts.PRICE[id]

func buy(id:int) -> bool:
	if id==Parts.DRONE_PRODUCT:
		return _pay(price(id),func(): drones+=1)
	if id<2 or id>=Parts.PRICE.size() or (id==4 and not blueprint): return false
	if id in [3,4] and globals[id-3]: return false
	return _pay(Parts.PRICE[id],func():
		if id in [3,4]:
			globals[id-3]=true
			return
		var code:int=Parts.PRODUCTS[id]
		if Parts.spec(code).kind=="wheel":
			var variants:=[]
			for i in Parts.INSTANCES.size():
				if Parts.INSTANCES[i]==Parts.INSTANCES[code]: variants.append(i)
			for i in Chassis.sockets(chassis,"wheel").size(): issue(variants[i%variants.size()])
		else: issue(code))

func hull_error(key:String,install:bool) -> String:
	if blocked or buying or not Chassis.TYPES.has(key): return "Операция недоступна"
	if hood_open or held>=0: return "Закройте капот и верните деталь"
	var model:Dictionary=Chassis.TYPES[key]
	if not install:
		if key in hulls: return "Уже куплен"
		if credits<model.hull_price: return "Не хватает %d кр."%(model.hull_price-credits)
		return ""
	if key not in hulls: return "Сначала купите корпус"
	if key==current.model: return "Уже установлен"
	for idx:int in mounts:
		var site:Dictionary=mounts[idx]
		var serial:int=mounted[site.key]
		if serial<0: continue
		if not model.mounts.has(idx) or model.mounts[idx].key!=site.key or not Chassis.accepts(model.mounts[idx],catalog(serial)):
			return "Сначала снимите деталь • "+site.title
	return ""

func transact_hull(key:String,install:bool) -> bool:
	if not hull_error(key,install).is_empty(): return false
	if not install:
		return _pay(Chassis.TYPES[key].hull_price,func(): hulls.append(key))
	var old:String=current.model
	current.model=key
	if save(): return true
	current.model=old
	return false

func buy_car(model_id:="zenit") -> bool:
	if model_id!="zenit": return false
	var model:Dictionary=Chassis.TYPES[model_id]
	return _pay(model.price,func():
		var id:int=cars.keys().max()+1
		var car:=Chassis.create(id,model)
		for key in car.mounted:
			if car.mounted[key]>=0: car.mounted[key]=issue(car.mounted[key])
		cars[id]=car)

func select_car(id:int) -> bool:
	if buying or not cars.has(id): return false
	var old:=active
	active=id
	if save():
		held=-1
		return true
	active=old
	return false

func set_style(id:int, style:Dictionary) -> bool:
	if not cars.has(id) or not preload("res://livery.gd").valid(style): return false
	var previous:Dictionary=cars[id].style
	cars[id].style=style.duplicate(true)
	if save(): return true
	cars[id].style=previous
	return false

func rename_car(id:int, value:String) -> bool:
	var title:=Chassis.clean_title(value)
	if buying or title.is_empty() or not cars.has(id): return false
	var old:String=cars[id].title
	cars[id].title=title
	if save(): return true
	cars[id].title=old
	return false

func record(win:bool,kills:int,reward:int,duration:float,distance:float) -> void:
	var h:Dictionary=current.history
	h.outings+=1
	h.wins+=int(win)
	h.losses+=int(not win)
	h.kills+=kills
	h.best_kills=maxi(h.best_kills,kills)
	h.seconds+=duration
	h.best_time=maxf(h.best_time,duration)
	h.earned+=reward
	h.meters+=distance
	outings+=1
	credits+=reward

# Receipt, balance and history are committed by the same atomic rename.
func settle(key:String,win:bool,kills:int,amount:int,duration:float,meters:float,plan:bool) -> bool:
	if receipts.has(key): return true
	if blocked or key.length()!=32 or not key.is_valid_hex_number(): return false
	var history:Dictionary=current.history.duplicate()
	var known:=blueprint
	receipts[key]=true
	record(win,kills,amount,duration,meters)
	blueprint=blueprint or plan
	if save(): return true
	receipts.erase(key)
	current.history=history
	blueprint=known
	outings-=1
	credits-=amount
	return false

func fire_modes() -> int:
	var bits:=0
	for i in 3:
		if automatic.get(mounted[Parts.GUNS[i]],false): bits|=1<<i
	return bits

func remember_modes(guns) -> void:
	for i in guns.stations.size():
		var gun:int=mounted[Parts.GUNS[i]]
		if controls.has(gun): automatic[gun]=guns.stations[i].auto
