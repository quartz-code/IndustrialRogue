extends RefCounted

const Parts = preload("res://parts.gd")
var slots: Array[int] = [-1, -1]
var owned: Array[bool] = [true, true, false, false, false]
var blueprint := false
var credits := 0
var outings := 0

func fit(index: int, part: int) -> bool:
	if index not in [0, 1] or part not in [-1, 0, 1, 2]:
		return false
	if part >= 0 and (not owned[part] or slots.has(part) or slots[index] != -1):
		return false
	slots[index] = part
	return true

func speed() -> int:
	return 22 if slots.has(0) else 16

func radius() -> int:
	return 17 if slots.has(1) else 10

func hull() -> int:
	return 100 + (50 if slots.has(2) else 0) + (25 if owned[3] else 0)

const VERSION := 1
var path := "user://profile.save"
var blocked := false

func save() -> bool:
	if blocked:
		return false
	var temp := path+".tmp"
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if not file:
		return false
	file.store_var({"v":VERSION,"slots":slots,"owned":owned,"credits":credits,"outings":outings,"blueprint":blueprint})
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
	if not data is Dictionary or data.get("v")!=VERSION:
		return false
	for key: String in ["credits","outings"]:
		if not data.get(key) is int or data[key]<0:
			return false
	if not data.get("slots") is Array or data.slots.size()!=2:
		return false
	if not data.get("owned") is Array or data.owned.size()!=5:
		return false
	for item: Variant in data.owned:
		if not item is bool:
			return false
	if not data.get("blueprint") is bool or (data.owned[4] and not data.blueprint):
		return false
	if not data.owned[0] or not data.owned[1]:
		return false
	for part: Variant in data.slots:
		if not part is int or part not in [-1,0,1,2] or (part>=0 and not data.owned[part]):
			return false
	if data.slots[0]>=0 and data.slots[0]==data.slots[1]:
		return false
	slots.assign(data.slots)
	owned.assign(data.owned)
	blueprint = data.blueprint
	credits = data.credits
	outings = data.outings
	blocked = false
	return true

func buy(id: int) -> bool:
	if id not in [2,3,4] or (id==4 and not blueprint) or owned[id] or credits<Parts.PRICE[id]:
		return false
	credits -= Parts.PRICE[id]
	owned[id] = true
	if save():
		return true
	credits += Parts.PRICE[id]
	owned[id] = false
	return false
