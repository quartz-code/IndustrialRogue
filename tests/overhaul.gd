extends SceneTree
const Action=preload("res://tests/action.gd")

const Game = preload("res://main.gd")
const Run = preload("res://run.gd")
const Handling = preload("res://handling.gd")
const Profile = preload("res://profile.gd")
const DT := 1.0/60
var errors := 0

func _initialize() -> void:
	create_timer(60).timeout.connect(func() -> void: push_error("QA timeout"); quit(1))
	call_deferred("verify")

func expect(condition: bool, label: String) -> void:
	if condition:
		print("OK  ",label)
	else:
		errors += 1
		push_error(label)

func verify() -> void:
	seed(2048)
	var game: Game = preload("res://main.tscn").instantiate()
	game.profile.path = "user://overhaul-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	engineering(game)
	game.board()
	game.launch()
	await physics_frame
	handling(game)
	await stress(game)
	progression()
	await process_frame
	# Allow the audio mixer to process pending starts before tearing down the scene.
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.17).timeout
	quit(1 if errors else 0)

func engineering(game: Game) -> void:
	var profile := game.profile
	expect(not profile.fit(0,2),"locked equipment cannot be fitted")
	expect(not profile.buy(2) and profile.credits==0,"insufficient funds")
	var loadouts: Array[Array] = [[0,1],[1,0],[0,2],[2,0],[1,2],[2,1]]
	profile.credits = 24
	expect(profile.buy(2),"physical shield purchased")
	var valid := true
	for pair in loadouts:
		for i in 2:
			Action.use(game,pair[i])
			valid = valid and game.held==pair[i]
			Action.use(game,3+i)
			valid = valid and game.held==-1
		valid = valid and profile.slots==pair and not profile.fit(1,pair[0])
		var mass:float=1550+[45,35,80][pair[0]]+[45,35,80][pair[1]]
		valid = valid and is_equal_approx(profile.speed(),(22 if 0 in pair else 16)*pow(1550./mass,.35))
		valid = valid and profile.radius()==(17 if 1 in pair else 10)
		valid = valid and profile.hull()==(150 if 2 in pair else 100)
		for i in 2:
			Action.use(game,3+i)
			Action.store(game)
		valid = valid and profile.slots==[-1,-1]
	expect(valid,"all 6 assembly permutations and parameters")
	Action.use(game,0)
	Action.use(game,0)
	expect(game.held==-1 and profile.slots==[-1,-1],"return to stand")
	Action.use(game,1)
	Action.use(game,4)

func handling(game: Game) -> void:
	var body := game.actor
	var controller := Handling.new()
	controller.reset(body)
	body.position = Vector3.ZERO
	var limited := true
	for i in 90:
		var speed := controller.step(DT,body,1,0,false,16)
		limited = limited and speed<=16 and speed>0
	expect(limited and is_equal_approx(controller.speed,16),"forward cap")
	var before := body.position
	for i in 40:
		controller.step(DT,body,0,0,true,16)
	expect(controller.speed==0 and before.distance_to(body.position)<5,"braking distance")
	for i in 90:
		controller.step(DT,body,-1,0,false,16)
	expect(controller.speed < -5 and controller.speed > -12,"reverse gear")
	controller.reset(body)
	var yaw := body.rotation.y
	for i in 40:
		controller.step(DT,body,0,1,false,16)
	expect(is_equal_approx(body.rotation.y,yaw) and controller.steer>0,"steer wheels at rest")
	controller.shock()
	controller.view(DT,game.camera,0)
	expect(game.camera.rotation.is_zero_approx() and game.camera.position.is_equal_approx(Handling.EYE),"camera shake can be disabled")
	controller.view(DT,game.camera,1)
	expect(game.camera.rotation.length()<.1 and game.camera.position.distance_to(Handling.EYE)<.1,"camera movement amplitude")
	var all_walls := true
	for i in 4:
		body.rotation.y = i*PI/2
		body.position = -body.basis.z*55
		controller.reset(body)
		var impact := false
		for j in 100:
			controller.step(DT,body,1,0,false,22)
			impact = impact or controller.bump>3
		var distance := body.position.length()
		all_walls = all_walls and impact and distance>60 and distance<62
		for j in 50:
			controller.step(DT,body,-1,0,false,22)
		all_walls = all_walls and body.position.length()<distance-2
	expect(all_walls,"4 arena walls, collision and recovery")
	body.position = Vector3.ZERO
	body.rotation = Vector3.ZERO
	controller.reset(body)

func stress(game: Game) -> void:
	var run := game.run
	var body := game.actor
	var reachable := true
	for crate in run.cases + [run.plan]:
		body.position = crate.position
		reachable = reachable and not body.test_move(body.transform,Vector3(.1,0,.1))
	expect(reachable,"items and blueprint clear of collision geometry")
	body.position = Vector3.ZERO
	run.guns.configure({roof=18,roof_ai=22},1)
	for i in 55:
		run.spawn(body)
	var bounded := run.bots.size()==40
	var peak := get_node_count()
	var elapsed_us := 0
	var max_us := 0
	var count := 0
	for i in 1200:
		# Keep a full wave alive and measure run logic, excluding frame scheduling and rendering.
		run.safe = 1
		run.spawn_delay = 1
		if run.bots.size()<40:
			run.spawn(body)
		var started := Time.get_ticks_usec()
		run.tick(DT,body)
		var us := Time.get_ticks_usec()-started
		if i>=60:
			elapsed_us += us
			max_us = maxi(max_us,us)
			count += 1
		bounded = bounded and run.bots.size()<=40
		peak = maxi(peak,get_node_count())
		if i%30==0:
			await physics_frame
	print("STRESS bots=40 samples=",count," tick_avg_us=",snappedf(float(elapsed_us)/count,.1)," tick_max_us=",max_us," nodes_peak=",peak," memory_B=",OS.get_static_memory_usage())
	expect(bounded,"20 simulated seconds at robot cap")
	expect(run.kills>0,"full wave remains active")

func progression() -> void:
	var run := Run.new()
	root.add_child(run)
	run.setup(Profile.new())
	var frequencies: Array[int] = [0,0,0,0,0]
	var probabilities := [.42,.28,.17,.1,.03]
	var valid := true
	var seen := {}
	seed(203)
	for trial in 10000:
		run.roll()
		var distinct := {}
		for idx in run.offers.size():
			var id := run.offers[idx]
			distinct[id] = true
			seen[id] = true
			frequencies[run.rarities[idx]] += 1
			valid = valid and run.after(idx)>run.value(id)
		valid = valid and distinct.size()==3
	var match_expected := true
	for tier in 5:
		match_expected = match_expected and absf(frequencies[tier]/30000.0-probabilities[tier])<.012
	print("CARDS 30000 offers ",frequencies)
	expect(valid and seen.size()==Run.NAMES.size(),"10000 unique triplets with useful upgrades")
	expect(match_expected,"rarity distribution within 1.2 percentage points")
	var upgrades_ok := true
	for id in Run.NAMES.size():
		for level in 2:
			run.pending = 1
			run.roll()
			run.offers[0] = id
			var goal := run.after(0)
			upgrades_ok = upgrades_ok and run.choose(0,run.generation)
			upgrades_ok = upgrades_ok and run.ranks[id]==level+1 and is_equal_approx(run.value(id),goal)
	expect(upgrades_ok,"repeat ranks match preview for every card")
