extends "res://tests/director_run.gd"
## Real menu, manual PT-7, two complete duels. Drills use a common start line
## so that timing, clearance, occlusion and module hits can also be compared.
const Cat = Lab.Field.Shustrik
const Move = Cat.Move
const START := Vector3(0,0,17)
const DRIVER := Vector3(0,0,42)
var game: Lab
var cat: Cat
var damage_events := 0

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	for i in 3: await process_frame
	RenderingServer.force_draw()
	var out := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(out)==OK,out)
	print(label)

func detail(label: String, look: Vector3, offset: Vector3) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	var eye := Camera3D.new()
	game.world.add_child(eye)
	eye.fov = 49.
	eye.position = look+offset
	eye.look_at(look)
	eye.make_current()
	game.hud.hide()
	game.titles.hide()
	await capture(label)
	game.camera.make_current()
	game.hud.show()
	game.titles.show()
	eye.queue_free()

func frames(count: int) -> void:
	for i in count:
		game._physics_process(DT)
		game.hud._process(DT)
		game.hud.gauges._process(DT)

func ready_lab() -> void:
	game = current_scene as Lab
	game.set_physics_process(false)
	await physics_frame
	cat = game.battle.opponent as Cat
	game.battle.hurt.connect(func(_point: Vector3): damage_events += 1)
	check(cat and game.titles.shustrik and game.battle.bots.size()==1,"third cat in isolated duel")

func exercise() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	if not press(current_scene.hud.panel,"Полигон 09  /  Боссы"): return
	await capture("01-menu")
	if not press(current_scene.hud.panel,"Шустрик «Молния»"): return
	await scene_changed
	await ready_lab()
	for i in 3:
		var cue := game.score.LIGHTNING[i] as AudioStreamOggVorbis
		var offset := game.SHUSTRIK_INTRO if i==0 else 0.
		var bars := 32 if i==2 else 16
		check(cue.loop and is_equal_approx(cue.loop_offset,offset) and cue.bpm==172. and cue.bar_beats==4 and
			absf(cue.get_length()-offset-bars*240./172.)<.01,"complete musical bars in phase "+str(i+1))
	frames(52)
	await capture("02-pilot")
	frames(76)
	await capture("03-controls")
	frames(174)
	await capture("04-title")
	check(game.shot_camera.current and cat.clock==0. and game.battle.seconds==0.,"no damage or input during introduction")
	frames(85)
	check(game.intro<0. and game.camera.current and cat.position==START,"taxi ends on the start line")
	await detail("05-buggy",cat.position+Vector3.UP*1.52,Vector3(6.,2.26,9.35))
	await play(false)
	check(game.ended and game.battle.hp==0 and not game.battle.completed,"stationary driver loses")
	check(not game.score.current.playing and not game.score.outgoing.playing,"defeat stops both music players")
	if not await retry(): return
	await play(true)
	check(game.shutdown and game.battle.completed and game.battle.kills==1 and not game.battle.director,"stock PT-7 victory")
	check(not game.score.active and game.score.current.stream==preload("res://assets/audio/sh_stop.ogg")
		and not game.score.current.stream.loop,"victory chord only once")
	check(not FileAccess.file_exists(game.profile.path),"no profile settlement")
	if not game.shutdown:
		quit(1)
		return
	frames(96)
	await capture("06-shutdown")
	check(game.shutdown.rig.warning.visible and game.shutdown.camera.current,"shutdown indicator")
	frames(101)
	check(game.ended,"automatic end")
	check(not game.score.current.playing and not game.score.outgoing.playing,"no music in results")
	if not await retry(): return
	await drills()
	await counter()
	modules()
	if not game.shutdown:
		quit(1)
		return
	key(game,KEY_SPACE)
	check(game.ended,"skip shutdown")
	if not await retry(): return
	key(game,KEY_ESCAPE)
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home","return to menu")
	unload_current_scene()
	await create_timer(.48).timeout
	print("SHUSTRIK checks=",checks," failed=",failures)
	quit(int(failures>0))

func retry() -> bool:
	if not press(game.hud.panel,"Ещё раз"): return false
	await scene_changed
	await ready_lab()
	frames(17)
	# Scene fade runs in the idle loop, unlike the explicit physics ticks.
	if not OS.get_cmdline_user_args().is_empty():
		for i in 15: await process_frame
	key(game,KEY_SPACE)
	check(game.score.current.stream==game.score.LIGHTNING[0] and not game.score.outgoing.playing,"retry uses first music cue")
	return check(game.intro<0. and cat.hp==cat.HULL and cat.stage==1 and cat.charge==2 and
		cat.position==START and cat.special.move==Move.NONE and cat.special.pin_hp[0]==0 and game.battle.kills==0,"clean restart")

func aim_at(point: Vector3) -> void:
	var local := game.actor.to_local(point)-Chassis.ZENIT.eye
	game.battle.guns.look = Vector2(atan2(-local.x,-local.z),clampf(asin(local.normalized().y),-.92,game.aim_ceiling))
	game.battle.guns.taps = 1

func play(moving: bool) -> void:
	seed(812)
	game.view.outside = false
	var gas := KEY_NONE
	var stages := 0
	var attacks := 0
	var f := game.battle
	for i in 4600:
		if game.ended or game.shutdown: break
		aim_at(cat.aim_point())
		if moving:
			var code := gas
			if game.actor.position.z>32. or gas==KEY_NONE: code = KEY_W
			elif game.actor.position.z< -32.: code = KEY_S
			if gas!=code:
				if gas!=KEY_NONE: pedal(gas,false)
				gas = code
				pedal(gas,true)
		if not (stages & (1<<(cat.stage-1))):
			check(game.score.current.stream==game.score.LIGHTNING[cat.stage-1] and game.score.current.playing,
				"music follows hull phase "+str(cat.stage))
			if cat.stage==2:
				var blend := game.score.fade
				key(game,KEY_ESCAPE)
				frames(3)
				check(blend>0. and game.score.fade==blend and game.score.current.stream_paused and
					game.score.outgoing.stream_paused,"pause preserves the crossfade")
				key(game,KEY_ESCAPE)
		stages |= 1<<(cat.stage-1)
		attacks |= 1<<cat.special.move
		game._physics_process(DT)
	if gas!=KEY_NONE: pedal(gas,false)
	print("DRIVE ",moving," hp ",f.hp," time ",snappedf(f.seconds,.01)," kills ",f.kills," travel ",game.distance," shots ",f.guns.shots," phases ",stages," moves ",attacks)
	check(stages==7 and (attacks & (1<<Move.BOLT))!=0,"natural final lightning run")
	if moving: check(game.distance>80. and f.hp>0,"evade and return fire")

func stage_move(index: int) -> void:
	cat._rest(.2)
	cat._side = 1.
	cat.charge = 2
	cat.rotation.y = 0.
	cat.position = START
	game.actor.position = DRIVER
	game.actor.rotation.y = 0.
	if index==6:
		cat.position.z = -49.
		game.actor.position.z = -24.
	game.handling.reset(game.actor)
	game.battle.hp = game.battle.max_hp
	game.battle.safe = 0.
	game.battle.guns.look = Vector2(0,-.08)
	damage_events = 0
	key(game,KEY_F1+index as Key)
	frames(1)
	check(cat.special.move==cat.DRILLS[index],"drill "+str(index+1))

func drills() -> void:
	var s := cat.special
	game.view.outside = true
	for index in 8:
		stage_move(index)
		var peak := 0.
		var first := 0.
		var second := 0.
		var hit := 0.
		var clear := true
		var reverse := false
		for i in 330:
			if s.move==Move.NONE: break
			frames(1)
			peak = maxf(peak,cat.speed.length())
			if s.pin_hp[0]>0 and first==0.: first = s.elapsed
			if s.pin_hp[1]>0 and second==0.: second = s.elapsed
			if damage_events>0 and hit==0.:
				hit = s.elapsed
				reverse = cat.speed.dot(cat.basis.z)<-1.
			for box in cat.covers:
				if box.grow(cat.clearance).has_point(cat.position): clear = false
			if i==72 and index==0: await capture("07-rail")
			if i==36 and index==1:
				check(cat.charge==1,"one section spent")
				key(game,KEY_F8)
				check(cat.requested==Move.BOLT and s.move==Move.STEP,"F8 queues without interrupt")
			if i==141 and index==2: await detail("07-turn",DRIVER+Vector3.UP*1.1,Vector3(19.,9.,10.))
			if i==83 and index==3:
				await capture("07-warning")
				await detail("08-fence",DRIVER+Vector3.UP,Vector3(4.,14.,14.))
			if i==153 and index==3: await detail("09-pulse",DRIVER+Vector3.UP,Vector3(4.,14.,14.))
			if i==80 and index==4: await detail("09-sweep",DRIVER+Vector3.FORWARD*7.,Vector3(-14.,19.,15.))
			if i==101 and index==5: await detail("10-sling",DRIVER+Vector3.BACK*6.,Vector3(13.,12.,8.))
			if i==84 and index==6:
				check(cat.charge==0,"two sections spent on recoil")
				await detail("11-recoil",cat.position+Vector3.UP,Vector3(12.,7.,6.))
			if i==92 and index==7:
				check(cat.charge==1 and game.titles.pin_index==1,"one pivot left")
				await detail("12-bolt",DRIVER+Vector3.FORWARD*7.,Vector3(-6.,29.,16.))
			if i==157 and index==7:
				check(cat.charge==0,"second pivot spends remaining section")
				await detail("12-bolt-exit",DRIVER+Vector3.FORWARD*5.,Vector3(-3.,29.,11.))
		print("F",index+1," peak ",snappedf(peak*3.6,.1)," hits ",damage_events," at ",snappedf(hit,.01))
		check(peak<=47.82 and clear and s.move==Move.NONE,"bounded travel, cover and recovery")
		check(damage_events==(0 if index==6 else 1),"one damage event F"+str(index+1))
		check(s.pin_hp[0]+s.pin_hp[1]==0 and s.effects.used==0,"no lingering pins or arcs")
		if index==2: check(reverse,"rail shot in reverse")
		if index==3: check(first>0. and first<second and absf(hit-second-1.5)<=DT+.001,"1.5 second fuse")
		if index==7: check(peak>47.5,"172 km/h burst")
	# Hide behind a real bunker after the lock. The line stops at the near wall.
	check(not s.on_line(Vector3(25,0,34),Vector3(25,0,11),s.clip(Vector3(25,0,11),Vector3(25,0,48)),2.),"solid cover stops attack")
	check(s.on_line(Vector3(0,0,2.),Vector3.LEFT*10.,Vector3.RIGHT*10.,s.ARC_RADIUS) and
		not s.on_line(Vector3(0,0,2.01),Vector3.LEFT*10.,Vector3.RIGHT*10.,s.ARC_RADIUS),"fence boundary")
	# React only once the second post lights up.
	stage_move(3)
	frames(64)
	pedal(KEY_W,true)
	frames(103)
	pedal(KEY_W,false)
	check(damage_events==0 and game.actor.position.distance_to(DRIVER)>2.,"stock acceleration clears fence")

func counter() -> void:
	var s := cat.special
	game.view.outside = false
	stage_move(7)
	frames(108)
	check(s.move==Move.BOLT and s.pin_hp[1]>0,"second post in cockpit")
	await capture("13-target")
	key(game,KEY_ESCAPE)
	var frozen := s.elapsed
	frames(16)
	check(s.elapsed==frozen and game.titles.pin_index==-1,"pause freezes attack and hides indicator")
	await capture("14-pause")
	key(game,KEY_ESCAPE)
	var hp := cat.hp
	var shots := game.battle.guns.shots
	for i in 30:
		if s.pin_hp[1]==0: break
		aim_at(s.route.pins[1]+s.TIP)
		frames(1)
		if i==5: await capture("15-aim")
	print("SECOND PIN shots ",game.battle.guns.shots-shots," time ",s.elapsed)
	check(s.pin_hp[1]==0 and cat.hp==hp and game.battle.guns.shots>=shots+3,"real PT-7 breaks second pin only")
	check(game.titles.pin_index==-1,"marker removed on break")
	for i in 28:
		if s.slipping: break
		frames(1)
	check(s.slipping and s.drift.dot(s.route.lateral)<-1.,"failed pivot retains tangent")
	frames(12)
	await detail("16-slip",DRIVER+Vector3.FORWARD*2.,Vector3(0.,27.,20.))
	frames(68)
	check(damage_events==0 and s.move==Move.NONE,"no late shot after drift")
	stage_move(5)
	frames(42)
	game.battle.strike(cat,s.route.pins[0]+s.TIP,s.PIN_HP)
	frames(33)
	check(s.slipping and s.drift.dot(s.route.axis)>5.,"early break loses grip at the turn")
	stage_move(3)
	frames(71)
	var post := s.route.pins[0]+s.TIP
	game.battle.strike(cat,post,s.PIN_HP)
	check(s.move==Move.NONE and cat.hp==hp and s.effects.used==0,"breaking circuit cancels discharge")
	stage_move(5)
	frames(38)
	game.battle.strike(cat,cat.aim_point(),510)
	check(cat.stage==2 and s.move==Move.NONE and s.pin_hp[0]==0,"phase change cleans up")

func modules() -> void:
	var f := game.battle
	stage_move(6)
	frames(64)
	for i in [Cat.Part.RIGHT,Cat.Part.BATTERY,Cat.Part.LEFT]:
		var aim := cat.rig.hardpoints[i].global_position
		var point := cat.intersection(aim+Vector3.UP*8.,aim)
		check(point.is_finite(),"module contact "+str(i))
		var limit: int = Cat.Rig.DURABILITY[i]
		f.strike(cat,point,limit-4)
		check(cat.rig.alive(i) and cat.rig.integrity[i]==4,"last four module hp")
		f.strike(cat,point,4)
		check(not cat.rig.alive(i),"broken module")
		if i==Cat.Part.BATTERY:
			check(cat.charge==0 and cat.special.move==Move.NONE and not cat._available(Move.SLING),"no recoil or tether")
			frames(90)
			check(cat.charge==0 and cat.special.move==Move.CUT,"mechanical fallback")
		if i==Cat.Part.RIGHT:
			check(not cat._available(Move.FENCE) and not cat._available(Move.RECOIL) and cat._guns()==1,"one gun")
			stage_move(4)
			frames(45)
			check(cat.special.gun==Cat.Part.LEFT and cat.special.pin_hp[0]>0,"sweep with the remaining rail")
	f.strike(cat,cat.aim_point(),9999)
	check(f.kills==1 and f.completed and f.bots.is_empty(),"both rails disabled, victory only once")
