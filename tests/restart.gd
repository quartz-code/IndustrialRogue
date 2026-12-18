extends SceneTree
const Action=preload("res://tests/action.gd")
const Game = preload("res://main.gd")

func _initialize() -> void:
	call_deferred("verify")

func verify() -> void:
	var game: Game = preload("res://main.tscn").instantiate()
	game.profile.path = "user://restart-test.save"
	var writing := OS.get_cmdline_user_args().has("write")
	if writing and FileAccess.file_exists(game.profile.path):
		push_error("Existing test file")
		game.free()
		quit(1)
		return
	root.add_child(game)
	if writing:
		game.profile.credits = 310
		game.profile.buy_car()
		game.switch_car(2)
		game.profile.rename_car(2,"Второй №2")
		game.profile.set_style(2,Game.Livery.preset(7))
		Action.use(game,6)
		game.purchase(2)
		game.resume(Game.Mode.SHOP)
		Action.use(game,2)
		Action.use(game,3)
	var valid := game.profile.credits==36 and game.profile.slots==[2,-1] and game.profile.hull()==150
	valid = valid and game.profile.active==2 and game.profile.current.title=="Второй №2"
	valid = valid and game.profile.current.style==Game.Livery.preset(7)
	valid = valid and game.profile.cars[1].mounted==Game.Parts.BASE and game.profile.counts(2).installed==1
	if valid and not writing:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(game.profile.path))
	print("Profile write" if writing else "Profile reload", " verified = ",valid)
	# Allow the audio mixer to process pending starts before tearing down the scene.
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.17).timeout
	quit(0 if valid else 1)
