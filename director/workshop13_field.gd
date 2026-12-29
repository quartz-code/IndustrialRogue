extends "res://run.gd"
const Kuzma = preload("res://director/kuzma.gd")
var boss := Kuzma.new()
var plant := preload("res://director/foundry.gd").new()
var completed := false
signal evacuation(rig: Kuzma.Rig)

func supplies(_plan: bool, _outings: int) -> void:
	guns.local_hits = true
	max_hp = 180
	hp = max_hp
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
	var hit := boss.damage_at(origin,amount if amount>0 else power)
	if hit>=boss.hp:
		completed = true
		evacuation.emit(boss.rig)
	super.strike(bot,origin,hit)

func use_ability(id: int, origin: Vector3) -> bool:
	if not super.use_ability(id,origin): return false
	if id==1: plant.stop_near(origin)
	return true

func tick(delta: float, player: Node3D) -> void:
	# The guns predict the car's ground speed. Do not feed belt velocity back
	# into the tyre model on the following tick.
	var car := player as CharacterBody3D
	car.velocity += plant.carried
	super.tick(delta,car)
	car.velocity -= plant.carried
