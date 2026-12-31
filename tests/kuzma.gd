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
	var landed: Array[Vector3] = []
	var record := func(_a: Vector3,b: Vector3): landed.append(b)
	k.salvo.connect(record)
	step(116)
	var locks := k.salvo_points.duplicate()
	check(k.dots.size()==4 and k.dots.all(func(d: MeshInstance3D): return d.visible),"four warnings before the first shot")
	await capture("03-guns")
	check(k.winding_up and k.brace>.8,"spades planted")
	step(43)
	check(f.hp==f.max_hp and k.rounds.shots[0].visible,"no damage while first shot is airborne")
	step(11)
	check(f.hp<f.max_hp,"parked driver hit on impact")
	step(36)
	check(landed==locks,"entire rake follows the four locked positions")
	k.salvo.disconnect(record)
	game.view.outside = false
	tap(KEY_F2)
	transfer()
	check(k.lift==1. and k.socket.visible,"rail lock exposed")
	await capture("04-rail")
	check(not k.cut.striking and k.beams.all(func(b: MeshInstance3D): return not b.visible),"no fire during transfer")
	var pose := game.camera.global_transform
	game.camera.look_at(k.socket.global_position)
	check(game.titles.lock_direction(game.camera)==Vector2.ZERO,"no prompt over a centred lock")
	game.camera.rotate_y(PI*.59)
	check(game.titles.lock_direction(game.camera)==Vector2.RIGHT,"offscreen lock on the right")
	game.titles.canvas.queue_redraw()
	await capture("04a-turn")
	game.camera.rotate_y(-PI*1.18)
	check(game.titles.lock_direction(game.camera)==Vector2.LEFT,"offscreen lock on the left")
	# With the pivot still visible near the right edge, the front X is cut off.
	var area := game.camera.get_viewport().get_visible_rect()
	game.camera.global_basis = Basis.IDENTITY
	var near_edge := game.camera.project_position(area.position+area.size*Vector2(.905,.5),10.)
	game.camera.global_position += k.socket.global_position-near_edge
	check(game.titles.lock_direction(game.camera)==Vector2.RIGHT,"warn when the near face is clipped")
	game.camera.global_transform = pose
	# Climbing now takes the walker to the far end of the mill, beyond
	# the starter gun's 32 m range. Close the distance before aiming.
	pedal(KEY_W,true)
	for j in 160:
		step(1)
		if game.actor.position.distance_to(k.socket.position)<27.: break
	pedal(KEY_W,false)
	check(game.actor.position.distance_to(k.socket.position)<27.,"drive within PT-7 range")
	for i in 16:
		shoot(k.socket.position)
		if k.jam>0.: break
	check(k.jam>0. and k.rail_hit and f.guns.shots>0,"PT-7 breaks the lock")
	check(game.titles.lock_direction(game.camera)==Vector2.ZERO,"destroyed lock stays hidden")
	step(48)
	check(k.lift==0. and k.jam>0.,"fall and stagger")
	tap(KEY_F3)
	game.battle.guns.look = Vector2(0.,.39)
	var sounds: Array[String] = []
	var listen := func(id: String): sounds.append(id)
	game.foley.played.connect(listen)
	for i in 270:
		step(1)
		if k.cycle>0.: break
	check(sounds.count("claw")==1,"rail landing preserves a single directional warning")
	game.foley.played.disconnect(listen)
	step(13)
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
	for i in 90:
		if k.rig.gait.sliding: break
		step(1)
	step(10)
	check(k.rig.gait.sliding and k.rig.gait.planted==0,"ram glides without running step sequence")
	check(game.effects._batches[game.effects.Kind.TRACK].visible_instance_count>0,"skates cut the floor")
	step(44)
	check(k.position.distance_to(from)>1. and not k.rig.gait.sliding,"lunge travels and brakes")
	tap(KEY_F1)
	step(5)
	f.strike(k,k.rig.guns[0].to_global(Vector3(0,0,3)),80)
	check(not k.rig.guns[0].visible and k.modules.gun_count()==1,"detachable cannon")
	k._rake(Vector3(23.,0.,48.),Vector3.RIGHT*12.,k.WIDTHS[0])
	check(k.salvo_points[1]==Vector3(23.,0.,48.),"remaining cannon covers the driver")
	check(k.salvo_points.all(func(p: Vector3): return absf(p.x)+absf(p.z)<=75.),"all locks inside the chamfered walls")
	f.strike(k,k.position,9999)
	step(97)
	check(game.finale>0. and game.pod.position.y>game.wreck.position.y+7.,"winch rescue")
	check(game.shot.global_position.y<Trial.Rig.DECK-3. and absf(game.shot.global_position.x)<23.,"rescue camera clears rails and furnaces")
	check(game.shot.is_position_in_frustum(game.pod.global_position),"winch keeps pilot in frame")
	await capture("09-escape")
	step(48)
	check(absf(game.pod.position.x)<=5. and is_equal_approx(game.pod.position.y,Trial.Rig.DECK) and game.shot.is_position_in_frustum(game.pod.global_position),"capsule rises between the rails")
	await capture("10-winch")
	step(42)
	check(game.ended and f.completed and f.kills==1 and not game.score.active,"victory")
	check(not FileAccess.file_exists(game.profile.path),"no profile settlement")
	if not press(game.hud.panel,"Ещё раз"): return
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	tap(KEY_SPACE)
	check(game.camera.current and game.battle.boss.modules.gun_count()==2,"fresh retry")
	interrupt_transfer()
	tap(KEY_ESCAPE)
	if not press(game.hud.panel,"Главное меню"): return
	await scene_changed
	check(current_scene.page=="home","exit")
	unload_current_scene()
	await create_timer(.48).timeout
	suspension()
	await weapons()
	await journeys()
	print("KUZMA checks=",checks," failed=",failures)
	quit(int(failures>0))

# Inspect world contacts, not just the normalized animation timer. The
# back four must still hold the wall when the front hooks take the load.
func transfer() -> void:
	var k := game.battle.boss
	var rig := k.rig
	var wall: Dictionary[int,Vector3] = {}
	var rails := 0
	var seated := false
	var supported := true
	var wall_frames := 0
	var rail_frames := 0
	for frame in 270:
		step(1)
		var contacts := rig.gait.planted
		if contacts:
			for i in 8:
				if not (contacts & (1<<i)): continue
				var tip := rig.to_global(rig.feet[i])
				if tip.z< -52.5 and tip.y>7. and tip.y<15.:
					wall[i] = tip
					wall_frames += 1
				elif is_equal_approx(tip.y,Trial.Rig.DECK):
					var track := 12.4 if i%4 in [0,3] else 17.4
					if is_equal_approx(absf(tip.x),track): rails |= 1<<i
			if rails: rail_frames += 1
		if k.position.y>k.FLOOR and wall.size()<2: supported = false
		if wall.size()==4 and rails==0:
			for i: int in wall:
				if rig.to_global(rig.feet[i]).distance_to(wall[i])>.001: supported = false
		if wall.size()==4 and (rails & 17)==17 and k.position.y>k.FLOOR+4.: seated = true
		if k.lift==1.: break
	check(wall_frames==4 and wall.size()==4 and supported,"rear claws hold extractor uprights throughout the pull")
	check(seated and rails==255 and rail_frames>=4,"both front hooks catch before the staggered transfer of all eight shoes")

func interrupt_transfer() -> void:
	var k := game.battle.boss
	tap(KEY_F2)
	for frame in 270:
		step(1)
		if k.rig.to_global(k.rig.feet[0]).y>=Trial.Rig.DECK-.001: break
	check(k.lift>0. and k.lift<1. and k.rig.to_global(k.rig.feet[3]).z< -52.5,"mixed wall and rail support before interruption")
	k.crush()
	step(1)
	check(k.rig.gait.dropping and not k.socket.visible,"interrupt releases hooks instead of completing the transfer")
	step(40)
	var grounded := true
	for tip: Vector3 in k.rig.feet:
		if absf(k.rig.to_global(tip).y)>.001: grounded = false
	check(grounded and k.stagger>0. and k.lift==0. and k.cycle==0.,"all eight shoes land and no shot leaks from the abandoned climb")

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

# Inspect the actual muzzle axes in world space, not just stored aim points.
func weapons() -> void:
	var boss := Trial.Field.Kuzma.new()
	root.add_child(boss)
	boss.position = Vector3(0,boss.FLOOR,-15.)
	boss.deploy(Trial.Rig.Art.new(),3,1)
	var hits: Array[int] = []
	var shots: Array[Vector3] = []
	var marks: Array[Vector3] = []
	boss.markers.harm.connect(func(n: int,_at: Vector3): hits.append(n))
	boss.salvo.connect(func(a: Vector3,_b: Vector3): shots.append(a))
	boss.crash.connect(func(p: Vector3,_r: float): marks.append(p))
	var driver := Vector3(-2,0,-12)
	var aligned := true
	var previous := 0
	var last_launch := 0
	for frame in 226:
		boss.advance(DT,driver,Vector3.RIGHT*8.,0.)
		if shots.size()>previous:
			var gun := previous%2
			var axis := boss.rig.guns[gun].global_basis.z.normalized()
			var muzzle := boss.rig.muzzle(gun)
			var forward := muzzle.direction_to(boss.salvo_points[previous])
			aligned = aligned and shots.back().is_equal_approx(muzzle) and axis.dot(forward)>.99998
			aligned = aligned and marks.size()==previous and boss.rounds.shots[previous].visible
			previous += 1
			last_launch = frame
		if shots.size()>marks.size() and frame-last_launch>0:
			var i := marks.size()
			var at := boss.rounds.shots[i].position
			var line := Geometry3D.get_closest_point_to_segment(at,shots[i],boss.salvo_points[i])
			aligned = aligned and at.distance_to(line)<.001
	check(aligned and previous==4,"bore, moving projectile and committed mark agree on all four shots")
	check(marks==boss.salvo_points and hits==[33],"damage at arrival, no instant hitscan")
	boss.drill(1,driver)
	for i in 180:
		boss.advance(DT,driver,Vector3.ZERO,0.)
		if boss.rounds.shots[0].visible: break
	boss.hp = boss.hull*3/4
	boss.advance(DT,driver,Vector3.ZERO,0.)
	check(boss.stage==2 and boss.rounds.marks[0].visible,"flight and warning survive an HP transition")
	for i in 12: boss.advance(DT,driver,Vector3.ZERO,0.)
	check(marks.size()==5 and not boss.rounds.marks[0].visible,"last shell lands during transfer")
	boss.drill(2,Vector3.ZERO)
	for i in 300:
		boss.advance(DT,Vector3.ZERO,Vector3.ZERO,0.)
		if boss.cycle>1.1: break
	check(boss.lift==1. and boss.cut.drawing and not boss.cut.burning,"both diagonals telegraphed on rails")
	aligned = true
	hits.clear()
	for i in 90:
		boss.advance(DT,Vector3(0,0,9),Vector3.ZERO,0.)
		if boss.cut.striking:
			for j in 2:
				var gun := boss.rig.guns[j]
				var axis := gun.global_basis.z.normalized()
				var tip := boss.cut.tips[j]
				aligned = aligned and axis.dot(boss.rig.muzzle(j).direction_to(tip))>.99998
	check(aligned and boss.cut.striking and boss.cut.centre==Vector3.ZERO and hits.is_empty(),"dodge between cutters, both beams follow their bores")
	for i in 20: boss.advance(DT,Vector3.ZERO,Vector3.ZERO,0.)
	check(hits==[35],"crossing cannot double damage")
	boss.damage_at(boss.rig.guns[0].to_global(Vector3.BACK*3.),100)
	for i in 52: boss.advance(DT,boss.cut.starts[0],Vector3.ZERO,0.)
	check(not boss.cut.tracks[0].visible and boss.cut.burning and not boss.cut.striking and hits==[35],"broken torch frees a lane while steel stays hot")
	boss.advance(DT,boss.cut.starts[1],Vector3.ZERO,0.)
	check(hits==[35,17],"returning over a hot seam hurts after both beams shut down")
	for i in 90: boss.advance(DT,driver,Vector3.ZERO,0.)
	check(not boss.cut.burning and hits==[35,17],"cooled floor safe")
	for i in 200:
		boss.advance(DT,driver,Vector3.ZERO,0.)
		if boss.cut.striking: break
	check(boss.cut.striking and boss.cut.core[1].visible and not boss.cut.core[0].visible,"one working cutter on next pass")
	boss.damage_at(boss.socket.position,1)
	check(not boss.cut.burning and not boss.cut.core[1].visible and not boss.cut.visible,"shooting the lock cuts power immediately")
	boss.drill(2,driver)
	for i in 100:
		boss.advance(DT,driver,Vector3.ZERO,0.)
		if boss.cut.drawing: break
	boss.damage_at(boss.rig.guns[1].to_global(Vector3.BACK*3.),100)
	boss.advance(DT,driver,Vector3.ZERO,0.)
	check(not boss.cut.drawing and boss.blade and boss.cycle<.02 and boss.dots[0].visible,"last gun cancels cut and grants full knife warning")
	boss.queue_free()
	await process_frame

# Follow individual shoes across several strides, a stop and the rail transfer.
func suspension() -> void:
	var rig := Trial.Rig.new()
	root.add_child(rig)
	rig.build(Trial.Rig.Art.new())
	var aims: Array[Vector3] = [Vector3.BACK*48.,Vector3.BACK*50.]
	var shortest := INF
	var longest := 0.
	var roll := 0.
	var stable := true
	var aligned := true
	for roof in 2:
		var y := roof*Trial.Rig.DECK
		var distance := 0.
		var visited := 0
		var slide := 0.
		var previous: Array[Vector3] = []
		for frame in 198:
			var speed := 8. if roof else 4.5
			if frame>0 and frame<141: distance += speed*DT
			rig.position = Vector3(0,11.8 if roof else 6.35,distance)
			rig.pose(DT,frame*DT,float(roof),0.,0.,aims,false)
			roll = maxf(roll,absf(rig.gait.roll))
			stable = stable and rig.pod.global_basis.y.normalized().dot(Vector3.UP)>.9999
			visited |= rig.gait.planted
			for i in 8:
				var tip := rig.to_global(rig.feet[i])
				if frame==0: previous.append(tip)
				if absf(tip.y-y)<.0001 and absf(previous[i].y-y)<.0001:
					slide = maxf(slide,tip.distance_to(previous[i]))
				previous[i] = tip
				var ram := rig.barrels[i]
				var rod := rig.rods[i].position-ram.position
				shortest = minf(shortest,rod.length())
				longest = maxf(longest,rod.length())
				aligned = aligned and rod.normalized().dot(ram.basis.z)>.9999
		check(visited==255 and slide<.001,"all eight feet plant without skating")
		check(previous.all(func(tip: Vector3): return absf(tip.y-y)<.001),"raised feet finish the step at rest")
		if not roof:
			rig.pose(DT,4.,.5,0.,0.,aims,false)
			check(rig.gait.planted==0,"no footfalls in midair")
	print("strut pin distance ",shortest," to ",longest," roll ",roll)
	check(stable and roll>.01,"level cockpit over a rolling deck")
	check(aligned and shortest>5. and longest<8.67 and longest-shortest>.5,"rams telescope without separating")
	rig.free()
