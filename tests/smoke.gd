extends SceneTree
const Action=preload("res://tests/action.gd")
const Game = preload("res://main.gd")
var game: Game
var failed := false

func _initialize() -> void:
	create_timer(30).timeout.connect(func() -> void: push_error("Timeout"); quit(1))
	call_deferred("run")

func check(ok: bool, title: String) -> void:
	if not ok:
		failed = true
		push_error(title)
	else:
		print("OK  ",title)

func equip_test_driver() -> void:
	var p:=game.profile
	p.credits+=Game.Parts.PRICE[20]
	check(p.buy(20),"test driver controller")
	p.held=p.shelves()[22][0]
	check(p.commit_mount(43,p.held,false),"mount PT controller")
	p.automatic[p.at(40)]=true
	game.refresh()

func run() -> void:
	seed(42)
	game = preload("res://main.tscn").instantiate()
	game.profile.path="user://smoke-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	await physics_frame
	game.actor.position=Vector3(-2.6,0,2)
	game.actor.rotation=Vector3.ZERO
	game.actor.rotation.y = PI/2
	game.camera.rotation.x = -.11
	game.focus()
	check(game.target==0,"stand focus")
	press(KEY_E)
	Action.complete(game)
	Action.use(game,3)
	check(is_equal_approx(game.profile.speed(),22*pow(1550./1595,.35)) and not game.profile.fit(1,0),"fit / no duplicates")
	Action.use(game,3)
	check(game.profile.speed()==16,"detach")
	Action.store(game)
	equip_test_driver()
	Action.use(game,1)
	Action.use(game,4)
	Action.use(game,5)
	game.set_physics_process(false)
	for i in 120:
		if game.mode == Game.Mode.FIGHT: break
		game.drive(1.0/60,1,0,false)
	check(game.mode==Game.Mode.FIGHT and game.profile.radius()==17,"exit through gate")
	game.run.damage(10)
	game.run.damage(10)
	check(game.run.hp==90,"i-frames")
	press(KEY_ESCAPE)
	game.combat(1.0)
	check(game.mode==Game.Mode.PAUSE and game.run.seconds==0,"Esc pause")
	press(KEY_ESCAPE)
	for i in 1800:
		game.combat(1.0/60)
	check(game.mode==Game.Mode.CARDS and game.run.seconds>5 and game.run.seconds<=25,"first level within 25 s")
	var token := game.run.generation
	var options := game.run.offers
	check(options.size()==3 and options[0]!=options[1] and options[1]!=options[2] and options[0]!=options[2],"distinct cards")
	var frozen := game.run.seconds
	game.combat(1)
	check(game.run.seconds==frozen,"paused")
	var id := options[0]
	game.unlock_at=0
	press(KEY_1)
	game.pick(0,token)
	check(game.run.ranks[id]==1 and game.mode==Game.Mode.FIGHT,"one choice")
	game.run.gain(game.run.need*2+2)
	game.combat(.016)
	check(game.run.pending==2,"two levels")
	var old := game.run.generation
	game.unlock_at=0
	game.pick(1,old)
	game.unlock_at=0
	game.pick(1,old)
	check(game.run.pending==1,"reject stale token")
	var card: Button = game.hud.panel.get_child(2)
	card.pressed.emit()
	check(game.mode==Game.Mode.FIGHT,"card button")
	await complete_shift()
	var earned := game.profile.credits
	check(game.mode==Game.Mode.SHOP and earned>=60 and game.profile.outings==1,"victory")
	game.finish(true)
	check(game.profile.credits==earned,"no double reward")
	Action.use(game,6)
	game.purchase(2)
	game.purchase(2)
	check(game.profile.credits==earned-24 and game.profile.owned[2],"single payment")
	game.purchase(3)
	game.resume(Game.Mode.SHOP)
	Action.use(game,2)
	Action.use(game,3)
	check(game.profile.hull()==175,"shield and permanent armor")
	await physics_frame
	leave()
	check(game.run.rerolls==1 and game.run.reloads==[0.0,0.0] and game.run.salvage==0 and game.run.cases.size()==3,"field reset")
	check(game.run.level==1 and game.run.xp==0 and game.run.power==10 and game.run.kills==0 and game.run.bots.is_empty() and game.run.seconds==0,"reset")
	for i in 200:
		game.combat(1.0/60)
	check(not game.profile.buy(4),"blueprint required")
	game.actor.position = game.run.plan.position
	game.combat(.016)
	var before := game.profile.credits
	var reward := game.run.kills*3
	game.run.damage(200)
	game.combat(.01)
	game.finish(false)
	check(game.mode==Game.Mode.SHOP and reward>0 and game.profile.credits==before+reward,"defeat reward")
	check(game.profile.blueprint and game.profile.buy(4),"blueprint and scanner")
	await physics_frame
	leave()
	check(game.run.reach==23 and not game.run.plan,"scanner persisted")
	await complete_shift()
	check(game.mode==Game.Mode.SHOP and game.profile.outings==3,"third sortie")
	var path := game.profile.path
	var balance := game.profile.credits
	game.queue_free()
	await process_frame
	game = preload("res://main.tscn").instantiate()
	game.profile.path=path
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	check(game.profile.credits==balance and game.profile.outings==3 and game.profile.slots==[2,1] and game.profile.owned[3] and game.profile.owned[4],"reload scene and profile")
	leave()
	for i in 45:
		game.run.spawn(game.actor)
	check(game.run.bots.size()==40,"robot limit")
	game.actor.position=Vector3(0,0,-61)
	await physics_frame
	for i in 50:
		game.drive(1.0/60,1,0,false)
	print("wall ",game.actor.position)
	check(game.actor.position.z > -62 and game.actor.position.z < -61,"arena collision")
	game.drive(1.0,0,0,true)
	check(game.speed==0,"braking")
	var bad := FileAccess.open(path,FileAccess.WRITE)
	bad.store_var({"v":99})
	bad.close()
	var invalid := Game.Profile.new()
	invalid.path=path
	check(not invalid.restore() and not invalid.save(),"unknown version protected")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	await process_frame
	# Allow the audio mixer to process pending starts before tearing down the scene.
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.17).timeout
	quit(1 if failed else 0)

func leave() -> void:
	Action.use(game,5)
	for i in 120:
		if game.mode == Game.Mode.FIGHT: break
		game.drive(1.0/60,1,0,false)
	check(game.mode==Game.Mode.FIGHT,"gate")

func complete_shift() -> void:
	# Follow the same circuit regardless of load-dependent speed and steering.
	var corners:=[Vector3(0,0,-23),Vector3(25,0,-24),Vector3(25,0,25),Vector3(-24,0,25),Vector3(-25,0,-22)]
	var waypoint:=0
	var current := game.run
	for step in 11000:
		if game.mode==Game.Mode.SHOP:
			break
		if game.mode==Game.Mode.CARDS:
			game.unlock_at=0
			var idx := current.offers.find(6)
			if idx<0: idx = current.offers.find(0)
			if idx<0: idx = current.offers.find(1)
			game.pick(maxi(idx,0),current.generation)
		if game.actor.position.distance_to(corners[waypoint])<10:
			waypoint=(waypoint+1)%corners.size()
		var local:=game.actor.to_local(corners[waypoint])
		var steer:=clampf(atan2(-local.x,-local.z)*2.,-1.,1.)
		game.drive(1.0/60,.77 if absf(steer)>.62 else 1.,steer,false)
		if current.bots.size()>4:
			press(KEY_F)
		if current.safe>0.5 or current.threat_range<3.:
			press(KEY_Q)
		game.combat(1.0/60)
		if step%600==0:
			await physics_frame
	print("time ",current.seconds," kills ",current.kills," HP ",current.hp," bonuses ",current.ranks)
	check(game.mode==Game.Mode.FIGHT and current.seconds>180 and current.hp>0,"no time limit")
	if game.mode==Game.Mode.FIGHT:
		press(KEY_ESCAPE)
		game.evacuate()
	check(game.mode==Game.Mode.SHOP,"voluntary extraction")

func press(key: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	game._unhandled_input(event)
