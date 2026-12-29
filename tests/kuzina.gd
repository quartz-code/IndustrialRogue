extends "res://tests/director_run.gd"
## Stock PT-7 playthroughs followed by deterministic flight and module tests.
const Cat = Lab.Field.Kuzina
const Move = Cat.Special.Move
var game: Lab

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	# Simulation uses explicit ticks. Let the menu fade finish before capturing.
	for i in (4): await process_frame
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
	check(game.radio.stream==preload("res://assets/audio/kv_check.ogg"),"dispatch before rollout")
	frames(70)
	await capture("01-runway")
	frames(166)
	await capture("02-pilot")
	frames(174)
	await capture("02-roll")
	frames(210)
	check(f.seconds==0. and game.shot_camera.current and f.hp==f.max_hp,"safe introduction")
	await capture("03-title")
	frames(100)
	check(not game.radio.playing and cat.position.z==17. and cat.rig.pilot.asleep==0.,"ready for combat")
	check(game.intro<0. and game.camera.current and game.score.current.stream==game.score.VECTOR[0],"automatic handoff")
	await play(false)
	check(game.ended and f.hp==0 and not f.completed,"a stationary driver loses")
	if not await retry(): return
	await play(true)
	f = game.battle
	check(game.ended and f.completed and f.kills==1 and f.director==null,"one win without reinforcements")
	check(not FileAccess.file_exists(game.profile.path) and not game.score.active,"no settlement")
	check(game.score.current.stream==preload("res://assets/audio/kv_win.ogg") and not game.score.current.stream.loop,"victory coda")
	if not await retry(): return
	await checkpoints()
	check(game.landing!=null and game.landing.camera.current and not game.ended,"camera holds after the last hit")
	check(game.landing.rig.hull.material_overlay==null,"no hit flash on the detached hull")
	key(game,KEY_SPACE)
	check(game.ended and not game.radio.playing,"skip final radio")
	if not await retry(): return
	cat = game.battle.opponent
	for engine in [cat.Part.PORT,cat.Part.STARBOARD]:
		game.battle.strike(cat,cat.rig.hardpoints[engine].global_position,112)
	game.battle.strike(cat,cat.aim_point(),330)
	frames(3)
	check(cat.stage==2 and game.titles.grounded and not game.cleared and not game.radio.playing,"no clearance on two broken motors")

	key(game,KEY_ESCAPE)
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home","leave trial")
	unload_current_scene()
	# Audio drivers mix in real time even when --fixed-fps skips rendering.
	var until := Time.get_ticks_msec()+900
	while Time.get_ticks_msec()<until: await process_frame
	print("KUZINA checks=",checks," failed=",failures)
	quit(int(failures>0))

func retry() -> bool:
	if not press(game.hud.panel,"Ещё раз"): return false
	await scene_changed
	game = current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	frames(71)
	key(game,KEY_SPACE)
	check(not game.radio.playing and game.battle.opponent.position.z==17. and game.battle.opponent.rig.pilot.asleep==0.,"skip restores starting pose")
	var cat := game.battle.opponent as Cat
	return check(game.intro<0. and cat.stage==1 and cat.hp==cat.HULL and game.battle.kills==0,"fresh retry and intro skip")

func play(move: bool) -> void:
	var f := game.battle
	var cat := f.opponent as Cat
	var gas := KEY_NONE
	var seen := 0
	var attacks := 0
	game.view.outside = false
	for i in 4800:
		if game.ended: break
		if game.landing:
			frames(181)
			check(game.landing.rig.position.y==0. and game.radio.stream==preload("res://assets/audio/kv_reply.ogg"),"safe landing and reply")
			await capture("11-answer")
			frames(61)
			break
		var aim := game.actor.to_local(cat.aim_point())-Chassis.ZENIT.eye
		f.guns.look = Vector2(atan2(-aim.x,-aim.z),clampf(asin(aim.normalized().y),-.92,game.aim_ceiling))
		f.guns.taps = 1
		var attack := cat.special.move
		if move:
			var z := game.actor.position.z
			var keycode := gas
			if z>32. or gas==KEY_NONE: keycode = KEY_W
			elif z< -32.: keycode = KEY_S
			if gas!=keycode:
				if gas!=KEY_NONE: pedal(gas,false)
				gas = keycode
				pedal(gas,true)
		seen |= 1 << (cat.stage-1)
		if attack!=Move.NONE: attacks |= 1 << attack
		game._physics_process(DT)
	if gas!=KEY_NONE: pedal(gas,false)
	print("DRIVE ",move," hp ",f.hp," time ",snappedf(f.seconds,.01)," kills ",f.kills," travel ",game.distance," shots ",f.guns.shots," moves ",attacks," phases ",seen)
	if move:
		check(seen==7,"PT-7 reaches all three phases")
		check(game.distance>80. and f.hp>0,"evade and return fire")
		check(attacks&(1<<Move.ORBIT) and attacks&(1<<Move.LAND),"AI selects airborne and mixed attacks")

func detail(label: String, delta: Vector3) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	var cat := game.battle.opponent as Cat
	var cam := Camera3D.new()
	game.world.add_child(cam)
	cam.fov = 52.
	cam.position = cat.to_global(delta)+Vector3.UP*cat.altitude
	if label=="08-hook":
		cam.position = cat.position+Vector3(-19.,8.,-15.)
	cam.look_at(cat.position+Vector3.UP*(cat.altitude+(-.4 if label=="08-hook" else 3.86)))
	cam.make_current()
	game.hud.hide()
	game.titles.hide()
	await capture(label)
	game.camera.make_current()
	game.hud.show()
	game.titles.show()
	cam.queue_free()

func check_airframe(cat: Cat) -> void:
	var rig := cat.rig
	for i in 2:
		var cover := rig.skirts[i]
		var point := cover.to_global(Vector3(0,-.96,0))
		var outside: Vector3 = point+rig.global_basis.x*rig.SIDES[i]*4.
		var hit := cat.intersection(outside,point)
		check(cover.visible and hit.is_finite() and hit.distance_to(point)>.65,"closed wheel cover intercepts fire")
		var link := rig.extensions[i]
		var arm := cat.Part.ARM_L+i
		var joint := rig.hardpoints[arm]
		check(joint.to_global(Vector3.FORWARD*.5).is_equal_approx(link.to_global(Vector3.BACK*.5))
			and link.to_global(Vector3.FORWARD*.5).is_equal_approx(rig.rotors[i].global_position),"continuous arm to rotor")
		var ray := cat.intersection(link.global_position+Vector3.UP*9.,link.global_position)
		var hp := rig.integrity[arm]
		if ray.is_finite(): cat.receive(ray,1)
		check(rig.integrity[arm]==hp-1,"outer link shares hydraulic damage")

func checkpoints() -> void:
	var f := game.battle
	var cat := f.opponent as Cat
	var pattern := cat.special
	var rig := cat.rig
	for i in 3:
		check(game.score.VECTOR[i].loop and is_equal_approx(game.score.VECTOR[i].loop_offset,game.KUZINA_INTRO if i==0 else 0.),"loop offset "+str(i))
	check(game.rotor_audio.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"propeller loop")
	check(rig.wheels.size()==6 and rig.blades.size()==8 and rig.guns.size()==3,"6x6, two rotors, three turrets")
	var head := rig.to_local(rig.pilot._head.global_position)
	check(cat.SHAPES[2].has_point(head) and head.y>4.5,"pilot seated inside canopy above controls")
	for cover in rig.skirts: check(not cover.visible,"wheel covers stowed on ground")
	await detail("04-truck",Vector3(10.,6.5,17.))
	key(game,KEY_F1)
	frames(73)
	check(pattern.move==Move.WIND and rig.spread>.95,"unfold during windup")
	await capture("05-wind")
	key(game,KEY_F2)
	check(cat.requested==Move.CUT and pattern.move==Move.WIND,"non-interrupting queue")
	frames(104)
	check(pattern.move==Move.CUT,"cut next")
	f.strike(cat,cat.aim_point(),530)
	check(cat.stage==2 and f.kills==0 and cat.takeoff>0. and pattern.move==Move.NONE,"takeoff cancels ground attack")
	# Non-looping audio runs in real time. Pause before screenshot I/O.
	frames(1)
	check(game.cleared and game.radio.stream==preload("res://assets/audio/kv_clear.ogg"),"clearance at takeoff")
	key(game,KEY_ESCAPE)
	var frozen := cat.takeoff
	frames(1)
	await physics_frame
	await physics_frame
	frames(60)
	check(cat.takeoff==frozen and game.score.current.stream_paused and game.rotor_audio.stream_paused,"pause freezes flight and score")
	check(game.radio.stream_paused,"pause freezes clearance")
	key(game,KEY_ESCAPE)
	frames(89)
	await capture("06-liftoff")
	frames(60)
	check(cat.takeoff==0. and cat.altitude>7. and game.score.current.stream==game.score.VECTOR[1],"flight music and height")
	check(rig.wheels[0].position.y>2. and rig.rpm==1.,"gear retracted")
	check(not cat.intersection(cat.position+Vector3(0,1,16),cat.position+Vector3(0,1,-16)).is_finite(),"drive underneath")
	check_airframe(cat)
	await detail("07-air",Vector3(8.,-.15,22.))
	key(game,KEY_F2)
	frames(141)
	check(pattern.latched and game.actor.position.y>2.,"magnet lifts driver")
	await detail("08-hook",Vector3(23.,-2.,14.))
	var hit := cat.intersection(game.actor.position+Vector3.UP*1.6,rig.winch.global_position)
	check(hit.is_finite(),"winch within ray")
	check(f.use_ability(1,game.actor.position),"pulse is in reach")
	check(pattern.move==Move.NONE and game.actor.position.y==0.,"pulse releases driver")
	key(game,KEY_F2)
	frames(105)
	var midpoint := pattern.cable.global_position
	var ray := cat.intersection(midpoint+Vector3.RIGHT*14.,midpoint)
	var prior := cat.hp
	f.strike(cat,ray,4)
	check(ray.is_finite() and cat.hp==prior and pattern.move==Move.NONE and game.actor.position.y==0.,"severing cable releases car")
	game.actor.position = Vector3(0,0,9)
	key(game,KEY_F3)
	frames(8)
	check(pattern.cargo!=null,"magnet picks up existing container")
	game.actor.position.x = 13.
	frames(143)
	check(pattern.depot.size()==3 and pattern.cargo==null,"cargo stays as cover")
	check(not pattern.clear_shot(Vector3.ZERO,Vector3(0,0,20)),"new cover blocks fire")
	key(game,KEY_F5)
	frames(60)
	check(pattern.missiles.size()==5 and pattern.next_bomb==0,"bomb warning before first impact")
	frames(116)
	check(pattern.next_bomb==5,"five successive impacts")
	f.hp = f.max_hp
	key(game,KEY_F4)
	frames(120)
	check(pattern.move==Move.DOWN and f.hp<f.max_hp,"downwash damages at locked point")
	game.actor.position = Vector3(0,0,31)
	f.hp = f.max_hp
	f.strike(cat,cat.aim_point(),700)
	frames(115)
	check(cat.stage==3 and game.score.current.stream==game.score.VECTOR[2] and game.alarms.intensity>.5,"final stage music")
	await detail("09-touch",Vector3(14.,6.,20.))
	frames(25)
	check(cat.altitude<1.,"wheels touch down")
	check(f.kills==0 and not f.completed,"one continuous health bar")
	# Damage the engine with a ray while the craft is actually in flight.
	key(game,KEY_F5)
	frames(147)
	check(cat.altitude>5.,"airborne before loss of engines")
	for i in [cat.Part.PORT,cat.Part.STARBOARD]:
		var aim := rig.hardpoints[i].global_position
		var point := cat.intersection(aim+Vector3.UP*10.,aim)
		check(point.is_finite(),"engine ray")
		f.strike(cat,point,108)
		check(rig.alive(i) and rig.integrity[i]==4,"partial engine damage")
		f.strike(cat,point,4)
		check(not rig.alive(i),"each engine disables independently")
		if i==cat.Part.PORT:
			frames(33)
			check(cat.bank>.13 and cat.altitude<8.6 and rig.rotors[0].global_position.y<rig.rotors[1].global_position.y,"loss of lift and bank")
			check(not rig.wakes[0].visible and rig.wakes[1].visible,"only active rotor has a trail")
			await detail("10-engine",Vector3(10.,1.5,23.))
	var open := rig.spread
	frames(8)
	check(rig.rpm>0. and rig.spread==open,"brake before folding blades")
	frames(70)
	check(rig.rpm==0. and not rig.skirts[0].visible,"wheels deployed after engine failure")
	check(cat.grounded and cat.altitude==0. and cat.engines()==0,"forced landing")
	for index in [cat.Part.WINCH,cat.Part.TWIN,cat.Part.ARM_L]:
		f.strike(cat,rig.hardpoints[index].global_position,cat.Rig.DURABILITY[index])
		check(not rig.alive(index),"module "+cat.Rig.LABELS[index])
	check(not cat._available(Move.HOOK) and not cat._available(Move.ORBIT),"module gating")
	f.hp = f.max_hp
	key(game,KEY_F5)
	frames(6)
	check(pattern.move==Move.BURST,"ground-only drills after forced landing")
	frames(146)
	check(pattern.move==Move.NONE,"burst ends")
	f.strike(cat,cat.aim_point(),9999)
	f.strike(cat,cat.aim_point(),9999)
	check(f.kills==1 and f.completed and f.bots.is_empty(),"final hit counts once")
