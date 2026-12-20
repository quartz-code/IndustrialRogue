extends "res://tests/smoke.gd"

func _initialize() -> void:
	create_timer(70).timeout.connect(func(): push_error("Fleet drive timeout"); quit(1))
	call_deferred("run")

func check_cabin(index:int) -> void:
	var dash:MeshInstance3D=game.camera.get_node("InstrumentBinnacle").get_child(0)
	var mat:ShaderMaterial=dash.material_override
	var style:=Game.Livery.preset(index)
	check(mat.get_shader_parameter("coat_primary")==Color(style.primary) and mat.get_shader_parameter("design")==Game.Livery.PATTERNS.find(style.pattern),"cockpit scheme %d"%index)

func run() -> void:
	seed(42)
	game=Game.new()
	var p:=game.profile
	p.path="user://fleet-drives-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	p.credits=600
	check(p.buy_car() and p.buy(2) and p.buy(3) and p.buy(7),"two vehicles and equipment")
	check(p.set_style(1,Game.Livery.preset(5)) and p.set_style(2,Game.Livery.preset(3)),"customize both cars")
	game.refresh()
	Action.use(game,7)
	Action.use(game,9)
	Action.store(game)
	Action.use(game,22)
	Action.use(game,9)
	Action.use(game,7)
	Action.use(game,1)
	Action.use(game,3)
	equip_test_driver()
	var before:=p.credits
	leave()
	check(not game.switch_car(2) and p.active==1,"locked in arena")
	check_cabin(5)
	var sys:=game.run.systems
	check(sys.energy==160 and sys.spec.radius==17,"first loadout")
	game.run.use_ability(0,game.actor.position)
	press(KEY_ESCAPE)
	game._physics_process(3.)
	press(KEY_ESCAPE)
	check(game.run.seconds==0 and game.distance==0,"pause and spawn excluded")
	await complete_shift()
	var h:Dictionary=p.cars[1].history.duplicate()
	check(h.outings==1 and h.wins==1 and h.losses==0 and h.kills==h.best_kills and h.kills>0,"individual win")
	check(h.seconds>180 and h.best_time==h.seconds and h.earned==h.kills*3 and h.meters>1000,"time distance record")
	game.finish(true)
	check(p.credits==before+h.earned and p.cars[1].history==h,"no double reward or stats")
	check(game.switch_car(2) and p.current.history.outings==0,"fresh history")
	equip_test_driver()
	Action.use(game,2)
	Action.use(game,4)
	await physics_frame
	game.board()
	check(not game.switch_car(1),"driver lock")
	for i in 120:
		if game.mode==Game.Mode.FIGHT: break
		game.drive(1./60,1,0,false)
	check(game.mode==Game.Mode.FIGHT,"second gate")
	check_cabin(3)
	var other:=game.run.systems
	check(other!=sys and other.energy==100 and other.temperature==20 and other.spec.radius==10 and game.run.hp==175 and game.run.reloads==[0.,0.] and game.run.level==1,"new dynamic state")
	check(game.distance==0,"exclude gate teleport")
	await complete_shift()
	check(p.cars[1].history==h and p.current.history.wins==1 and p.outings==2,"two winning vehicles")
	check(p.cars[1].style==Game.Livery.preset(5) and p.cars[2].style==Game.Livery.preset(3),"both liveries after sorties")
	var reload:=Game.Profile.new()
	reload.path=p.path
	check(reload.restore() and reload.active==2 and reload.cars==p.cars,"saved individual results")
	await physics_frame
	leave()
	game.combat(.2)
	game.finish(false)
	check(p.current.history.losses==1 and p.current.history.outings==2 and p.cars[1].history==h,"individual defeat")
	await create_timer(.3).timeout
	game.queue_free()
	await create_timer(.2).timeout
	quit(1 if failed else 0)
