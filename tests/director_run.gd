extends SceneTree
## Exercise the same entry point, manual aiming and weapon cadence as a driver.
## Unlike the visual checkpoints in director.gd, this never injects damage.
const Lab = preload("res://director/arena.gd")
const Chassis = preload("res://chassis.gd")
const DT := 1./60.
var checks := 0
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> bool:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)
	return ok

func press(panel: Control, label: String) -> bool:
	for item in panel.get_children():
		if item is Button and item.text == label:
			item.pressed.emit()
			return true
	push_error("Missing button "+label)
	quit(1)
	return false

func key(game: Lab, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	game._unhandled_input(event)

func exercise() -> void:
	seed(812)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Бурмалда"): return
	await scene_changed
	var game := current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	check(game.hud.gauges.trial and not game.session,"solo trial HUD")
	check(f.guns.boom > 2.9,"external camera at the start line")
	game.view.outside = false
	var stages := 0
	var escort := false
	var skipped := false
	for i in 3600:
		if game.intro>=0.:
			key(game,KEY_SPACE)
			skipped = game.intro<0. and game.camera.current
		if game.ended or game.escape: break
		if not f.bots.is_empty():
			var aim: Vector3 = f.guns.center(f.bots[0])
			var delta := game.actor.to_local(aim) - Chassis.ZENIT.eye
			f.guns.look = Vector2(atan2(-delta.x,-delta.z),asin(delta.normalized().y))
			f.guns.taps = 1
			if f.introduced:
				stages |= 1 << (f.director.stage-1)
				escort = escort or f.escort!=null
		game._physics_process(DT)
	check(skipped and stages==7,"skip intro and play all three phases")
	check(f.rules.relay_hits==2 and not escort,"two cockpit shots interrupt the call")
	check(f.completed and f.kills==2 and f.hp>0,"complete the encounter with the starter PT-7")
	if not game.escape:
		quit(1)
		return
	key(game,KEY_ESCAPE)
	check(game.ended and not FileAccess.file_exists(game.profile.path),"skip escape without profile settlement")
	if not press(game.hud.panel,"Ещё раз"): return
	await scene_changed
	game = current_scene as Lab
	check(game and not game.ended and not game.battle.introduced and game.battle.bots.size()==1,"retry starts fresh")
	key(game,KEY_ESCAPE)
	check(game.mode==game.Mode.PAUSE,"pause trial")
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home" and not current_scene.game,"return from trial")
	unload_current_scene()
	await create_timer(.45).timeout
	print("DIRECTOR_RUN checks=",checks," failed=",failures)
	quit(int(failures>0))
