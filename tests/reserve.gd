extends "res://tests/director_run.gd"
## Play a duel from the menu using only PT-7 shots. The second route
## forces health checkpoints to observe the uninterrupted summon.
const Regent = preload("res://director/regent.gd")

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	# Physics is stepped manually. Let the HUD's real-time fade finish.
	for i in (15 if label in ["03-lock","06-call"] else 3): await process_frame
	await RenderingServer.frame_post_draw
	var filename := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(filename)==OK,filename)

func exercise() -> void:
	seed(812)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Боссы"): return
	check(current_scene.page=="trial" and not current_scene.game,"trial submenu")
	await capture("01-menu")
	if not press(current_scene.hud.panel,"Регент  /  Дуэль"): return
	await scene_changed
	var game := current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	if not check(f.opponent is Regent and game.titles.regent,"duel starts with Regent"):
		quit(1)
		return
	for i in 150: game._physics_process(DT)
	check(game.shot_camera.current and f.seconds==0. and f.hp==f.max_hp,"no danger before handoff")
	await capture("02-regent")
	for i in 90: game._physics_process(DT)
	check(game.camera.current and game.intro<0.,"automatic handoff")
	for i in 50: game._physics_process(DT)
	await capture("03-lock")
	for i in 31: game._physics_process(DT)
	check(game.exhaust.peak_effects>0,"muzzle effects in duel")
	await capture("04-fire")
	key(game,KEY_ESCAPE)
	game._physics_process(DT)
	check(game.mode==game.Mode.PAUSE and game.score.current.stream_paused,"pause during duel")
	key(game,KEY_ESCAPE)
	game.view.outside = false
	var enraged := false
	for i in 1800:
		if game.ended: break
		if not f.opponent: break
		var aim := game.actor.to_local(f.opponent.position+Vector3.UP*3.35)-Chassis.ZENIT.eye
		f.guns.look = Vector2(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
		f.guns.taps = 1
		game._physics_process(DT)
		if game.alarms.intensity>.5 and not enraged:
			enraged = game.score.current.stream==game.score.RUSH
			await capture("05-rage")
	print("DUEL hp ",f.hp," time ",snappedf(f.seconds,.01)," kills ",f.kills)
	check(enraged,"second phase lights and score")
	check(game.fall and game.fall.camera.current and not game.ended,"duel plays the downfall")
	for i in 210: game._physics_process(DT)
	check(game.ended and f.completed and f.kills==1 and f.director==null and not f.introduced,"win without BM-09")
	check(not game.score.current.playing and not FileAccess.file_exists(game.profile.path),"stop score, no settlement")
	if not press(game.hud.panel,"Ещё раз"): return
	await scene_changed
	game = current_scene as Lab
	game.set_physics_process(false)
	check(game.trial==Lab.Field.Trial.DUEL and game.intro>=0.,"retry preserves duel")
	key(game,KEY_SPACE)
	key(game,KEY_F4)
	game._physics_process(DT)
	var guard := game.battle.opponent as Regent
	check(guard.special.move==Regent.Special.Move.FORT and guard.requested==-1,"duel key selects artillery once")
	key(game,KEY_ESCAPE)
	key(game,KEY_F2)
	check(guard.requested==-1,"pause ignores drill input")
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Боссы"): return
	if not press(current_scene.hud.panel,"Регент  →  Бурмалда"): return
	await scene_changed
	game = current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	f = game.battle
	key(game,KEY_SPACE)
	check(f.opponent is Regent and f.opponent.rank==2 and game.camera.current,"rank II predecessor")
	for i in 112: game._physics_process(DT)
	check(f.hp<f.max_hp,"real salvo from guard")
	f.strike(f.opponent,Vector3.ZERO,9999)
	game._physics_process(DT)
	check(game.fall and not f.introduced,"hold succession through the fall")
	key(game,KEY_SPACE)
	check(f.introduced and f.hp==f.max_hp and not game.titles.regent,"new opponent and repair")
	key(game,KEY_SPACE)
	f.strike(f.director,f.director.position,560)
	game._physics_process(DT)
	check(f.director.calling and "Регент" in f.instruction(),"named call")
	for i in 185: game._physics_process(DT)
	if not check(f.escort is Regent and f.escort.copy and f.escort.rank==2 and f.bots.size()==2,"one rank II Regent"):
		quit(1)
		return
	check("Регент II" in f.instruction() and not f.instruction().strip_edges().ends_with("/"),"assistant HUD")
	await capture("06-call")
	var cover := Camera3D.new()
	game.world.add_child(cover)
	cover.make_current()
	cover.fov = 46.
	cover.position = f.escort.position+Vector3(8.7,3.3,12.)
	cover.look_at(cover.position+Vector3(-13.3,-.24,-10))
	game.hud.hide()
	game.titles.hide()
	await capture("07-pair")
	game.camera.make_current()
	game.hud.show()
	game.titles.show()
	var warning := 0
	var launch := 0
	for i in 300:
		game._physics_process(DT)
		if f.escort.phase==f.escort.Phase.WINDUP: warning += 1
		if f.escort.phase==f.escort.Phase.STRIKE:
			launch = i+1
			break
	print("ASSIST launch ticks after checkpoint ",launch," windup ",warning)
	check(launch>0 and warning>=88,"Regent reaches firing range promptly but still telegraphs for 1.48 s")
	check(game.exhaust.peak_effects>0,"effects while both bosses are active")
	var drops := f.drops.size()
	f.strike(f.escort,Vector3.ZERO,9999)
	check(game.fall==null and game.camera.current,"defeating the copy keeps the driver camera")
	check(f.kills==1 and f.drops.size()==drops and not f.escort and f.bots.size()==1,"no duplicate reward")
	for i in 210: game._physics_process(DT)
	check(not f.escort and f.rules.call_state==f.Rules.Call.DONE,"no more copies")
	f.strike(f.director,f.director.position,9999)
	key(game,KEY_ESCAPE)
	check(game.ended and f.completed and f.kills==2 and not FileAccess.file_exists(game.profile.path),"exit without settlement")
	unload_current_scene()
	await create_timer(.45).timeout
	print("RESERVE checks=",checks," failed=",failures)
	quit(int(failures>0))
