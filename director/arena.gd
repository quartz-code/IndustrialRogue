extends "res://main.gd"
## Isolated test encounter. The story path and profile settlement remain untouched.
const Field = preload("res://director/field.gd")
const Title = preload("res://ui/director_title.gd")
const Escape = preload("res://director/escape.gd")
@export var trial := Field.Trial.THISTLE
var exhaust := preload("res://director/machine_fx.gd").new()
var escape: Escape
const Landing = preload("res://director/kuzina_landing.gd")
var landing: Landing
const Shutdown = preload("res://director/shustrik_shutdown.gd")
const SHUSTRIK_INTRO := 6.4
var shutdown: Shutdown
var battle: Field
var titles := Title.new()
var score := preload("res://director/score.gd").new()
var alarms := preload("res://director/alarms.gd").new()
var shot_camera: Camera3D
const KUZINA_INTRO := Title.KUZINA_INTRO
var radio: AudioStreamPlayer
var runway_z := 0.
var runway_water: ShaderMaterial
var cleared := false
var intro := -1.
var ended := false
var rotor_audio: AudioStreamPlayer3D

func _ready() -> void:
	profile.path = "user://bm09-lab.save"
	leave_session.connect(_menu)
	super._ready()
	add_child(titles)
	titles.hide()
	add_child(score)
	board()
	launch()
	world.add_child(alarms)
	alarms.build(art)
	world.add_child(exhaust)
	exhaust.cue.connect(func(id: String, p: Vector3, db: float): sound.at(id,p,db))
	exhaust.quake.connect(func(p: Vector3, amount: float):
		var proximity := 1.-smoothstep(10.,49.,actor.position.distance_to(p))
		view.impact = maxf(view.impact,amount*proximity))
	hud.battle(battle,actor)
	hud.gauges.trial = true
	view.edge_limit = 59.
	actor.position = Vector3(0,0,42)
	view.center(run.guns)
	run.guns.look.y = -.075 if view.outside else 0.
	view.update(0.,actor,camera,run.guns)
	if battle.opponent is Field.Regent or battle.opponent is Field.Kuzina or battle.opponent is Field.Shustrik:
		if battle.opponent is Field.Kuzina:
			var env := world.get_world_3d().environment
			env.fog_density = .0019
			env.fog_light_color = Color("abb1c3")
			env.ambient_light_color = Color("bdcdef")
			env.ambient_light_energy = .66
			var dusk := ShaderMaterial.new()
			dusk.shader = preload("res://assets/shaders/kv_dusk.gdshader")
			dusk.set_shader_parameter("weather",art.grit)
			env.sky.sky_material = dusk
			sun.rotation_degrees = Vector3(-23,-53,0)
			sun.light_energy = .66
			runway_z = battle.opponent.position.z
			battle.opponent.position.z -= 32.
			score.runway()
			radio = AudioStreamPlayer.new()
			add_child(radio)
			radio.bus = "SFX"
			radio.volume_db = -7.
			radio.stream = preload("res://assets/audio/kv_check.ogg")
			radio.play()
			aim_ceiling = .74
			rotor_audio = AudioStreamPlayer3D.new()
			world.add_child(rotor_audio)
			rotor_audio.bus = "Engine"
			rotor_audio.stream = preload("res://assets/audio/kv_rotor.wav")
			rotor_audio.unit_size = 12.
			rotor_audio.max_distance = 69.
			rotor_audio.volume_db = -60.
			rotor_audio.play()
			battle.opponent.special.gunshot.connect(_vector_shot)
		elif battle.opponent is Field.Shustrik: score.sprint()
		else: score.duel()
		titles.regent = battle.opponent is Field.Regent
		titles.kuzina = battle.opponent is Field.Kuzina
		titles.shustrik = battle.opponent is Field.Shustrik
		if titles.shustrik: runway_z = battle.opponent.position.z
		_start_camera()
		_frame_intro()
	else:
		hud.note("Полигон 09  •  Уничтожьте Чертополох   /   ЛКМ — огонь")

func watch_boss(field: Run) -> void:
	field.boss_arrived.connect(func(rank: int):
		hud.note("%s • Ранг %d   /   Уходите с линии огня" % [battle.reinforcement().to_upper(),rank]))
	field.boss_fired.connect(func(p: Vector3):
		if trial==Field.Trial.SHUSTRIK:
			sound.at("hammer",p,-7.)
			exhaust._burst(p,8,7.)
		else: sound.at(Parts.spec(19).mesh,p,-9.))

func create_field() -> Run:
	var court := Field.Court.new()
	world.add_child(court)
	if trial==Field.Trial.KUZINA:
		court.runway = true
		runway_water = court.water
	court.build(art)
	battle = Field.new()
	battle.trial = trial
	battle.press.locked.connect(func(_point: Vector3): sound.cue("wave",-7.,"SFX"))
	battle.press.dropped.connect(func(point: Vector3):
		exhaust._shockwave(point,battle.press.RADIUS,exhaust.FUCHSIA)
		exhaust.quake.emit(point,.28)
		sound.at("crash",point,-4.))
	battle.special_impact.connect(func(point: Vector3, radius: float):
		exhaust._shockwave(point,radius,exhaust.FUCHSIA if battle.introduced else exhaust.ORANGE)
		exhaust.quake.emit(point,minf(.24,radius*.018))
		sound.at("detonate",point,-13. if radius<4. else -7.))
	battle.reveal.connect(_reveal)
	battle.evacuating.connect(_evacuate_pilot)
	return battle

func _vector_shot(index: int, point: Vector3) -> void:
	var cat := battle.opponent as Field.Kuzina
	sound.at("hammer" if index==0 else "hornet",cat.rig.muzzle(index),-9.)
	fx.collision(point)

func _impact(point: Vector3) -> void:
	fx.blast(point)
	sound.at("detonate",point,-9.)

func _reveal() -> void:
	battle.director.fired.connect(_impact)
	titles.regent = false
	score.start()
	_start_camera()
	_frame_intro()

func _start_camera() -> void:
	intro = 0.
	hud.hide()
	hud.fade = 0.
	if hud.gauges: hud.gauges.hit_time = 0.
	shot_camera = Camera3D.new()
	world.add_child(shot_camera)
	shot_camera.make_current()
	shot_camera.fov = 52.
	handling.reset(actor)
	speed = 0.

func _intro_duration() -> float:
	if titles.kuzina: return KUZINA_INTRO
	if titles.shustrik: return SHUSTRIK_INTRO
	return 3.8 if titles.regent else 11.

# The vehicle rolls onto its real spawn point. Keep combat and the player camera
# parked until the final chord, including when the player skips the radio call.
func _taxi(dt: float) -> void:
	var cat := battle.opponent as Field.Kuzina
	var start := cat.position.z
	if intro-dt<5.55 and intro>=5.55: sound.cue("ignition",-12.,"Engine")
	if intro-dt<8. and intro>=8.: sound.cue("throttle",-14.,"Engine")
	if intro-dt<10. and intro>=10.: sound.cue("brake",-17.,"Engine")
	var travel := smoothstep(4.6,10.36,intro)
	cat.position.z = runway_z-32.*(1.-travel)
	cat.rig.pilot.asleep = 1.-smoothstep(2.45,3.22,intro)
	cat.rig.pose(dt,intro,1,0.,0.,0.,cat.position.z-start,0.)
	var eye: Vector3
	var look: Vector3
	if intro<2.5:
		var approach := intro/2.5
		eye = Vector3(15.8,2.1,33.).lerp(Vector3(9.,3.,25.),approach)
		look = Vector3(0,3.54,1.)
		shot_camera.fov = 33.
	elif intro<5.55:
		var close := smoothstep(2.5,5.55,intro)
		eye = Vector3(1.38,5.35,7.89).lerp(Vector3(.38,5.09,6.91),close)
		look = Vector3(0,5.093,2.43)
		shot_camera.fov = 39.
	else:
		# Follow the same wheel line into the reveal, leaving room for the name.
		var arc := smoothstep(5.18,11.93,intro)
		var room := smoothstep(7.31,9.33,intro)
		var angle := lerpf(1.17,.342,arc)
		var radius := 15.55+5.73*arc
		eye = Vector3(sin(angle)*radius,1.63+2.01*arc,cos(angle)*radius)
		look = Vector3(-5.96*room,3.24,2.31)
		shot_camera.fov = 38.6+7.82*room
	shot_camera.global_position = cat.position+eye
	shot_camera.look_at(cat.position+look)
	exhaust.taxi(dt,cat,cat.position.z-start)
	titles.show()
	titles.display(intro-KUZINA_INTRO,1.,1,"")

# The same pilot, running gear and controls appear in the close-ups and the fight.
func _sprint(dt: float) -> void:
	var cat := battle.opponent as Field.Shustrik
	var rig := cat.rig
	var before := cat.position.z
	cat.position.z = runway_z-32.*(1.-smoothstep(2.84,5.48,intro))
	rig.pilot.look_up = smoothstep(.18,.75,intro)-smoothstep(1.05,1.67,intro)
	rig.pilot.tap = smoothstep(1.82,2.11,intro)-smoothstep(2.24,2.35,intro)
	rig.pose(dt,intro,cat.position.z-before if intro>dt else 0.,0.,false,2,2 if intro>=2.35 else -1)
	if intro-dt<.22 and intro>=.22:
		sound.cue("chip",-15.,"SFX")
		exhaust._burst(cat.position+Vector3(.34,3.35,.2),11,2.2)
	if intro-dt<2.35 and intro>=2.35: sound.cue("latch",-8.,"SFX")
	if intro-dt<2.81 and intro>=2.81: sound.cue("throttle",-9.,"Engine")
	if intro-dt<5.2 and intro>=5.2: sound.cue("brake",-11.,"Engine")
	var eye: Vector3
	var look: Vector3
	if intro<1.65:
		var close := smoothstep(0.,1.65,intro)
		eye = Vector3(.84,3.01,2.7).lerp(Vector3(.19,3.4,1.98),close)
		look = Vector3(0,2.5+.09*rig.pilot.look_up,-.3)
		shot_camera.fov = 39.
	elif intro<3.1:
		var push := smoothstep(1.65,3.1,intro)
		eye = Vector3(-.38,2.51,2.04).lerp(Vector3(.06,2.32,1.91),push)
		look = Vector3(-.14,2.13,.34)
		shot_camera.fov = 36.
	else:
		var arc := smoothstep(3.1,6.45,intro)
		var room := smoothstep(3.1,3.81,intro)
		var angle := lerpf(1.05,.34,arc)
		var radius := 10.6+1.4*arc
		eye = Vector3(sin(angle)*radius,1.07+2.39*arc,cos(angle)*radius)
		look = Vector3(-3.65*room,1.59,.53)
		shot_camera.fov = 42.
	shot_camera.global_position = cat.position+eye
	shot_camera.look_at(cat.position+look)
	exhaust.shustrik(dt,cat)
	titles.visible = intro>=3.1
	titles.display(intro-SHUSTRIK_INTRO,1.,1,"")

func _frame_intro(dt := 0.) -> void:
	if titles.shustrik:
		_sprint(dt)
		return
	if titles.kuzina:
		_taxi(dt)
		return
	if titles.regent:
		var guard := battle.opponent as Field.Regent
		var slide := smoothstep(0.,3.8,intro)
		guard.rig.pose(dt,intro,slide*.8,0.,0.,false)
		shot_camera.global_position = guard.position + Vector3(7,1.3,6).lerp(Vector3(2.2,3.8,10),slide)
		shot_camera.look_at(guard.position+Vector3(-1.9*slide,2.77,0.))
		titles.visible = intro>=.8
		titles.display(intro-3.8,1.,1,"")
		return
	var boss := battle.director
	var move := smoothstep(0.,5.9,intro)
	boss.position.z = -46. + 18.*move
	boss.clock = intro
	boss.rig.pose(1,1.-move,intro)
	exhaust.arrive(dt,boss,intro)
	var pos := Vector3(15,1.3,25).lerp(Vector3(2.4,10.8,16.),move)
	var focus := Vector3(0,6,0).lerp(Vector3(0,12.1,7.5),move)
	if intro>=8.:
		pos = Vector3(12,6,32)
		focus = Vector3(-8.,8.,1.)
	shot_camera.global_position = boss.position + pos
	shot_camera.look_at(boss.position+focus)
	titles.visible = intro>=8.
	titles.display(intro-11.,1.,1,"")

func _release() -> void:
	if titles.shustrik:
		var cat := battle.opponent as Field.Shustrik
		cat.position.z = runway_z
		cat.rig.pilot.look_up = 0.
		cat.rig.pilot.tap = 0.
		cat.rig.pose(0.,0.,0.,0.,false,cat.charge)
		exhaust.reset_trail()
	if titles.kuzina:
		var cat := battle.opponent as Field.Kuzina
		cat.position.z = runway_z
		cat.rig.pilot.asleep = 0.
		cat.rig.pose(0.,0.,1,0.,0.,0.,0.,0.)
		radio.stop()
	intro = -1.
	shot_camera.queue_free()
	camera.make_current()
	hud.show()
	titles.show()
	battle.guns.taps = 0
	var target: Node3D = battle.opponent if battle.opponent else battle.director
	var delta_pos := actor.to_local(target.position)
	battle.guns.look = Vector2(atan2(-delta_pos.x,-delta_pos.z),0.)
	view.update(0.,actor,camera,battle.guns)
	var note := "Перекрёстный залп и таран" if titles.regent else "БМ-09   /   Девять жизней"
	titles.display(battle.seconds,1.,1,battle.instruction() if titles.kuzina or titles.shustrik else note)

func _evacuate_pilot() -> void:
	if battle.opponent is Field.Shustrik:
		shutdown = Shutdown.new()
		world.add_child(shutdown)
		shutdown.begin(battle.opponent)
		hud.hide()
		titles.hide()
		score.stop()
		score.sprint_win()
		sound.cue("cutoff",-12.,"Engine")
		return
	if battle.opponent is Field.Kuzina:
		landing = Landing.new()
		world.add_child(landing)
		landing.begin(battle.opponent)
		hud.hide()
		rotor_audio.stop()
		score.stop()
		score.runway_win()
		radio.stream = preload("res://assets/audio/kv_reply.ogg")
		radio.play()
		titles.reply(0.)
		return
	var boss := battle.director
	escape = Escape.new()
	world.add_child(escape)
	escape.begin(boss.rig,art,boss.stage,boss.clock)
	escape.launched.connect(func(): sound.cue("evac",-10.,"SFX"))
	sound.cue("latch",-14.,"SFX")
	titles.hide()
	hud.hide()

func drive(delta: float, throttle: float, turn: float, brake: bool) -> void:
	var cat := battle.opponent as Field.Kuzina if battle else null
	if cat and cat.special.latched:
		handling.reset(actor)
		super.drive(delta,0.,0.,true)
	else:
		super.drive(delta,throttle,turn,brake)

func _physics_process(dt: float) -> void:
	if ended: return
	if shutdown:
		fx.tick(dt,actor,0.)
		exhaust.tick(dt,actor,0.)
		if shutdown.tick(dt): finish(true)
		elif shutdown.elapsed-dt<shutdown.CLICK and shutdown.elapsed>=shutdown.CLICK:
			sound.cue("latch",-14.,"SFX")
			sound.cue("selector",-16.,"SFX")
		return
	if landing:
		fx.tick(dt,actor,0.)
		exhaust.tick(dt,actor,0.)
		if landing.tick(dt): finish(true)
		else: titles.reply(landing.elapsed)
		return
	if escape:
		fx.tick(dt,actor,0.)
		exhaust.tick(dt,actor,0.)
		if escape.tick(dt): finish(true)
		return
	if intro>=0.:
		intro += dt
		score.advance(dt,1,false)
		alarms.advance(dt,false,sun)
		if intro>=_intro_duration(): _release()
		else: _frame_intro(dt)
		return
	super._physics_process(dt)
	if ended or escape or landing or shutdown: return
	if battle.completed:
		finish(true)
		return
	if intro>=0.:
		hud.hide()
		return
	if titles.shustrik:
		var cat := battle.opponent as Field.Shustrik
		titles.visible = mode==Mode.FIGHT
		titles.track_pin(cat.special if titles.visible else null)
		score.advance(dt,cat.stage,not titles.visible)
		if titles.visible:
			alarms.advance(dt,cat.stage==3,sun)
			exhaust.shustrik(dt,cat)
			titles.charge = cat.charge
			titles.display(battle.seconds,cat.bar_ratio(),cat.stage,cat.hint())
		return
	if titles.kuzina:
		var cat := battle.opponent as Field.Kuzina
		titles.visible = mode==Mode.FIGHT
		score.advance(dt,cat.stage,not titles.visible)
		radio.stream_paused = not titles.visible
		if cat.grounded:
			if radio.playing: radio.stop()
		elif cat.takeoff>0. and not cleared and titles.visible:
			cleared = true
			radio.stream = preload("res://assets/audio/kv_clear.ogg")
			radio.play()
		titles.grounded = cat.grounded
		runway_water.set_shader_parameter("clearance",1.-cat.takeoff/2.45 if cat.takeoff>0. else -1.)
		rotor_audio.stream_paused = not titles.visible
		rotor_audio.global_position = cat.rig.global_position+Vector3.UP*5.
		rotor_audio.pitch_scale = .57+.48*cat.rig.rpm
		rotor_audio.volume_db = linear_to_db(.001+.126*cat.rig.rpm*cat.engines())
		if titles.visible:
			alarms.advance(dt,cat.stage==3,sun)
			exhaust.kuzina(dt,cat)
			titles.display(battle.seconds,cat.bar_ratio(),cat.stage,cat.hint())
		return
	if titles.regent:
		var guard := battle.opponent as Field.Regent
		titles.visible = mode==Mode.FIGHT and guard!=null
		if not guard: return
		score.advance(dt,3 if guard.enraged() else 2,mode!=Mode.FIGHT)
		if titles.visible:
			alarms.advance(dt,guard.enraged(),sun)
			exhaust.regent(dt,guard)
			exhaust.tick(dt,guard,0.)
			titles.display(battle.seconds,float(guard.hp)/guard.hull,2 if guard.enraged() else 1,guard.hint())
		return
	titles.visible = mode==Mode.FIGHT and battle.introduced
	score.advance(dt,battle.rules.phase,mode!=Mode.FIGHT)
	if titles.visible:
		alarms.advance(dt,battle.rules.phase==3,sun)
		if battle.escort is Field.Regent: exhaust.regent(dt,battle.escort)
		exhaust.update_machine(dt,battle.director)
		titles.display(battle.seconds,float(battle.director.hp)/Field.Machine.HULL,
			battle.director.stage,battle.instruction())
		titles.press_time = battle.press.remaining

func _unhandled_input(event: InputEvent) -> void:
	if ended: return
	if escape or landing or shutdown or intro>=0.:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE]:
			if escape or landing or shutdown:
				finish(true)
				return
			if titles.kuzina: score.current.seek(KUZINA_INTRO)
			if titles.shustrik: score.current.seek(SHUSTRIK_INTRO)
			if battle.director:
				battle.director.position.z = -28.
				score.current.seek(11.)
			_release()
		return
	# A drill changes only the next selection. Never cut short a telegraph.
	if mode==Mode.FIGHT and event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.keycode if event.keycode else event.physical_keycode
		if code>=KEY_F1 and code<=(KEY_F8 if titles.shustrik else KEY_F5):
			if battle.introduced:
				hud.note(battle.director.drill(code-KEY_F1))
			elif battle.opponent is Field.Regent or battle.opponent is Field.Kuzina or battle.opponent is Field.Shustrik:
				hud.note(battle.opponent.drill(code-KEY_F1))
			return
	var opened := titles.shustrik and mode==Mode.FIGHT
	super._unhandled_input(event)
	if opened and mode==Mode.PAUSE:
		var guide := hud.label(hud.panel,
			"F1 Срез     •     F2 Двойной шаг     •     F3 Разворот     •     F4 Замыкание\n"+
			"F5 Стрелка     •     F6 Рогатка     •     F7 Отбой     •     F8 Росчерк",17,Title.Ink.GOLD)
		guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		guide.size = Vector2(840,52)
		guide.position = hud.panel.size*.5+Vector2(-420,181)

func _menu() -> void:
	get_tree().change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))

func finish(win: bool) -> void:
	if ended: return
	ended = true
	titles.hide()
	hud.show()
	hud.hide_battle()
	hud.status.hide()
	hud.hint.hide()
	hud.fade = 0.
	score.stop()
	if radio: radio.stop()
	if rotor_audio: rotor_audio.stop()
	sound.garage()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var result := "Регент повержен" if trial==Field.Trial.DUEL else "Руководство эвакуировано"
	if trial==Field.Trial.SHUSTRIK: result = "Багги остановлен • Шустрик в порядке"
	if trial==Field.Trial.KUZINA: result = "КВ-02 на земле • Кузина в порядке"
	hud.menu(result if win and battle.completed else "Испытание завершено")
	hud.button("Ещё раз",-204,-26,192,func(): get_tree().reload_current_scene())
	hud.button("Главное меню",12,-26,192,_menu)
