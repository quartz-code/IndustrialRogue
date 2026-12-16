extends RefCounted

const Parts = preload("res://parts.gd")
var removed:Dictionary={}
var mounted := Parts.BASE.duplicate()
var slots: Array[int]:
	get:
		return [mounted.aux_l,mounted.aux_r]
var owned: Array[bool] = [true,true,false,false,false,false,false,false,false]
var hood_open := false
var blueprint := false
var credits := 0
var outings := 0

func owns(serial:int) -> bool:
	if serial<0 or serial>=Parts.INSTANCES.size():
		return false
	var product:int = Parts.spec(serial).buy
	return product<0 or owned[product]

func inventory() -> Array[int]:
	var ids:Array[int] = []
	for id in Parts.INSTANCES.size():
		if owns(id):
			ids.append(id)
	return ids

func at(index:int) -> int:
	return mounted[Parts.MOUNTS[index].key]

func accessible(index:int) -> bool:
	return Parts.MOUNTS.has(index) and (Parts.MOUNTS[index].side!="bay" or hood_open)

func compatible(index:int, serial:int) -> bool:
	return accessible(index) and owns(serial) and Parts.spec(serial).kind==Parts.MOUNTS[index].kind

func can_fit(index:int, serial:int) -> bool:
	return compatible(index,serial) and at(index)<0 and serial not in mounted.values()

# Only the final stage of an operation can change the persisted assignment.
func commit_mount(index:int, serial:int, taking:bool) -> bool:
	if not accessible(index) or not owns(serial):
		return false
	if taking and at(index)!=serial or not taking and not can_fit(index,serial):
		return false
	var previous:=at(index)
	var key:String=Parts.MOUNTS[index].key
	var old_removed:=removed.duplicate()
	if taking: removed[key]=serial
	mounted[key]=-1 if taking else serial
	if save():
		return true
	removed=old_removed
	mounted[key]=previous
	return false

func fit(index:int, serial:int) -> bool:
	if index not in [0,1] or (serial!=-1 and not can_fit(index+3,serial)):
		return false
	mounted[Parts.MOUNTS[index+3].key]=serial
	return true

func missing() -> PackedStringArray:
	var result := PackedStringArray()
	for mount:Dictionary in Parts.MOUNTS.values():
		if mount.required and mounted[mount.key]<0:
			result.append(mount.title)
	if hood_open:
		result.append("Закройте капот")
	return result

func stats(config:Dictionary) -> Dictionary:
	var ids := config.values()
	var turbine := 0 in ids
	var grip := 0
	for serial:int in ids:
		if serial>=0 and Parts.spec(serial).kind=="wheel":
			grip += int(Parts.spec(serial).grip)
	var battery:float = Parts.spec(config.battery).factor if config.battery>=0 else 0.
	return {
		speed=Parts.spec(config.engine).speed+(6 if turbine else 0) if config.engine>=0 else 0,
		accel=Parts.spec(config.engine).accel+(3 if turbine else 0) if config.engine>=0 else 0,
		grip=grip, radius=17 if 1 in ids else 10,
		hull=100+(50 if 2 in ids else 0)+(25 if owned[3] else 0)+(Parts.spec(config.panel).hp if config.panel>=0 else 0),
		shield=17*battery,wave=12*battery,
		interval=Parts.spec(config.radiator).interval if config.radiator>=0 else 0.}

func speed() -> int:
	return stats(mounted).speed

func radius() -> int:
	return stats(mounted).radius

func hull() -> int:
	return stats(mounted).hull

const VERSION := 2
var path := "user://profile.save"
var blocked := false

func save() -> bool:
	if blocked:
		return false
	var temp := path+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		return false
	file.store_var({"v":VERSION,"mounted":mounted,"removed":removed,"inventory":inventory(),"hood":hood_open,"owned":owned,"credits":credits,"outings":outings,"blueprint":blueprint})
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))==OK

func restore() -> bool:
	if not FileAccess.file_exists(path):
		return true
	blocked = true
	var file := FileAccess.open(path,FileAccess.READ)
	if not file or file.get_length()<4 or file.get_length()>4096:
		return false
	var data: Variant = file.get_var(false)
	if not data is Dictionary or data.get("v") not in [1,VERSION]:
		return false
	for key: String in ["credits","outings"]:
		if not data.get(key) is int or data[key]<0:
			return false
	var legacy:bool = data.v==1
	if not data.get("owned") is Array or data.owned.size()!=(5 if legacy else Parts.PRICE.size()):
		return false
	for item: Variant in data.owned:
		if not item is bool:
			return false
	if not data.get("blueprint") is bool or (data.owned[4] and not data.blueprint):
		return false
	if not data.owned[0] or not data.owned[1]:
		return false
	var candidate := new()
	for i in data.owned.size():
		candidate.owned[i] = data.owned[i]
	if legacy:
		if not data.get("slots") is Array or data.slots.size()!=2:
			return false
		for i in 2:
			if not data.slots[i] is int or not candidate.fit(i,data.slots[i]):
				return false
	else:
		if not data.get("mounted") is Dictionary or data.mounted.size()!=Parts.MOUNTS.size():
			return false
		if not data.get("hood") is bool or data.get("inventory")!=candidate.inventory():
			return false
		var seen := []
		for site:Dictionary in Parts.MOUNTS.values():
			var serial:Variant = data.mounted.get(site.key)
			if not serial is int:
				return false
			if serial!=-1:
				if not candidate.owns(serial) or serial in seen or Parts.spec(serial).kind!=site.kind:
					return false
				seen.append(serial)
			candidate.mounted[site.key]=serial
		candidate.hood_open=data.hood
		# Optional comparison history. Old v2 profiles have no such field.
		if data.get("removed") is Dictionary:
			for site:Dictionary in Parts.MOUNTS.values():
				var last:Variant=data.removed.get(site.key)
				if last is int and candidate.owns(last) and Parts.spec(last).kind==site.kind:
					candidate.removed[site.key]=last
	removed=candidate.removed
	owned=candidate.owned
	mounted=candidate.mounted
	hood_open=candidate.hood_open
	blueprint = data.blueprint
	credits = data.credits
	outings = data.outings
	blocked = false
	return true

func buy(id: int) -> bool:
	if id<2 or id>=owned.size() or (id==4 and not blueprint) or owned[id] or credits<Parts.PRICE[id]:
		return false
	credits -= Parts.PRICE[id]
	owned[id] = true
	if save():
		return true
	credits += Parts.PRICE[id]
	owned[id] = false
	return false
