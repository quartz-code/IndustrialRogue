extends SceneTree
const Action=preload("res://tests/action.gd")

const Game = preload("res://main.gd")
const SIZES := ["1280x720","1366x768","1920x1080"]
const ALTERNATE := [8,11,12,13]
var destination: String
var resolution: String
var shots: PackedStringArray
var game: Game
var saved := 0
var failed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=3 or DisplayServer.get_name()=="headless":
		push_error("Используйте tools/capture_screenshots.sh с графическим дисплеем")
		quit(1)
		return
	destination = args[0]
	resolution = args[1]
	shots = args[2].split(",")
	call_deferred("capture")

func save_frame(title: String) -> void:
	var tag := title.left(2)
	if not shots.has("all") and not shots.has(tag):
		return
	var targets := SIZES.duplicate() if resolution=="all" else [resolution]
	if resolution=="all" and int(tag) not in ALTERNATE:
		targets = [SIZES[0]]
	for target: String in targets:
		var dims := target.split("x")
		root.size = Vector2i(int(dims[0]),int(dims[1]))
		await process_frame
		await RenderingServer.frame_post_draw
		if tag=="01" and OS.has_environment("IR_BENCH"):
			preload("res://tests/frame_cost.gd").measure(self,title)
		var calls := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var primitives := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var dir := destination.path_join(target)
		var image := root.get_texture().get_image()
		if DirAccess.make_dir_recursive_absolute(dir)!=OK or image.get_size()!=root.size or image.save_png(dir.path_join(title+".png"))!=OK:
			push_error("Ошибка записи: "+title)
			failed = true
			continue
		saved += 1
		print("FRAME ",target," ",title," calls=",calls," primitives=",primitives," nodes=",get_node_count()," memory_B=",OS.get_static_memory_usage())

func aim(at: Vector3, towards: Vector3) -> void:
	game.actor.position = at
	game.actor.rotation = Vector3.ZERO
	game.camera.look_at(towards)
	game.focus()

func key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	game._unhandled_input(event)

func capture() -> void:
	seed(42)
	game = preload("res://main.tscn").instantiate()
	game.profile.path = "user://capture-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	game.focus()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	await save_frame("01_workshop")
	game.hud.hide()
	aim(Vector3(-2.44,0,-4.05), Vector3(0,1.08,-.28))
	await save_frame("02_front")
	aim(Vector3(1.48,0,4.52), Vector3(0,1.13,.37))
	await save_frame("03_rear")
	aim(Vector3(3.43,0,-.43), Vector3(0,1.12,-.07))
	await save_frame("04_side")
	game.profile.credits = 48
	game.profile.buy(2)
	game.refresh()
	aim(Vector3(-1.04,0,1.45),Vector3(-4.3,1.51,.18))
	await save_frame("05_modules")
	game.hud.show()
	Action.use(game,0)
	await process_frame
	aim(Vector3(-.69,0,3.54),Game.Parts.MOUNTS[3].pos)
	await save_frame("06_fit")
	Action.use(game,3)
	Action.use(game,1)
	Action.use(game,4)
	Action.use(game,5)
	await process_frame
	await save_frame("07_cab")
	game.launch()
	game.combat(1.0/60)
	await process_frame
	for frame in 9: game.combat(1.0/60)
	await save_frame("08_quarry")
	# Зафиксированная расстановка для воспроизводимой проверки силуэтов обеих моделей.
	var run := game.run
	while run.bots.size()<4:
		run.spawn(game.actor)
	for i in run.bots.size():
		var bot := run.bots[i]
		var position: Vector3 = [Vector3(-1.75,0,-5),Vector3(5,0,-9),Vector3(-6,0,-10),Vector3(1.45,0,-6)][i]
		bot.position = game.actor.position+position
		bot.rotation.y = atan2(-position.x,-position.z)
	game.combat(1.0/60)
	await save_frame("09_robots")
	for i in 12:
		run.spawn(game.actor)
	for i in 40:
		run.guns.taps=1
		game.combat(1.0/60)
	game.fx.tick(.016,game.actor,game.speed)
	await save_frame("10_combat")
	run.gain(run.need-run.xp)
	game.combat(1.0/60)
	await process_frame
	await save_frame("11_cards")
	game.unlock_at=0
	game.pick(0,run.generation)
	key(KEY_ESCAPE)
	await process_frame
	await save_frame("13_pause")
	game.evacuate()
	await process_frame
	await save_frame("14_result")
	Action.use(game,6)
	await process_frame
	await save_frame("12_shop")
	if failed or saved==0:
		quit(1)
		return
	print("CAPTURE OK ",saved)
	# At fixed FPS a game timer can expire before the mixer releases the last voices.
	await process_frame
	game.queue_free()
	await process_frame
	var end:=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end: await process_frame
	quit()
