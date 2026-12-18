extends SceneTree

func _initialize() -> void:
	call_deferred("start")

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
	var menu:Button=app.hud.panel.get_child(2)
	menu.pressed.emit()
	await process_frame
	if not app.game or app.game.session or not app.game.world:
		push_error("Offline workshop did not start")
		quit(1)
		return
	for i in 120:
		await process_frame
	print("OK  120 frames in main scene")
	# Let the audio mixer release the workshop loop before exiting Godot.
	unload_current_scene()
	await create_timer(.2).timeout
	quit()
