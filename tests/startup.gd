extends SceneTree

func _initialize() -> void:
	call_deferred("start")

func start() -> void:
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		push_error("Cannot start main scene")
		quit(1)
		return
	await scene_changed
	for i in 120:
		await process_frame
	print("OK  120 frames in main scene")
	# Let the audio mixer release the workshop loop before exiting Godot.
	unload_current_scene()
	await create_timer(.2).timeout
	quit()
