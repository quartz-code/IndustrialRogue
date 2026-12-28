extends SceneTree

func _initialize() -> void:
	call_deferred("start")

func press(code:Key) -> void:
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		root.push_input(event,true)

func start() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		push_error("Cannot start main scene")
		quit(1)
		return
	await scene_changed
	var app=current_scene
	if app.page!="home":
		push_error("Missing launch menu")
		quit(1)
		return
	# The Linux export smoke test clicks this point in the launch menu.
	var network:Button=app.hud.panel.get_child(3)
	var origin:Vector2=app.hud.panel.get_child(1).global_position
	if not network.get_global_rect().has_point(origin+Vector2(250,333)):
		push_error("Network button moved outside the export test target")
		quit(1)
		return
	press(KEY_DOWN)
	press(KEY_ENTER)
	if app.page!="network":
		push_error("Cannot select network by keyboard")
		quit(1)
		return
	press(KEY_ESCAPE)
	press(KEY_ENTER)
	await process_frame
	if not app.game or app.game.session or not app.game.world:
		push_error("Offline workshop did not start")
		quit(1)
		return
	for i in 120:
		await process_frame
	print("OK  120 frames in main scene")
	press(KEY_G)
	if app.game.mode!=app.game.Mode.FLEET:
		push_error("Garage shortcut did not open")
		quit(1)
		return
	press(KEY_ENTER)
	if app.game.mode!=app.game.Mode.DRIVE:
		push_error("Enter did not board the active vehicle")
		quit(1)
		return
	print("OK  keyboard from menu to driver's seat")
	await create_timer(.5).timeout
	# Let the audio mixer release the workshop loop before exiting Godot.
	unload_current_scene()
	await create_timer(.2).timeout
	quit()
