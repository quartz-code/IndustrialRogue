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

func pedal(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func exercise() -> void:
	for route: String in ["Чертополох  →  Бурмалда","Регент  →  Бурмалда"]:
		seed(812)
		print("TRIAL ",route)
		await journey(route)
	print("DIRECTOR_RUN checks=",checks," failed=",failures)
	quit(int(failures>0))

func journey(route: String) -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Боссы"): return
	if not press(current_scene.hud.panel,route): return
	await scene_changed
	var game := current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	check(game.hud.gauges.trial and not game.session,"solo trial HUD")
	check(f.guns.boom > 2.9,"external camera at the start line")
	await duel(game,false)
	check(game.ended and f.hp==0 and not f.completed,"a parked PT-7 no longer wins by holding fire")
	if not press(game.hud.panel,"Ещё раз"): return
	await scene_changed
	game = current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	await duel(game,true)
	if not game.escape:
		quit(1)
		return
	key(game,KEY_ESCAPE)
	check(game.ended and not FileAccess.file_exists(game.profile.path),"skip escape without profile settlement")
	if not press(game.hud.panel,"Ещё раз"): return
	await scene_changed
	game = current_scene as Lab
	check(game and not game.ended and not game.battle.introduced and game.battle.bots.size()==1,"retry starts fresh")
	if game.intro>=0.: key(game,KEY_SPACE)
	key(game,KEY_ESCAPE)
	check(game.mode==game.Mode.PAUSE,"pause trial")
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home" and not current_scene.game,"return from trial")
	unload_current_scene()
	await create_timer(.45).timeout

func duel(game: Lab, move: bool) -> void:
	var f := game.battle
	var gas := KEY_NONE
	var dodges := 0
	var was_airborne := false
	game.view.outside = false
	var stages := 0
	var jumped := false
	var landed := false
	var dashes := 0
	var braked := false
	var escort := false
	var skipped := false
	for i in 3600:
		if game.intro>=0.:
			key(game,KEY_SPACE)
			skipped = game.intro<0. and game.camera.current
		if game.ended or game.escape: break
		if not f.bots.is_empty():
			var aim: Vector3 = f.guns.center(f.bots[0])
			if f.bots[0] is Lab.Field.Regent: aim = f.bots[0].position+Vector3.UP*3.35
			var delta := game.actor.to_local(aim) - Chassis.ZENIT.eye
			f.guns.look = Vector2(atan2(-delta.x,-delta.z),clampf(asin(delta.normalized().y),-.92,.52))
			f.guns.taps = 1
			if f.introduced:
				var boss := f.director
				stages |= 1 << (boss.stage-1)
				if boss.stage==2:
					jumped = jumped or boss.airborne
					landed = landed or (was_airborne and not boss.airborne and not boss.interrupted)
				was_airborne = boss.airborne
				if boss.stage==3 and not boss.shooting:
					if boss.phase==boss.Phase.STRIKE and not boss.airborne:
						dashes |= 1 << boss.combo
					if dashes==7 and boss.overheated: braked = true
				escort = escort or f.escort!=null
		if move and f.press.remaining>1.5 and gas==KEY_NONE:
			gas = KEY_W if game.actor.position.z>28. else KEY_S
			pedal(gas,true)
		if gas!=KEY_NONE and (f.press.remaining==0. or f.press.anchor.distance_to(game.actor.position)>7.):
			pedal(gas,false)
			gas = KEY_NONE
			dodges += 1
		game._physics_process(DT)
	if gas!=KEY_NONE: pedal(gas,false)
	print("DRIVE ",move," hp ",f.hp," time ",snappedf(f.seconds,.01)," kills ",f.kills," dodges ",dodges," travel ",game.distance)
	if not move: return
	check(dodges>0 and game.distance>8.,"drive out of a press warning")
	check(skipped and stages==7,"skip intro and play all three phases")
	check(landed,"first pounce completes before opening the relay")
	check(braked,"all three dashes followed by overheating")
	check(game.exhaust.peak_effects>0,"machine effects emitted")
	check(f.rules.relay_hits==2 and not escort,"two cockpit shots interrupt the call")
	check(f.completed and f.kills==2 and f.hp>0,"complete the encounter with the starter PT-7")
