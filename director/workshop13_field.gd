extends "res://run.gd"
const Kuzma = preload("res://director/kuzma.gd")
var boss := Kuzma.new()
var plant := preload("res://director/foundry.gd").new()
const Shop = preload("res://director/press_shop.gd")
var shop := Shop.new()
var completed := false
signal evacuation(rig: Kuzma.Rig)

func supplies(_plan: bool, _outings: int) -> void:
	guns.local_hits = true
	max_hp = 180
	hp = max_hp
	shop.hit.connect(_machinery_hit)
	boss.crash.connect(func(p: Vector3,_radius: float):
		plant.strike(p)
		shop.shell(p))
	# A live torch can overdrive a belt or trip a press under its contact.
	boss.cut.contact.connect(func(_a: Vector3,b: Vector3,_index: int):
		plant.strike(b)
		shop.shell(b))
	add_child(boss)
	boss.position = Vector3(0,Kuzma.FLOOR,-9)
	boss.deploy(art,3,1)
	boss.markers.harm.connect(damage)
	spawned = 1
	bots.append(boss)

func waves(dt: float,_point: Node3D,_intensity:=1.,_scale:=1.,_players:=1) -> bool:
	seconds += dt
	return false

func strike(bot: Bot, origin: Vector3, amount := -1) -> void:
	if completed or bot!=boss: return
	_apply_hit(origin,boss.damage_at(origin,amount if amount>0 else power))

func _machinery_hit(index: int, centre: Vector3, on_player: bool, on_boss: bool) -> void:
	if completed or hp<=0: return
	if index==Shop.CRANE:
		plant.halted[0] = maxf(3.,plant.halted[0])
		plant.surge[0] = 0.
		for part in plant.cargo:
			if part.lane==0 and shop.covers(index,part.point()): part.taken = true
	if on_player: damage(Shop.DRIVER[index],centre+Vector3.UP)
	if on_boss and hp>0:
		boss.crush()
		_apply_hit(centre,Shop.DAMAGE[index])

func _apply_hit(origin: Vector3, hit: int) -> void:
	if hit>=boss.hp:
		completed = true
		evacuation.emit(boss.rig)
	super.strike(boss,origin,hit)

func tick(delta: float, player: Node3D) -> void:
	# The guns predict the car's ground speed. Do not feed belt velocity back
	# into the tyre model on the following tick.
	var car := player as CharacterBody3D
	car.velocity += plant.carried
	var before := guns.shots
	super.tick(delta,car)
	car.velocity -= plant.carried
	if not completed and hp>0:
		if guns.shots>before: boss.gunshot(car.position)
		shop.advance(delta,car.position,boss.position,boss.stage!=3 or plant.restored())
