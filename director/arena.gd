extends "res://main.gd"
## Isolated test encounter. The story path and profile settlement remain untouched.
const Field = preload("res://director/field.gd")
const Title = preload("res://ui/director_title.gd")
const Escape = preload("res://director/escape.gd")
var exhaust := preload("res://director/machine_fx.gd").new()
var escape: Escape
var battle: Field
var titles := Title.new()
var music := AudioStreamPlayer.new()
var shot_camera: Camera3D
var intro := -1.
var ended := false

func _ready() -> void:
	profile.path = "user://bm09-lab.save"
	leave_session.connect(_menu)
	super._ready()
	add_child(titles)
	titles.hide()
	add_child(music)
	music.bus = "Music"
	music.volume_db = -11.
	music.stream = preload("res://assets/audio/director.mp3")
	music.finished.connect(_pursuit)
	board()
	launch()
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
	hud.note("Полигон 09  •  Уничтожьте Чертополох   /   ЛКМ — огонь")

func _pursuit() -> void:
	if ended: return
	music.stream = preload("res://assets/audio/pursuit.ogg")
	music.play()

func create_field() -> Run:
	var court := Field.Court.new()
	world.add_child(court)
	court.build(art)
	battle = Field.new()
	battle.press.locked.connect(func(_point: Vector3): sound.cue("wave",-7.,"SFX"))
	battle.press.dropped.connect(func(point: Vector3):
		exhaust._shockwave(point,battle.press.RADIUS,exhaust.FUCHSIA)
		exhaust.quake.emit(point,.28)
		sound.at("crash",point,-4.))
	battle.reveal.connect(_reveal)
	battle.evacuating.connect(_evacuate_pilot)
	return battle

func _impact(point: Vector3) -> void:
	fx.blast(point)
	sound.at("detonate",point,-9.)

func _reveal() -> void:
	battle.director.fired.connect(_impact)
	intro = 0.
	hud.fade = 0.
	if hud.gauges: hud.gauges.hit_time = 0.
	shot_camera = Camera3D.new()
	world.add_child(shot_camera)
	shot_camera.make_current()
	shot_camera.fov = 52.
	handling.reset(actor)
	speed = 0.
	music.play()
	_frame_intro()

func _frame_intro(dt := 0.) -> void:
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
	intro = -1.
	shot_camera.queue_free()
	camera.make_current()
	hud.show()
	titles.show()
	battle.guns.taps = 0
	var delta_pos := actor.to_local(battle.director.position)
	battle.guns.look = Vector2(atan2(-delta_pos.x,-delta_pos.z),0.)
	view.update(0.,actor,camera,battle.guns)
	titles.display(battle.seconds,1.,1,"БМ-09   /   Девять жизней")

func _evacuate_pilot() -> void:
	var boss := battle.director
	escape = Escape.new()
	world.add_child(escape)
	escape.begin(boss.rig,art,boss.stage,boss.clock)
	escape.launched.connect(func(): sound.cue("evac",-10.,"SFX"))
	sound.cue("latch",-14.,"SFX")
	titles.hide()
	hud.hide()

func _physics_process(dt: float) -> void:
	if ended: return
	if escape:
		fx.tick(dt,actor,0.)
		exhaust.tick(dt,actor,0.)
		if escape.tick(dt): finish(true)
		return
	if intro>=0.:
		intro += dt
		if intro>=11.: _release()
		else: _frame_intro(dt)
		return
	super._physics_process(dt)
	if ended or escape: return
	if intro>=0.:
		hud.hide()
		return
	titles.visible = mode==Mode.FIGHT and battle.introduced
	music.stream_paused = mode!=Mode.FIGHT
	if titles.visible:
		exhaust.update_machine(dt,battle.director)
		titles.display(battle.seconds,float(battle.director.hp)/Field.Machine.HULL,
			battle.director.stage,battle.instruction())
		titles.press_time = battle.press.remaining

func _unhandled_input(event: InputEvent) -> void:
	if ended: return
	if escape or intro>=0.:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE]:
			if escape:
				finish(true)
				return
			battle.director.position.z = -28.
			music.seek(11.)
			_release()
		return
	super._unhandled_input(event)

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
	music.stop()
	sound.garage()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.menu("Руководство эвакуировано" if win and battle.completed else "Испытание завершено")
	hud.button("Ещё раз",-204,-26,192,func(): get_tree().reload_current_scene())
	hud.button("Главное меню",12,-26,192,_menu)
