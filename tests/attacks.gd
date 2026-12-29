extends SceneTree
## Exercise the same turn selection, telegraphs and damage events as the yard.
const Lab = preload("res://director/arena.gd")
const Boss = Lab.Field.Machine
const Regent = Lab.Field.Regent
const Move = Boss.Special.Move
const DT := 1./60.
var lab: Lab
var boss: Boss
var driver: Node3D
var regent: Regent
var cam := Camera3D.new()
var checks := 0
var failures := 0
var hits: Array[int] = []
var impacts := 0
var cues: Array[String] = []

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func capture(label: String, eye: Vector3, focus: Vector3) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	cam.make_current()
	cam.position = eye
	cam.look_at(focus)
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var filename := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(filename)==OK,filename)

func record(amount: int, _from: Vector3) -> void:
	hits.append(amount)

func start(stage: int, sequence: int, gap: float) -> void:
	hits.clear()
	impacts = 0
	cues.clear()
	boss.special.cancel()
	boss.change(stage,false)
	boss.position = Vector3(0,0,-12)
	boss.rotation.y = PI
	driver.position = boss.position+Vector3.BACK*gap
	boss._rest(0.)
	boss.sequence = sequence
	boss.pending = true
	advance(1)

func advance(n: int) -> void:
	for i in n:
		boss.advance(DT,driver.position,Vector3.ZERO,0.,driver)
		lab.exhaust.update_machine(DT,boss)

func request(key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	lab._unhandled_input(event)

func director() -> void:
	request(KEY_F5)
	check(boss.requested==Move.NONE,"wall jumps gated by phase")
	request(KEY_F4)
	check(boss.requested==Move.ORDER,"queue the triple press")
	advance(80)
	check(boss.special.move==Move.ORDER and boss.requested==Move.NONE,"consume one request")
	request(KEY_F1)
	check(boss.special.move==Move.ORDER and boss.requested==Move.CLAWS,"never replace a running attack")
	boss.requested = Move.NONE
	start(1,0,29.)
	advance(63)
	check(boss.special.move==Move.CLAWS and hits.is_empty(),"claws warn before cutting")
	advance(19)
	await capture("01-claws",Vector3(14,11,30),Vector3(0,4,4))
	advance(72)
	check(hits==[14] and impacts==3,"three cuts, centre struck once")
	check(cues.count("claw")==3,"sound events for three cuts, centre struck once")
	start(1,0,29.)
	driver.position.x = 13.
	advance(153)
	check(hits.is_empty(),"drive outside all three cuts")
	start(2,0,36.)
	advance(128)
	check(boss.special.move==Move.LIVES and boss.special.starts.size()==9,"nine projectiles")
	check(cues.count("orb")==9,"sound events for nine projectiles")
	await capture("02-lives",Vector3(18,9,27),Vector3(0,5,4))
	advance(240)
	check(not hits.is_empty() and hits.size()<=9 and boss.special.move==Move.NONE,"guided impacts and expiry")
	start(2,0,40.)
	boss.change(2,true)
	check(boss.special.move==Move.NONE and boss.special.marks.is_empty(),"call cancels missiles")
	start(2,0,15.)
	advance(88)
	await capture("03-tail",Vector3(24,16,12),Vector3(0,5,-11))
	check(boss.special.move==Move.TAIL and hits==[23],"tail contact")
	check(cues.count("tail")==1,"sound events for tail contact")
	advance(32)
	check(hits.size()==1,"single sweep")
	start(2,0,15.)
	driver.position.z += 8.
	advance(120)
	check(hits.is_empty(),"leave the tail radius")
	start(1,1,25.)
	var f := lab.battle
	var press := f.press
	f.hp = f.max_hp
	f.safe = 0.
	for i in 98:
		f.waves(DT,driver)
		advance(1)
	check(press.ordered and press.zones.size()==2 and f.hp==f.max_hp,"three rams warn")
	await capture("04-order",Vector3(15,9,39),Vector3(0,10,9))
	driver.position.x = 16.
	for i in 14:
		f.waves(DT,driver)
		advance(1)
	check(f.hp==f.max_hp-press.DAMAGE and not press.zones[1].visible,"wing press hits and hides")
	check(cues.count("press")==1 and cues.count("press_lock")==1,"sound events for wing press hits and hides")
	advance(60)
	f.waves(DT,driver)
	check(not press.ordered and not press.wings[0].visible,"restore single trolley")
	start(3,0,27.)
	var safe := true
	for i in 400:
		advance(1)
		safe = safe and Boss.fits(boss.position)
		if i==84: await capture("05-frenzy",Vector3(54,12,16),Vector3(28,15,-11))
		if boss.special.move==Move.NONE: break
	check(safe and impacts==3 and boss.position.y==0.,"three safe landings")
	check(cues.count("wall")==3 and cues.count("land")==3,"sound events for three safe landings")
	check(hits==[22],"final tracked leap")
	check(not Boss.Special.on_line(Vector3(25,0,35),Vector3(25,0,12),
		Boss.Special.clip(Vector3(25,0,12),Vector3(25,0,43)),2.),"bunker clips lines")

func reset_guard(shots: int, runs: int, ram: bool) -> void:
	if regent: regent.free()
	hits.clear()
	regent = Regent.new()
	lab.world.add_child(regent)
	regent.deploy(lab.art,2,1)
	regent.position = Vector3(0,0,-12)
	driver.position = Vector3(0,0,10)
	regent.special.shots = shots
	regent.special.runs = runs
	regent.plough_next = ram
	regent.special.harm.connect(record)
	cues.clear()
	regent.special.cue.connect(lab.foley.at)
	guard_step(1)

func guard_step(n: int) -> void:
	for i in n:
		regent.advance(DT,driver.position,Vector3.ZERO,0.,driver)
		lab.exhaust.regent(DT,regent)
		lab.exhaust.tick(DT,regent,0.)

func sentry() -> void:
	boss.hide()
	reset_guard(1,1,false)
	guard_step(77)
	check(hits.is_empty() and regent.special.beams[0].visible,"crossing warning")
	guard_step(53)
	await capture("06-corridor",Vector3(9,8,16),Vector3(0,2,-3))
	guard_step(74)
	check(hits==[23],"corridor crosses once")
	check(cues.count("corridor")==1,"sound events for corridor crosses once")
	reset_guard(1,1,false)
	driver.position.x = 17.
	guard_step(203)
	check(hits.is_empty(),"exit corridor before activation")
	reset_guard(2,1,true)
	guard_step(86)
	driver.position.x = 12.
	guard_step(54)
	await capture("07-march",Vector3(14,7,30),Vector3(0,1,10))
	check(regent.special.hazards.size()>5,"burning trail")
	check(cues.count("march")==1,"sound events for burning trail")
	driver.position = Vector3.ZERO
	guard_step(5)
	check(hits.has(12),"re-enter trail")
	reset_guard(1,0,true)
	guard_step(135)
	check(regent.special.hazards.size()==3 and hits.is_empty(),"three mines prime after retreat")
	await capture("08-mines",Vector3(8,6,20),Vector3(0,1,6))
	guard_step(77)
	check(hits==[16] and regent.special.hazards.size()==2,"one mine, one detonation")
	check(cues.count("mine_blast")==1 and cues.count("mines")==1,"sound events for one mine, one detonation")
	regent.special._age(8.,driver.position)
	check(regent.special.hazards.is_empty(),"mines expire")
	reset_guard(2,2,false)
	guard_step(85)
	check(regent.deflect(regent.to_global(Vector3(0,1,4)),100)==35,"armour front")
	check(regent.deflect(regent.to_global(Vector3(2,1,0)),100)==100,"armour flank")
	guard_step(82)
	await capture("09-fort",Vector3(19,9,17),Vector3(0,6,0))
	guard_step(42)
	check(hits==[22] and regent.special.shield==0.,"artillery impact then plates retract")
	check(cues.count("howitzer")==3 and cues.count("shield")==1,"sound events for artillery impact then plates retract")
	reset_guard(2,2,false)
	guard_step(54)
	regent.push_away(driver.position)
	guard_step(150)
	check(hits.is_empty() and not regent.special.markers[1].visible,"pulse cancels artillery")
	check(not cues.has("howitzer"),"sound events for pulse cancels artillery")
	regent.free()

func exercise() -> void:
	lab = Lab.new()
	root.add_child(lab)
	lab.set_physics_process(false)
	await physics_frame
	driver = lab.actor
	var f := lab.battle
	f.strike(f.opponent,Vector3.ZERO,9999)
	lab._physics_process(DT)
	lab._release()
	lab.score.stop()
	lab.hud.hide()
	lab.titles.hide()
	lab.world.add_child(cam)
	cam.fov = 54.
	boss = f.director
	lab.foley.played.connect(func(id: String): cues.append(id))
	boss.special.harm.connect(record)
	boss.special.impact.connect(func(_p: Vector3,_r: float): impacts += 1)
	await director()
	await sentry()
	# Several seconds of accelerated simulation can finish inside one mix buffer.
	lab.foley.stop()
	for voice in lab.sound.voices: voice.stop()
	await create_timer(.2).timeout
	lab.free()
	await create_timer(.25).timeout
	print("ATTACKS checks=",checks," failed=",failures)
	quit(int(failures>0))
