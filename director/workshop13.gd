extends "res://main.gd"
## Standalone reserve trial. Never settle an outing or write the driver's profile.
const Field = preload("res://director/workshop13_field.gd")
const Rig = preload("res://models/kuzma.gd")
var battle: Field
var machinery := preload("res://models/foundry.gd").new()
var hall := preload("res://models/workshop13.gd").new()
var score := preload("res://director/workshop13_score.gd").new()
var titles := preload("res://ui/kuzma_title.gd").new()
var foley := preload("res://director/foley.gd").new()
var effects := preload("res://director/machine_fx.gd").new()
var shot := Camera3D.new()
var intro := 0.
var finale := -1.
var wreck: Rig
var origin := Vector3.ZERO
var body_start := 0.
var exit_axis := Vector3.ZERO
var winch := Vector3.ZERO
var pod_scale := Vector3.ONE
var ended := false
var pod: Node3D
var wire: MeshInstance3D
var env: Environment

func _ready() -> void:
	profile.path = "user://workshop13-lab.save"
	leave_session.connect(_menu)
	super._ready()
	add_child(score)
	add_child(titles)
	board()
	launch()
	env = get_world_3d().environment
	world.add_child(foley)
	world.add_child(effects)
	world.add_child(shot)
	var k := battle.boss
	k.markers.cue.connect(foley.at)
	k.modules.hit.connect(effects.damage_part)
	k.modules.broken.connect(func(_i: int): hud.note("Пушка сорвана"))
	k.salvo.connect(_fire)
	k.crash.connect(_impact)
	k.crash.connect(func(p: Vector3,_radius: float): battle.plant.strike(p))
	battle.plant.splash.connect(_splash)
	battle.plant.pickup.connect(func(p: Vector3, stored: bool):
		if stored: hud.note("Деталь подобрана   /   Ремонт быстрее на 2 с")
		effects._burst(p+Vector3.UP*.43,9,7.)
		foley.at("scrap",p,-15.))
	battle.plant.online.connect(func(p: Vector3):
		sound.at("latch",p,-8.)
		hud.note("Щит подключён  /  Освещение восстановлено"))
	k.footfall.connect(effects.blade_contact)
	battle.evacuation.connect(_escape)
	effects.cue.connect(foley.at)
	titles.boss = k
	titles.battle = battle
	actor.position = Vector3(0,0,22)
	actor.hide()
	handling.reset(actor)
	hud.battle(battle,actor)
	hud.gauges.trial = true
	hud.hide()
	view.edge_limit = 54.
	view.center(battle.guns)
	shot.make_current()
	shot.fov = 52.
	score.start()
	_intro(0.)

func create_field() -> Run:
	world.add_child(hall)
	hall.build(art)
	battle = Field.new()
	hall.add_child(machinery)
	machinery.build(art,battle.plant,hall.floor_mat)
	return battle

func _intro(dt: float) -> void:
	var k := battle.boss
	var move := smoothstep(.5,2.85,intro)
	k.rig.pose(dt,intro,0.,.08*(1.-move),0.,[actor.position,actor.position],intro>2.25)
	hall.lighting(env,sun,.18,k.rig)
	shot.position = k.position+Vector3(-1.1,1.82,14.49).lerp(Vector3(10.,1.5,30.1),move)
	shot.look_at(k.position+Vector3(0,1.88,5.25).lerp(Vector3(-3.4,.74,2.),move))
	titles.intro = intro
	titles.canvas.queue_redraw()

func _release() -> void:
	actor.show()
	intro = -1.
	titles.intro = intro
	battle.guns.look = Vector2(0,.086)
	battle.guns.taps = 0
	view.update(0.,actor,camera,battle.guns)
	camera.make_current()
	hud.show()
	hud.fade = 0.
	hud.note("Кузьма   /   F1–F4  выбор фазы")

func _fire(a: Vector3,b: Vector3) -> void:
	var count := ceili(a.distance_to(b)/4.8)
	for i in count:
		effects._stream(a.lerp(b,float(i)/count),a.lerp(b,float(i+1)/count),.23,Rig.RED,.17)
	effects._burst(a,12,8.)

func _impact(p: Vector3, radius: float) -> void:
	effects._shockwave(p,radius,Rig.RED)
	effects._burst(p,22,12.)
	hall.strobe.position = p+Vector3.UP*2.
	hall.strobe.light_energy = 5.
	view.impact = maxf(view.impact,.24*(1.-smoothstep(3.,25.,actor.position.distance_to(p))))

func _splash(at: Vector3) -> void:
	effects._burst(at+Vector3.UP*.26,16,12.)
	foley.at("scrap",at,-22.)

func drive(dt: float, throttle: float, turn: float, brake: bool) -> void:
	super.drive(dt,throttle,turn,brake)
	var plant := battle.plant
	plant.set_phase(battle.boss.stage)
	plant.advance(dt,actor,Input.is_physical_key_pressed(KEY_E),speed)
	if plant.molten:
		var before := battle.hp
		battle.damage(42,actor.position)
		if before>battle.hp:
			handling.shock(.62)
			effects._burst(actor.position+Vector3.UP*.42,16,9.)
	battle.boss.noise = absf(throttle)>.1 or (brake and absf(speed)>3.)

func _physics_process(dt: float) -> void:
	if ended: return
	if intro>=0.:
		intro += dt
		if intro>=4.2: _release()
		else: _intro(dt)
		return
	if finale>=0.:
		_finale(dt)
		return
	foley.pause(mode!=Mode.FIGHT)
	super._physics_process(dt)
	if ended or finale>=0.: return
	var k := battle.boss
	var paused := mode!=Mode.FIGHT
	titles.visible = not paused
	score.advance(dt,k.stage,paused)
	if paused: return
	effects.tick(dt,actor,0.)
	hall.strobe.light_energy = move_toward(hall.strobe.light_energy,0.,dt*16.)
	var plant := battle.plant
	if k.stage==3 and not plant.night: sound.cue("cutoff",-7.,"SFX")
	plant.set_phase(k.stage)
	machinery.animate(plant)
	var darkness := (.27 if plant.restored() else 1.) if k.stage==3 else (.66 if k.stage==4 else .18)
	hall.lighting(env,sun,move_toward(hall.night,darkness,dt*1.52),k.rig)
	titles.canvas.queue_redraw()

func _escape(machine: Rig) -> void:
	finale = 0.
	wreck = machine
	wreck.reparent(world)
	pod = wreck.pod
	pod.reparent(world)
	origin = pod.position
	pod_scale = pod.basis.get_scale()
	# Lift through the central opening between the two rails and roof trusses.
	winch = Vector3(clampf(origin.x,-5.,5.),25.,roundf(origin.z/12.)*12.)
	body_start = wreck.position.y
	wire = art.box(world,Vector3.ZERO,Vector3.ONE,Rig.METAL)
	hud.hide()
	titles.hide()
	actor.hide()
	shot.make_current()
	exit_axis = _clear_view()
	_frame_rescue(0.)
	sound.cue("evac",-10.,"SFX")

# After a ram the pod may face straight into a kiln. Choose the closest
# unobstructed angle once, so the camera never jumps during the pullback.
func _clear_view() -> Vector3:
	var best := Vector3.ZERO
	var cost := INF
	var start := Vector3(origin.x,0.,origin.z)
	for i in 16:
		var turn := wrapf((i+.5)*TAU/16.,-PI,PI)
		var axis := Vector3.BACK.rotated(Vector3.UP,wreck.heading+turn)
		var eye := start+axis*27.
		var score_for_angle := absf(turn)
		score_for_angle += maxf(0.,absf(eye.x)-21.)+maxf(0.,absf(eye.z)-49.)
		for pad: Vector3 in battle.plant.PADS:
			var near := Geometry3D.get_closest_point_to_segment(pad,start,eye)
			score_for_angle += maxf(0.,4.-near.distance_to(pad))
		if score_for_angle<cost:
			cost = score_for_angle
			best = axis
	return best

func _frame_rescue(drop: float) -> void:
	var pull := smoothstep(0.,2.1,finale)
	var centre := origin.lerp(pod.position,.65)
	shot.position = centre+exit_axis*lerpf(14.,27.,pull)
	shot.position.y = minf(origin.y+1.4+pull*2.,Rig.DECK-4.)
	shot.fov = lerpf(52.,63.,pull)
	shot.look_at(origin.lerp(wreck.position.lerp(pod.position,.57),drop))

func _finale(dt: float) -> void:
	var t := finale
	finale += dt
	effects.tick(dt,actor,0.)
	hall.strobe.light_energy = move_toward(hall.strobe.light_energy,0.,dt*10.)
	var rise := smoothstep(.2,2.21,finale)
	var swing := smoothstep(.15,1.43,finale)
	pod.position = origin.lerp(winch,swing)
	pod.position.y = lerpf(origin.y,Rig.DECK,rise)
	var yaw := lerp_angle(wreck.heading,atan2(exit_axis.x,exit_axis.z),swing)
	pod.basis = Basis(Vector3.UP,yaw).scaled_local(pod_scale)
	Rig.segment(wire,pod.position,winch)
	wire.scale.x = .085
	wire.scale.y = .085
	var drop := smoothstep(.21,1.2,finale)
	wreck.position.y = lerpf(body_start,3.54,drop)
	wreck.bridge.rotation.z = .24*drop
	if t<1.17 and finale>=1.17:
		effects.rupture(wreck.position,3.8,Rig.ICE)
		hall.strobe.position = wreck.position
		hall.strobe.light_energy = 4.
		titles.escaped = true
		titles.show()
		titles.canvas.queue_redraw()
	_frame_rescue(drop)
	if finale>=3.: finish(true)

func _unhandled_input(event: InputEvent) -> void:
	if ended: return
	if event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.keycode if event.keycode else event.physical_keycode
		if code in [KEY_ESCAPE,KEY_SPACE]:
			if intro>=0.:
				_release()
				return
			if finale>=0.:
				finish(true)
				return
		if code>=KEY_F1 and code<=KEY_F4 and mode==Mode.FIGHT and finale<0.:
			if intro>=0.: _release()
			battle.boss.drill(code-KEY_F1+1,actor.position)
			battle.plant.set_phase(battle.boss.stage,true)
			if code==KEY_F3: sound.cue("cutoff",-7.,"SFX")
			battle.hp = battle.max_hp
			return
	if intro<0. and finale<0.:
		var ready := battle.reloads[1]<=0.
		super._unhandled_input(event)
		if ready and battle.reloads[1]>0. and battle.plant.halted.has(battle.plant.STOP):
			hud.note("Волна   /   Остановка конвейера на 5 с")

func _menu() -> void:
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))

func finish(win: bool) -> void:
	if ended: return
	ended = true
	score.stop()
	foley.stop()
	sound.garage()
	titles.hide()
	hud.show()
	hud.hide_battle()
	hud.status.hide()
	hud.hint.hide()
	hud.fade = 0.
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.menu("Кузьма эвакуирован" if win and battle.completed else "Испытание завершено")
	hud.button("Ещё раз",-204,-26,192,func(): get_tree().reload_current_scene())
	hud.button("Главное меню",12,-26,192,_menu)
