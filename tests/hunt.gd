extends "res://tests/foundry.gd"
## Play through both combinations on the real factory floor. Movement probes
## use the starter car and its own throttle, tyre model and weapon cadence.
const Kuzma = preload("res://director/kuzma.gd")

# Capture waits on idle frames. Resume on a physics frame so move_and_slide
# always uses the same step, regardless of the screenshot frame rate.
func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await super.capture(label)
	await physics_frame

func until(at: float) -> void:
	for i in 480:
		if game.battle.boss.cycle>=at: return
		step(1)
	check(false,"attack failed to reach %.2f s"%at)

func quiet() -> void:
	var f := game.battle
	var k := f.boss
	place(Vector3(-12,0,7))
	tap(KEY_F3)
	var start := k.heard
	until(.87)
	check(k.sweep.visible and not k.winding_up and not k.audible(),"listening over conveyor")
	await capture("01-listen")
	until(Kuzma.LISTEN)
	check(k.winding_up and not k.in_zone and k.tracks[0]==start,"belt silently carries driver clear")
	until(Kuzma.CUT)
	check(f.hp==f.max_hp and not k.echo_pending and k.socket.visible,"single miss exposes lock immediately")
	place(Vector3(0,0,21))
	step(91)
	check(k.strikes==1 and k.tracks[0]==start and k.heard==start,"no reacquisition by sight on next pass")

func echo() -> void:
	var f := game.battle
	var k := f.boss
	place(Vector3(0,0,22))
	tap(KEY_F3)
	until(Kuzma.LISTEN)
	var first := k.tracks[0]
	check(k.in_zone and k.hook.visible and not k.echo_pending,"first lock on last sighting")
	step(18)
	pedal(KEY_W,true)
	step(53)
	pedal(KEY_W,false)
	var last := k.heard
	check(k.echo_pending and k.echo_point==last and first==k.tracks[0],"engine queues another target without moving the first")
	until(Kuzma.CUT)
	var travelled := first.distance_to(game.actor.position)
	print("BLADE escape after 0.30 s, travel ",travelled," radius ",Kuzma.WIDTHS[2])
	check(travelled>Kuzma.WIDTHS[2] and f.hp==f.max_hp,"starter can leave the primary disc after lock")
	check(not k.socket.visible and not k.echoing,"lock guarded between cuts")
	until(Kuzma.ECHO_START)
	check(k.echoing and k.winding_up and k.tracks[0]==last and k.sweep.visible,"second marker fixed at last engine sound")
	var frozen := k.cycle
	tap(KEY_ESCAPE)
	step(45)
	check(k.cycle==frozen and k.hook.visible,"pause holds the return cut")
	tap(KEY_ESCAPE)
	until(Kuzma.ECHO_CUT)
	check(k.socket.visible and f.hp==f.max_hp,"coasting evades the echo")
	# Stay in the second disc after a real shot, with no engine noise.
	place(Vector3(0,0,22))
	tap(KEY_F3)
	until(Kuzma.LISTEN)
	place(Vector3(-10,0,22))
	var shots := f.guns.shots
	for i in 28:
		shoot(k.position)
		if f.guns.shots>shots: break
	check(f.guns.shots==shots+1 and k.audible() and not k.noise and k.echo_pending,"gunfire alone triggers a second cut")
	check(k.tracks[0]==first and k.echo_point.distance_to(game.actor.position)<.2,"shot leaves old marker alone")
	await capture("02-gunshot")
	until(Kuzma.ECHO_START+.52)
	check(k.in_zone and not k.audible() and not k.socket.visible,"shot has faded but second cut is armed")
	await capture("03-echo")
	until(Kuzma.ECHO_CUT-.03)
	check(f.hp==f.max_hp,"no premature damage")
	step(4)
	check(f.hp==f.max_hp-32 and k.socket.visible and not k.sweep.visible,"echo damage and exposed lock coincide")
	await capture("04-cut")
	step(26)
	check(f.hp==f.max_hp-32 and not k.hook.visible,"retraction is harmless")

func rams() -> void:
	var f := game.battle
	var k := f.boss
	var blows: Array[int] = []
	k.markers.harm.connect(func(n: int,_at: Vector3): blows.append(n))
	place(Vector3(0,0,14))
	tap(KEY_F4)
	until(.82)
	check(not k.echo_pending and not k.echoing and not k.hook.visible and not k.socket.visible,"no blade left on phase change")
	check(k.winding_up and k.sweep.visible and k.in_zone and not k.returning,"first pass telegraphed")
	check(k.damage_at(k.position,20)==12 and blows.is_empty(),"charge armour and no early impact")
	await capture("05-ram")
	until(Kuzma.FIRST_STOP+.08)
	check(blows==[38] and not k.sliding and not k.exposed,"one contact in first pass")
	until(Kuzma.TURN+.41)
	check(k.returning and k.sweep.visible and k.in_zone and k.winding_up,"return signalled separately")
	await capture("06-return")
	until(Kuzma.BACK_STOP+.24)
	check(blows==[38,38] and f.hp==f.max_hp-76,"one damaging contact per pass")
	check(k.exposed and not k.sweep.visible and k.damage_at(k.position,20)==31 and k.rig.opening>.8,"radiators open for counterattack")
	await capture("07-vent")
	step(104)
	check(k.strikes==1 and not k.returning and not k.exposed,"overheat expires")
	# Cross the next warning with the throttle. The locked strip must not
	# follow us, but the next attack should lead the new heading.
	place(Vector3(0,0,14),-PI*.5)
	tap(KEY_F4)
	until(.18)
	var aim := k.tracks[0]
	pedal(KEY_W,true)
	until(Kuzma.FIRST_RUN)
	var offset := absf(game.actor.position.x)
	print("RAM escape after 0.18 s, lateral ",offset," radius ",Kuzma.RAM_WIDTH)
	check(not k.in_zone and offset>Kuzma.RAM_WIDTH and k.tracks[0]==aim,"driver escapes fixed strip under own power")
	pedal(KEY_W,false)
	until(Kuzma.TURN)
	check(blows==[38,38] and k.returning and k.tracks[0]!=aim,"first pass misses and return retargets")
	var locked := k.tracks[0]
	step(15)
	check(k.tracks[0]==locked and k.tracks[1].distance_to(game.actor.position)>1.,"moving driver cannot steer a locked return")
	k.crush()
	check(not k.sweep.visible and not k.returning and not k.winding_up,"machinery interrupts return")
	step(103)
	check(blows==[38,38] and k.stagger>0. and k.cycle==0.,"no delayed contact after interruption")

func edges() -> void:
	var k := game.battle.boss
	var here := Vector3(0,0,14)
	place(here)
	tap(KEY_F3)
	until(Kuzma.LISTEN+.05)
	pedal(KEY_W,true)
	step(6)
	pedal(KEY_W,false)
	check(k.echo_pending and k.winding_up,"queued echo before interruption")
	tap(KEY_F4)
	check(not k.echo_pending and not k.hook.visible and not k.sweep.visible,"phase switch cancels pending echo")
	# The body is a capsule with rounded ends. The part already swept by the
	# skates must be safe, even if the driver crosses the original line.
	var a := Vector3(0,0,-9)
	var b := Vector3(0,0,24)
	check(k._inside_run(here+Vector3.RIGHT*Kuzma.RAM_WIDTH,a,b) and not k._inside_run(here+Vector3.RIGHT*(Kuzma.RAM_WIDTH+.01),a,b),"strip boundary agrees with width")
	check(k._inside_run(b+Vector3.BACK*4.,a,b) and not k._inside_run(b+Vector3(4.,0,4.),a,b),"end cap is circular")
	for hz: int in [30,60,120]:
		k.position = a+Kuzma.HEIGHT
		k.drill(4,here)
		var dt := 1./hz
		for i in 3*hz:
			k._lunge(dt,here,Vector3.RIGHT*10.)
			if k.returning: break
		check(k.returning and absf(k.cycle-Kuzma.TURN)<=dt and k.tracks[0].x>5.4,"return leads a crossing car at %d Hz"%hz)
		var end := k.tracks[0]
		for i in 2*hz:
			k._lunge(dt,here,Vector3.LEFT*10.)
			if k.exposed: break
		check(k.exposed and absf(k.cycle-Kuzma.BACK_STOP)<=dt and k.position.is_equal_approx(end+Kuzma.HEIGHT),"return brakes at original aim at %d Hz"%hz)

func exercise() -> void:
	seed(812)
	change_scene_to_file("res://director/workshop13.tscn")
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	tap(KEY_SPACE)
	game.view.outside = true
	await quiet()
	await echo()
	await rams()
	edges()
	game.score.stop()
	game.foley.stop()
	unload_current_scene()
	game = null
	await create_timer(.55).timeout
	print("HUNT checks=",checks," failed=",failures)
	quit(int(failures>0))
