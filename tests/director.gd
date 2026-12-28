extends SceneTree

const Lab = preload("res://director/arena.gd")
const DT := 1./60.
var game: Lab
var failures := 0
var checks := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error(msg)
		failures += 1

func capture(label: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	for i in 2: await process_frame
	await RenderingServer.frame_post_draw
	var filename := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(filename)==OK,filename)

# Simulation ticks above run in bursts. Give the real audio driver time to mix
# even with --fixed-fps or a slow frame loading the yard.
func mix_for(ms: int) -> void:
	var deadline := Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<deadline:
		await process_frame

func exercise() -> void:
	game = Lab.new()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	check(game.mode==game.Mode.FIGHT and f.bots.size()==1,"guard at entrance")
	var guard := f.bots[0]
	game.view.outside = false
	game.run.guns.look = Vector2(0.,-.015)
	game.view.update(0.,game.actor,game.camera,game.run.guns)
	for i in 360:
		game.run.guns.taps = 1
		game._physics_process(DT)
		if f.bots.is_empty(): break
	check(f.bots.is_empty() and f.kills==1 and f.guns.damage>0,"defeat guard with PT-7")
	if not f.bots.is_empty(): f.strike(guard,Vector3.ZERO,9999)
	game._physics_process(DT)
	check(game.intro==0. and f.introduced and f.bots.size()==1,"boss arrives")
	if not f.introduced:
		quit(1)
		return
	var boss := f.director
	for i in 660:
		game._physics_process(DT)
		if i==416: await capture("01-pilot")
		if i==542: await capture("02-title")
	game._physics_process(DT)
	check(game.intro<0. and game.camera.current and game.hud.visible,"driver in control")
	check(f.hp>0 and boss.hp==boss.HULL,"no damage during reveal")
	game.score.current.seek(game.score.current.stream.get_length()-.09)
	var deadline := Time.get_ticks_msec()+4000
	while game.score.current.stream is AudioStreamMP3 and Time.get_ticks_msec()<deadline:
		await process_frame
	check(game.score.current.playing and game.score.current.stream==preload("res://assets/audio/pursuit.ogg") and game.score.current.stream.loop,"intro switches to looping pursuit")
	game.actor.position = Vector3(0,0,4)
	game.run.guns.look = Vector2(0,.15)
	for i in 20:
		game.run.guns.taps=1
		game._physics_process(DT)
	check(boss.hp<boss.HULL,"PT-7 hits moving rig")
	await capture("03-truck")
	var before_volley := f.hp
	game.view.outside = true
	game.view.center(f.guns)
	for i in 106: game._physics_process(DT)
	check(boss.shooting and boss.quartz.visible and boss.phase==boss.Phase.WINDUP and f.hp==before_volley,"telegraph before any volley damage")
	await capture("07-charge")
	for i in 22: game._physics_process(DT)
	check(boss.shooting and boss.phase==boss.Phase.STRIKE and f.hp==before_volley-boss.VOLLEY_DAMAGE,"one paired E-40 hit")
	await capture("08-quartz")
	game.view.outside = false
	f.guns.look = Vector2(0.,.15)
	f.strike(boss,boss.position, boss.hp-650)
	for i in 64: game._physics_process(DT)
	check(boss.stage==2,"second phase")
	await capture("04-hunt")
	f.strike(boss,boss.position,130)
	game._physics_process(DT)
	check(boss.calling,"call in progress")
	await capture("05-relay")
	for i in 181: game._physics_process(DT)
	check(f.escort!=null and f.bots.size()==2,"one actual reinforcement")
	if f.escort:
		check(f.escort.rank==1,"rank based on prior victory")
		var before := f.drops.size()
		f.strike(f.escort,Vector3.ZERO,999)
		check(f.bots.size()==1 and f.drops.size()==before and f.kills==1,"no second loot")
	f.strike(boss,boss.position,215)
	for i in 24: game._physics_process(DT)
	check(boss.stage==3 and not boss.calling,"third phase")
	check(game.score.current.stream==game.score.RUSH and game.score.current.stream.loop and game.score.outgoing.playing,"crossfade to boosted loop")
	check(game.alarms.visible and game.alarms.intensity>0.,"emergency lights on")
	var blend := game.score.fade
	var lights := game.alarms.clock
	var pause_key := InputEventKey.new()
	pause_key.keycode = KEY_ESCAPE
	pause_key.pressed = true
	game._unhandled_input(pause_key)
	game._physics_process(.3)
	check(game.score.current.stream_paused and game.score.outgoing.stream_paused and game.score.fade==blend and game.alarms.clock==lights,"pause both voices and alarms")
	game.unpause()
	game._physics_process(DT)
	await capture("06-rush")
	var runs := 0
	for i in 420:
		var old := boss.phase
		game._physics_process(DT)
		if old!=boss.phase and boss.phase==boss.Phase.STRIKE: runs+=1
		if runs==3: break
	check(runs==3,"three committed dashes")
	game.actor.position = Vector3(49,0,0)
	f.systems.temperature = 95.
	game._physics_process(DT)
	check(f.cooled and f.systems.temperature<94.5,"coolant pad")
	var cabin := boss.rig.cabin
	f.strike(boss,boss.position,2000)
	check(game.escape and game.escape.camera.current and not game.hud.visible,"escape shot replaces HUD")
	check(cabin.get_parent()==game.escape.pod,"the original cabin separates")
	await process_frame
	for i in 225:
		game._physics_process(DT)
		if i==28: await capture("09-eject")
		if i==118:
			check(game.escape.pod.position.y > game.escape.origin.y+8. and game.escape.jets[0].visible,"capsule ascends under power")
			await capture("10-escape")
	check(game.ended and f.completed and f.bots.is_empty(),"safe finish")
	check(not FileAccess.file_exists(game.profile.path),"no profile settlement")
	check(not game.score.current.playing and not game.score.outgoing.playing,"victory stops both voices")
	await mix_for(100)
	game.free()
	await mix_for(300)
	await process_frame
	print("DIRECTOR checks=",checks," failed=",failures)
	quit(int(failures>0))
