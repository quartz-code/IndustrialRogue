extends "res://tests/director_run.gd"
## Put each boss on either side of the threshold, then use the real PT-7.
## Optional captures use the in-game cameras and HUD, including both endings.
var lab: Lab
var heard: Array[String] = []

func frames(n: int) -> void:
	for i in n: lab._physics_process(DT)

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await process_frame
	RenderingServer.force_draw()
	var name := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(name)==OK,name)

func aim(point: Vector3) -> void:
	var offset := lab.actor.to_local(point)-Chassis.ZENIT.eye
	lab.battle.guns.look = Vector2(atan2(-offset.x,-offset.z),asin(offset.normalized().y))

func fire(point: Vector3) -> void:
	var count := lab.battle.guns.shots
	for i in 12:
		aim(point)
		lab.battle.guns.taps = 1
		frames(1)
		if lab.battle.guns.shots>count: break
	check(lab.battle.guns.shots==count+1,"one PT-7 shot")

func regent() -> void:
	var f := lab.battle
	var guard := f.opponent as Lab.Field.Regent
	var crown := guard.rig.diadem
	guard.hp = 260
	frames(23)
	var angle := guard.rig.coronation
	key(lab,KEY_ESCAPE)
	frames(12)
	check(guard.rig.coronation==angle,"pause holds the opening diadem")
	key(lab,KEY_ESCAPE)
	frames(33)
	check(guard.rig.rays[6].visible and guard.rig.coronation==1.,"all seven rays deploy")
	await capture("01-regent-rage")
	guard.hp = 53
	frames(1)
	check(not guard.fuse.visible,"no early Regent finish")
	guard.hp = 52
	aim(guard.fuse.global_position)
	frames(1)
	check(guard.fuse.visible,"Regent block live at 10 percent")
	await capture("02-regent-target")
	fire(guard.fuse.global_position)
	if not check(f.precision and lab.fall!=null and not f.introduced,"shoot the throne fuse"): return
	check(crown.get_parent()==lab.fall.crown and f.kills==1,"original crown preserved")
	var clock := f.seconds
	frames(8)
	check(lab.hit_stop>0. and lab.fall.elapsed==0.,"brief hold on precise hit")
	await capture("03-finish")
	frames(56)
	check(lab.fall.crown.position.y>lab.fall.origin.y,"diadem goes airborne")
	await capture("04-crown")
	frames(41)
	check(not lab.fall.modules.parts[0].mount.visible and lab.fall.flash.light_energy>0.,"throne bursts")
	await capture("05-throne")
	frames(75)
	check(lab.fall.crown.position.is_equal_approx(lab.fall.landing),"diadem settles")
	await capture("06-defeat")
	frames(30)
	check(f.introduced and lab.fall==null and not f.precision and lab.intro>=0.,"automatic handoff")
	check(lab.actor.visible and f.seconds==clock and f.hp==f.max_hp,"no danger during film")
	check(lab.exhaust.debris.pieces.is_empty(),"no wreckage after handoff")

func pilot() -> void:
	var f := lab.battle
	var boss := f.director
	var cabin := boss.rig.cabin
	key(lab,KEY_SPACE)
	lab.actor.position = Vector3(0,0,7)
	aim(boss.position+Vector3.UP*7.)
	boss.hp = 700
	frames(47)
	check(boss.stage==2 and heard.count("land")==2,"front and rear hydraulic locks")
	await capture("07-paws")
	boss.hp = 109
	frames(51)
	check(not boss.fuse.visible and heard.count("dash")==2,"two turbine ignitions")
	await capture("08-turbines")
	boss.hp = 108
	aim(boss.fuse.global_position)
	frames(1)
	check(boss.fuse.visible,"machine block live at 10 percent")
	await capture("09-machine-target")
	fire(boss.fuse.global_position)
	if not check(f.precision and lab.escape!=null,"shoot the BM-09 fuse"): return
	check(cabin.get_parent()==lab.escape.pod,"same pilot and cabin")
	frames(30)
	await capture("10-release")
	frames(40)
	await capture("11-ignition")
	frames(48)
	check(lab.escape.pod.position.y>lab.escape.origin.y+8.,"pilot above the wreck")
	await capture("12-eject")
	frames(29)
	check(lab.escape.flash.light_energy>0. and lab.exhaust.debris.pieces.size()>=4,"chassis bursts after evacuation")
	await capture("13-blast")
	frames(50)
	await capture("14-safe")
	frames(45)
	check(lab.ended and f.completed and f.kills==2 and not lab.score.active,"exactly two kills")
	check(not FileAccess.file_exists(lab.profile.path),"no profile settlement")

func airborne_defeat() -> void:
	var game := Lab.new()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	f.strike(f.opponent,Vector3.ZERO,9999)
	game._physics_process(DT)
	key(game,KEY_SPACE)
	var boss := f.director
	boss.hp = 700
	for i in 200:
		game._physics_process(DT)
		if boss.airborne and boss.position.y>5.: break
	check(boss.airborne and boss.position.y>5.,"airborne defeat setup")
	var gun := boss.modules.parts[0]
	f.strike(boss,gun.mount.to_global(gun.bounds.get_center()),72)
	check(not gun.active(),"first launcher lost before defeat")
	f.strike(boss,boss.position,9999)
	check(game.escape and not f.precision and game.escape.altitude>5.,"regular defeat in flight")
	for i in 151: game._physics_process(DT)
	check(is_zero_approx(game.escape.rig.global_position.y),"wreck returns to ground")
	check(not gun.mount.visible and game.escape.pod.global_position.y>20.,"detached gun stays off, pilot clears chassis")
	key(game,KEY_ESCAPE)
	check(game.ended and f.completed,"skip escape after the blast")
	game.queue_free()

func exercise() -> void:
	seed(812)
	lab = Lab.new()
	lab.trial = Lab.Field.Trial.SUCCESSION
	root.add_child(lab)
	lab.set_physics_process(false)
	await physics_frame
	lab.view.outside = false
	lab.foley.played.connect(func(id: String): heard.append(id))
	key(lab,KEY_SPACE)
	await create_timer(.24).timeout
	await regent()
	if lab.battle.introduced:
		heard.clear()
		await pilot()
	lab.score.stop()
	lab.foley.stop()
	lab.queue_free()
	await airborne_defeat()
	var until := Time.get_ticks_msec()+380
	while Time.get_ticks_msec()<until: await process_frame
	print("FINISHERS checks=",checks," failed=",failures)
	quit(int(failures>0))
