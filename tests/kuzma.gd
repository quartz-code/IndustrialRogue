extends "res://tests/director_run.gd"
const Trial = preload("res://director/workshop13.gd")
var game: Trial

func tap(code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	game._unhandled_input(event)

func step(n: int) -> void:
	for i in n: game._physics_process(DT)

func shoot(point: Vector3) -> void:
	var offset := game.actor.to_local(point)-Chassis.ZENIT.eye
	game.battle.guns.look = Vector2(atan2(-offset.x,-offset.z),clampf(asin(offset.normalized().y),-.92,.52))
	game.battle.guns.taps = 1
	step(1)

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	for i in 3: await process_frame
	RenderingServer.force_draw()
	var name := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(name)==OK,label)

func exercise() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Боссы"): return
	await capture("00-menu")
	if not press(current_scene.hud.panel,"Кузьма  /  Цех № 13"): return
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	var k := f.boss
	step(24)
	await capture("01-pilot")
	step(181)
	check(game.shot.current and f.seconds==0. and k.rig.feet.size()==8,"intro safe")
	await capture("02-title")
	step(55)
	check(game.camera.current and game.intro<0.,"automatic handoff")
	step(116)
	await capture("03-guns")
	check(k.winding_up and k.brace>.8,"spades planted")
	step(43)
	check(f.hp<f.max_hp,"parked driver hit")
	game.view.outside = false
	tap(KEY_F2)
	step(84)
	check(k.lift==1. and k.socket.visible,"rail lock exposed")
	await capture("04-rail")
	for i in 16:
		shoot(k.socket.position)
		if k.jam>0.: break
	check(k.jam>0. and k.rail_hit and f.guns.shots>0,"PT-7 breaks the lock")
	step(48)
	check(k.lift==0. and k.jam>0.,"fall and stagger")
	tap(KEY_F3)
	game.battle.guns.look = Vector2(0.,.39)
	step(85)
	pedal(KEY_W,true)
	step(26)
	check(k.noise and k.heard.distance_to(game.actor.position)<.2,"listen for throttle")
	pedal(KEY_W,false)
	var last := k.heard
	step(28)
	check(not k.noise and last==k.heard and last.distance_to(game.actor.position)>.3,"coast unnoticed")
	check(game.hall.night==1. and game.score.current.stream==game.score.TRACKS[2],"blackout")
	await capture("05-hunt")
	tap(KEY_ESCAPE)
	var frozen := k.clock
	step(32)
	check(game.mode==game.Mode.PAUSE and k.clock==frozen and game.score.current.stream_paused,"pause")
	tap(KEY_ESCAPE)
	step(45)
	check(k.winding_up and k.tracks[0]==last,"lock frozen")
	await capture("06-warning")
	game.view.outside = true
	f.guns.look = Vector2(0.,-.08)
	step(47)
	await capture("07-stab")
	tap(KEY_F4)
	step(93)
	check(k.sweep.visible and k.lift==0.,"lunge warning")
	await capture("08-charge")
	var from := k.position
	step(79)
	check(k.position.distance_to(from)>1.,"lunge travels")
	tap(KEY_F1)
	step(5)
	f.strike(k,k.rig.guns[0].to_global(Vector3(0,0,3)),80)
	check(not k.rig.guns[0].visible and k.modules.gun_count()==1,"detachable cannon")
	f.strike(k,k.position,9999)
	step(97)
	check(game.finale>0. and game.pod.position.y>game.wreck.position.y+7.,"winch rescue")
	await capture("09-escape")
	step(90)
	check(game.ended and f.completed and f.kills==1 and not game.score.active,"victory")
	check(not FileAccess.file_exists(game.profile.path),"no profile settlement")
	if not press(game.hud.panel,"Ещё раз"): return
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	tap(KEY_SPACE)
	check(game.camera.current and game.battle.boss.modules.gun_count()==2,"fresh retry")
	tap(KEY_ESCAPE)
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home","exit")
	unload_current_scene()
	await create_timer(.48).timeout
	await journeys()
	print("KUZMA checks=",checks," failed=",failures)
	quit(int(failures>0))

# Same aim in both drives. Only the second driver dodges after the lock.
func journeys() -> void:
	for move in [false,true]:
		seed(812)
		change_scene_to_file("res://director/workshop13.tscn")
		await scene_changed
		game = current_scene
		game.set_physics_process(false)
		await physics_frame
		var f := game.battle
		var k := f.boss
		tap(KEY_SPACE)
		game.view.outside = false
		var gas := KEY_NONE
		var visited := 0
		for i in 3200:
			if game.ended or game.finale>=0.: break
			visited |= 1 << (k.stage-1)
			if gas==KEY_NONE and move and k.winding_up and k.pulse<.35:
				gas = KEY_W if game.actor.position.z>21. else KEY_S
				pedal(gas,true)
			if gas!=KEY_NONE and not k.winding_up:
				pedal(gas,false)
				gas = KEY_NONE
			shoot(k.position)
		if gas!=KEY_NONE: pedal(gas,false)
		print("drive ",move," win ",f.completed," hp ",f.hp," shots ",f.guns.shots," damage ",f.guns.damage," time ",f.seconds)
		if move:
			check(visited==15 and f.completed and f.hp>0,"PT-7 completes all phases without injected damage")
			tap(KEY_ESCAPE)
			check(game.ended and not game.score.active,"skip winch")
		else:
			check(game.ended and f.hp==0 and not f.completed,"stationary driver loses")
		unload_current_scene()
		await create_timer(.48).timeout
