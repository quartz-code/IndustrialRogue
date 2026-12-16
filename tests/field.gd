extends SceneTree

const Run = preload("res://run.gd")
const Profile = preload("res://profile.gd")
var errors := 0

func _initialize() -> void:
	create_timer(10).timeout.connect(func() -> void: quit(1))
	call_deferred("exercise")

func expect(condition: bool, message: String) -> void:
	if condition:
		print("OK  ",message)
	else:
		errors += 1
		push_error(message)

func exercise() -> void:
	var run := Run.new()
	var player := Node3D.new()
	root.add_child(player)
	root.add_child(run)
	run.setup(Profile.new())
	player.position = run.cases[0].position
	run.field_tick(.1,player)
	expect(is_instance_valid(run.cases[0]),"full hull keeps kit")
	run.damage(45)
	run.field_tick(.1,player)
	run.field_tick(.1,player)
	expect(run.hp==90 and not run.cases[0],"repair once")
	run.safe = 0
	run.use_ability(0,player.position)
	run.damage(25)
	expect(run.hp==90 and not run.use_ability(0,player.position),"protection and cooldown")
	run.spawn(player)
	var bot := run.bots[0]
	var before := bot.position.distance_to(player.position)
	run.use_ability(1,player.position)
	expect(bot.stun>0 and bot.position.distance_to(player.position)>before,"wave")
	run.field_tick(4,player)
	run.damage(10)
	expect(run.hp==80,"protection expires")
	player.position = run.cases[1].position
	run.field_tick(.1,player)
	run.strike(bot,player.position)
	expect(is_equal_approx(run.attack_delay,run.cooldown*.5),"flywheel")
	run.pending = 3
	for id in [6,7,8]:
		run.roll()
		run.offers[0] = id
		run.rarities[0] = 0
		run.choose(0,run.generation)
	expect(run.salvage==2 and run.recovery>0 and run.bonus_xp>0,"passives")
	run.kills = 4
	var waiting := run.reloads[1]
	run.strike(bot,player.position)
	expect(run.hp==82 and run.reloads[1]<waiting,"salvage and recovery")
	player.position = run.cases[2].position
	run.spawn_delay = 10
	run.extra = .8
	for i in 180:
		run.tick(1.0/60,player)
	expect(run.xp==2 and run.drops.is_empty(),"collector and fractional experience")
	run.pending = 1
	run.roll()
	var first := run.offers.duplicate()
	var token := run.generation
	expect(run.reroll() and not run.reroll() and not run.choose(0,token),"one reroll and stale clicks ignored")
	expect(run.offers.all(func(id: int) -> bool: return id not in first),"three replacements")
	run.field_tick(18,player)
	expect(run.reloads==[0.0,0.0] and run.surge==0 and run.suction==0,"timers expire")
	quit(1 if errors else 0)
