extends "res://tests/director_run.gd"
## Play both lives with the stock machine gun, then isolate the timer,
## hit volumes and attack directions at deterministic checkpoints.
const Cat = Lab.Field.Kuzina
const Move = Cat.Special.Move
var game: Lab

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	# Simulation uses explicit ticks. Let the menu fade finish before capturing.
	for i in (15 if label=="04-paws" else 3): await process_frame
	RenderingServer.force_draw()
	var filename := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(filename)==OK,filename)

func frames(n: int) -> void:
	for i in n:
		game._physics_process(DT)
		# These two timers normally run in the render loop.
		game.hud._process(DT)
		game.hud.gauges._process(DT)

func exercise() -> void:
	seed(812)
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Боссы"): return
	await capture("01-menu")
	if not press(current_scene.hud.panel,"Кузина «Воскресшая»"): return
	await scene_changed
	game = current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	var cat := f.opponent as Cat
	check(cat!=null and game.titles.kuzina,"dedicated duel")
	frames(54)
	await capture("02-pilot")
	frames(141)
	check(f.seconds==0. and game.shot_camera.current and f.hp==f.max_hp,"safe introduction")
	await capture("03-title")
	frames(120)
	check(game.intro<0. and game.camera.current,"automatic handoff")
	await play(false)
	check(game.ended and f.hp==0 and not f.completed,"a stationary driver loses")
	if not await retry(): return
	await play(true)
	f = game.battle
	check(game.ended and f.completed and f.kills==1 and f.director==null,"one win without reinforcements")
	check(not FileAccess.file_exists(game.profile.path) and not game.score.current.playing,"no settlement")
	if not await retry(): return
	await checkpoints()
	attack_checks()
	key(game,KEY_ESCAPE)
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home","leave trial")
	unload_current_scene()
	# Audio drivers mix in real time even when --fixed-fps skips rendering.
	var until := Time.get_ticks_msec()+360
	while Time.get_ticks_msec()<until: await process_frame
	print("KUZINA checks=",checks," failed=",failures)
	quit(int(failures>0))

func retry() -> bool:
	if not press(game.hud.panel,"Ещё раз"): return false
	await scene_changed
	game = current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	key(game,KEY_SPACE)
	var cat := game.battle.opponent as Cat
	return check(game.intro<0. and cat.stage==1 and cat.hp==cat.FIRST_HULL and game.battle.kills==0,"fresh retry and intro skip")

func play(move: bool) -> void:
	var f := game.battle
	var cat := f.opponent as Cat
	var gas := KEY_NONE
	var seen := 0
	var restored := 0
	var attacks := 0
	game.view.outside = false
	for i in 3000:
		if game.ended: break
		var aim := game.actor.to_local(cat.aim_point())-Chassis.ZENIT.eye
		f.guns.look = Vector2(atan2(-aim.x,-aim.z),clampf(asin(aim.normalized().y),-.92,.52))
		f.guns.taps = 1
		var attack := cat.special.move
		if move and gas==KEY_NONE and (attack==Move.PULSE or attack==Move.PAWS) and cat.special.elapsed<.1:
			gas = KEY_W if game.actor.position.z>36. else KEY_S
			pedal(gas,true)
		if gas!=KEY_NONE and (attack==Move.NONE or cat.special.aim.distance_to(game.actor.position)>8.):
			pedal(gas,false)
			gas = KEY_NONE
		if cat.restart>0.:
			seen |= 2
		elif cat.stage==2:
			if not (seen&4):
				restored = cat.hull
				print("RISE hull ",restored," driver ",f.hp)
			seen |= 4
		else: seen |= 1
		if attack!=Move.NONE: attacks |= 1 << attack
		game._physics_process(DT)
	if gas!=KEY_NONE: pedal(gas,false)
	print("DRIVE ",move," hp ",f.hp," time ",snappedf(f.seconds,.01)," kills ",f.kills," travel ",game.distance," shots ",f.guns.shots," moves ",attacks)
	if move:
		check(seen==7 and restored==cat.RESERVE,"PT-7 destroys all three cells and reaches second life")
		check(game.distance>8. and f.hp>0,"evade recorded prints and return fire")
		check(attacks==14,"AI selects all three moves")

func checkpoints() -> void:
	var f := game.battle
	var cat := f.opponent as Cat
	var special := cat.special
	key(game,KEY_F1)
	frames(55)
	check(special.move==Move.PAWS and special.marks.size()==2,"drill and delayed prints")
	await capture("04-paws")
	key(game,KEY_F2)
	check(cat.requested==Move.PULSE and special.move==Move.PAWS,"no interruption")
	frames(140)
	check(f.hp<f.max_hp and special.move==Move.PULSE,"queued pulse after a hit")
	frames(53)
	await capture("05-pulse")
	key(game,KEY_F3)
	frames(181)
	check(special.move==Move.HAND,"third drill")
	await capture("06-hand")
	check(not special.crossed,"beam still approaching")
	key(game,KEY_F1)
	f.strike(cat,cat.aim_point(),9999)
	check(f.kills==0 and f.drops.is_empty() and not f.completed and special.move==Move.NONE,"first fall stops attacks without a kill")
	check(cat.active_cells()==3 and cat.restart==cat.RESTART,"three battery targets")
	check(cat.requested==Move.NONE and special.beams.is_empty(),"fall clears queued drill and beam")
	key(game,KEY_F3)
	check(cat.requested==Move.NONE,"cannot queue an attack during restart")
	frames(55)
	await capture("07-restart")
	key(game,KEY_ESCAPE)
	var frozen := cat.restart
	frames(60)
	check(cat.restart==frozen and game.score.current.stream_paused,"pause stops reboot")
	key(game,KEY_ESCAPE)
	f.strike(cat,cat.position,9999)
	check(cat.active_cells()==3,"protected hull")
	var target := cat.aim_point()
	var hit := cat.intersection(game.actor.position+Vector3.UP*2.,target)
	check(hit.is_finite(),"battery contact")
	f.strike(cat,hit,cat.CELL_HP/3)
	check(not cat.rig.bars[2].visible and cat.active_cells()==3,"partial battery damage is visible")
	f.strike(cat,hit,9999)
	f.strike(cat,hit,9999)
	check(cat.active_cells()==2,"one battery cannot be spent twice")
	frames(280)
	check(cat.stage==2 and cat.hp==cat.RESERVE+2*cat.CELL_BONUS,"surviving batteries restore armour")
	frames(43)
	check(game.score.current.stream==game.score.RUSH and game.alarms.intensity>.5,"lights and score follow revival")
	await capture("08-risen")
	if not OS.get_cmdline_user_args().is_empty():
		var detail := Camera3D.new()
		game.world.add_child(detail)
		detail.make_current()
		detail.fov = 43.
		detail.position = cat.to_global(Vector3(-5.,5.8,14.2))
		detail.look_at(cat.position+Vector3.UP*5.)
		game.hud.hide()
		game.titles.hide()
		await capture("09-wings")
		game.camera.make_current()
		game.hud.show()
		game.titles.show()
		detail.queue_free()
	check(cat.rig.wings[0].visible and cat.rig.wings[1].visible and cat.rig.cells.all(
		func(cell: Node3D) -> bool: return not cell.visible),"second silhouette, spent cells hidden")
	check(special.reverse,"second life reverses the clock")
	f.strike(cat,cat.aim_point(),9999)
	f.strike(cat,cat.aim_point(),9999)
	check(f.kills==1 and f.completed and f.bots.is_empty(),"final hit counts once")

func attack_checks() -> void:
	var pattern := Cat.Special.new()
	root.add_child(pattern)
	pattern.build(game.art)
	var events: Array[Vector3] = []
	var hits: Array[int] = []
	pattern.impact.connect(func(pos: Vector3,_r: float): events.append(pos))
	pattern.harm.connect(func(amount: int,_pos: Vector3): hits.append(amount))
	var origin := Vector3.ZERO
	var driver := Vector3(0,0,20)
	for risen: bool in [false,true]:
		events.clear()
		pattern.begin(Move.PAWS,origin,driver,risen)
		for i in 260:
			pattern.advance(DT,driver+Vector3.RIGHT*mini(30,i/4))
		check(events.size()==3 and ((events[0].x>events[2].x)==risen),"print order and expiry")
		check(hits.is_empty() and pattern.marks.is_empty(),"moving car escapes three locked prints")
	for offset: float in [-6.,0.,6.]:
		hits.clear()
		pattern.begin(Move.PULSE,origin,driver,false)
		for i in 110: pattern.advance(DT,driver)
		check(hits.is_empty(),"pulse gives full warning")
		for i in 20: pattern.advance(DT,driver+Vector3.BACK*offset)
		check(hits.size()==int(offset==0.),"both sides of pulse are safe")
	for risen: bool in [false,true]:
		for target: Vector3 in [driver,Vector3(40,0,40)]:
			hits.clear()
			pattern.begin(Move.HAND,origin,target,risen)
			for i in 213: pattern.advance(DT,target)
			check(hits.size()==int(target==driver),"single contact, bunker clips either sweep")
	pattern.free()
