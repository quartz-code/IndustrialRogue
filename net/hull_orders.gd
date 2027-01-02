extends RefCounted
## Private session mirror. The local profile remains the only persistent store.
const Spec=preload("res://net/spec.gd")
var accounts:Dictionary={}

func register(id:int,car:Dictionary,credits:int,owned:Array,fleet:Dictionary) -> bool:
	if accounts.has(id) or credits<0 or not Spec.Chassis.valid_hulls(owned): return false
	if fleet.get(car.id)!=car.model: return false
	for key in fleet:
		if not key is int or key<1 or fleet[key] not in owned: return false
	accounts[id]={balance=credits,drones=car.drones,hulls=owned.duplicate(),installed=fleet.duplicate(),order={},serial=0}
	return true

func reserve(id:int,member:Dictionary,serial:int,car_id:int,key:String,install:bool,balance:int) -> int:
	if not accounts.has(id) or (key!="drone" and not Spec.Chassis.TYPES.has(key)): return -1
	var a:Dictionary=accounts[id]
	var car:Dictionary=member.car
	if not a.order.is_empty() or serial<=a.serial or balance<0 or balance>a.balance: return -1
	if member.ready or member.busy or car.cabin or car.hood or car.held>=0 or car.id!=car_id: return -1
	if absf(member.pos.x)>7 or absf(member.pos.z)>7: return -1
	if key=="drone":
		var price:=Spec.Parts.drone_cost(a.drones)
		if install or price<=0 or price>balance or car.drones!=a.drones: return -1
		a.serial=serial
		a.balance=balance
		a.order={key=key,cost=price}
		return balance-price
	if install!=(key in a.hulls) or key==car.model: return -1
	if install and not Spec.valid(car.merged({model=key},true)): return -1
	var cost:int=0 if install else Spec.Chassis.TYPES[key].hull_price
	if cost>balance: return -1
	a.serial=serial
	# Other shop purchases can only lower the last known balance.
	a.balance=balance
	a.order={key=key,install=install,car=car_id,cost=cost}
	return balance-cost

func finish(id:int,serial:int,saved:bool) -> void:
	if not accounts.has(id): return
	var a:Dictionary=accounts[id]
	if a.serial!=serial or a.order.is_empty(): return
	var order:Dictionary=a.order
	a.order={}
	if not saved: return
	if order.key=="drone":
		a.drones+=1
		a.balance-=order.cost
	elif order.install: a.installed[order.car]=order.key
	else:
		a.balance-=order.cost
		a.hulls.append(order.key)

func permits(id:int,old:Dictionary,car:Dictionary,pos:Vector3) -> bool:
	if accounts.has(id):
		var a:Dictionary=accounts[id]
		if not a.order.is_empty() or a.installed.get(car.id,"zenit")!=car.model: return false
		if car.drones!=a.drones: return false
		if old.drones!=car.drones: old=old.merged({drones=a.drones},true)
		if old.id==car.id and old.model!=car.model:
			return not old.cabin and not old.hood and old.held<0 and car==old.merged({model=car.model},true)
	elif car.model!=old.model: return false
	return Spec.transition(old,car,pos)
