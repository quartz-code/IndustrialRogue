extends "res://tests/kuzma.gd"
## Drive both production lines in the real trial. Freeze the boss for timing
## assertions, then let him hunt while the driver repairs the grid.
const Plant = preload("res://director/foundry.gd")

func place(at: Vector3, yaw := 0.) -> void:
	game.actor.position = at
	game.actor.rotation.y = yaw
	game.handling.reset(game.actor)
	game.speed = 0.
	game.battle.guns.look = Vector2(0,-.17)

func overview(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	game.shot.make_current()
	game.shot.fov = 58.
	game.shot.position = Vector3(-3,10,21)
	game.shot.look_at(Vector3(21,2.4,6))
	game.hud.hide()
	game.titles.canvas.hide()
	await capture(label)
	game.camera.make_current()
	game.hud.show()
	game.titles.canvas.show()

func exercise() -> void:
	seed(812)
	change_scene_to_file("res://director/workshop13.tscn")
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	step(12)
	tap(KEY_SPACE)
	var f := game.battle
	var k := f.boss
	var plant := f.plant
	k.stun = 100.
	var drops: Array[Vector3] = []
	plant.splash.connect(func(at: Vector3): drops.append(at))
	place(Vector3(7,0,7),-PI*.5)
	# Start the loaded bridge over the driver. Set the fourth motor near
	# the lip so it is in free fall when the bridge trips the conveyor.
	f.shop.ride = 3.85
	var falling := plant.cargo[4]
	falling.along += Plant.SPEED
	var cargo := plant.cargo[1]
	var start := cargo.point()
	pedal(KEY_SPACE,true)
	step(60)
	pedal(KEY_SPACE,false)
	var drift := game.actor.position.x-7.
	check(absf(drift-Plant.SPEED)<.01 and plant.line==0,"handbrake cannot anchor to a moving belt")
	check(absf(drift-cargo.point().x+start.x)<.01,"cargo and driver travel together")
	check(absf(plant.metres[0]-drift)<.01,"floor clock follows actual travel")
	check(f.shop.timer[f.shop.CRANE]>0. and not f.shop.loaded,"the crane detects traffic and releases its load automatically")
	await overview("01-shift")
	await capture("02-line")
	k.crash.emit(game.actor.position,3.)
	step(1)
	check(plant.carried.x>9. and plant.speed(1)==Plant.SPEED,"strike only overdrives the struck line")
	tap(KEY_F)
	step(1)
	check(f.reloads[1]>0. and plant.halted[0]==0. and plant.carried.x>9.,"wave fires without changing conveyor speed")
	var splashes := drops.filter(func(v: Vector3): return v.x>26.).size()
	for i in 48:
		if plant.halted[0]>0.: break
		step(1)
	var stopped := game.actor.position
	check(falling.falling>0. and game.machinery.loads[4].visible,"part tips over the lip before the crane hits")
	check(plant.halted[0]==3. and plant.halted[1]==0. and plant.surge[0]==0.,"falling load trips only the affected feed")
	step(30)
	check(not game.machinery.loads[4].visible and drops.filter(func(v: Vector3): return v.x>26.).size()==splashes+1,"stopping the belt cannot suspend a falling part or duplicate a splash")
	step(148)
	check(stopped.distance_to(game.actor.position)<.01 and plant.carried==Vector3.ZERO,"crane impact stops transport for three seconds")
	step(5)
	check(game.actor.position.x>stopped.x,"feed restarts automatically")
	place(Vector3(0,0,-23))
	step(60)
	check(absf(game.actor.position.x+Plant.SPEED)<.01 and plant.line==1,"second belt runs towards the opposite wall")
	check(drops.any(func(v: Vector3): return v.x>26.) and drops.any(func(v: Vector3): return v.x< -26.),"parts reach both vats")
	place(Vector3(-25.8,0,-23))
	tap(KEY_Q)
	step(5)
	check(plant.molten and f.safe_drive>0. and f.hp==f.max_hp,"shield protects a driver carried into the vat")
	step(185)
	check(f.hp==f.max_hp-42 and f.safe>0.,"melt hurts after shield and observes immunity")
	pedal(KEY_W,true)
	step(91)
	pedal(KEY_W,false)
	check(not plant.molten and game.actor.position.z< -29.4,"steer out across a lip")
	place(cargo.point())
	step(1)
	check(plant.spare and cargo.taken and not game.machinery.loads[1].visible,"touch collects a usable part")
	place(Plant.PADS[0])
	step(12)
	check(plant.power==0. and plant.spare,"parking before the outage preserves the part")
	tap(KEY_F3)
	k.stun = 0.
	place(Vector3(7,0,7),-PI*.5)
	step(60)
	check(plant.night and game.hall.night==1. and not plant.restored(),"stage three trips grid")
	await overview("03-blackout")
	await capture("04-heat")
	var repairs: Array[Vector3] = []
	plant.online.connect(func(at: Vector3): repairs.append(at))
	place(Plant.PADS[0])
	game.handling.speed = 5.
	step(12)
	check(plant.range_m<Plant.RADIUS and plant.power==0. and plant.spare,"moving through a pad does not install a part")
	place(Plant.PADS[0])
	step(120)
	check(plant.working and plant.installed and not plant.spare and is_equal_approx(plant.power,4.),"parking starts repair and one salvaged part saves two seconds")
	await capture("05-repair")
	var now := plant.time
	tap(KEY_ESCAPE)
	step(60)
	check(now==plant.time and is_equal_approx(plant.power,4.),"pause freezes repair and conveyors")
	tap(KEY_ESCAPE)
	place(Vector3(-12,0,14))
	step(45)
	check(not plant.working and is_equal_approx(plant.power,4.),"evading does not erase progress")
	place(Plant.PADS[1])
	step(12)
	check(plant.working and plant.nearest==1 and is_equal_approx(plant.power,4.2),"parking at the other station resumes repair")
	step(343)
	check(not plant.restored() and plant.power>9.8,"eight seconds required across two stations")
	step(8)
	check(plant.restored() and not plant.working,"eight parked seconds with salvage restore the grid")
	step(34)
	check(repairs==[Plant.PADS[1]] and game.hall.night<.3 and f.hp>0 and k.stage==3,"grid relights once while hunt continues")
	await capture("06-online")
	tap(KEY_F3)
	k.stun = 30.
	step(590)
	check(not plant.restored() and not plant.installed and plant.power>9.8,"fresh drill needs ten seconds without a part")
	step(12)
	check(plant.restored() and repairs.size()==2,"ten parked seconds without salvage restore the grid")
	tap(KEY_F4)
	step(1)
	check(not plant.night and not plant.working and plant.power==0.,"next phase clears the repair")
	game.score.stop()
	game.foley.stop()
	unload_current_scene()
	game = null
	await create_timer(1.).timeout
	print("FOUNDRY checks=",checks," failed=",failures)
	quit(int(failures>0))
