extends "res://main.gd"
## Isolated test encounter. The story path and profile settlement remain untouched.
const Field = preload("res://director/field.gd")
const Title = preload("res://ui/director_title.gd")
const CrownFall = preload("res://director/crown_fall.gd")
const Escape = preload("res://director/escape.gd")
@export var trial := Field.Trial.THISTLE
var foley := preload("res://director/foley.gd").new()
var exhaust := preload("res://director/machine_fx.gd").new()
var escape: Escape
var fall: CrownFall
var battle: Field
var titles := Title.new()
var score := preload("res://director/score.gd").new()
var alarms := preload("res://director/alarms.gd").new()
var shot_camera: Camera3D
var intro := -1.
var ended := false
var hit_stop := 0.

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
	world.add_child(foley)
	battle.cue.connect(foley.at)
	exhaust.cue.connect(func(id: String, p: Vector3, db: float):
		if foley.CLIPS.has(id): foley.at(id,p,db)
		else: sound.at(id,p,db))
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
	if battle.opponent is Field.Regent:
		score.duel()
		titles.regent = true
		_start_camera()
		_frame_intro()
	else:
		hud.note("Полигон 09  •  Уничтожьте Чертополох   /   ЛКМ — огонь")

func watch_boss(field: Run) -> void:
	field.boss_arrived.connect(func(rank: int):
		hud.note("%s • Ранг %d   /   Уходите с линии огня" % [battle.reinforcement().to_upper(),rank]))
	field.boss_fired.connect(func(p: Vector3): sound.at(Parts.spec(19).mesh,p,-9.))

func create_field() -> Run:
	var court := Field.Court.new()
	world.add_child(court)
	court.build(art)
	battle = Field.new()
	battle.trial = trial
	battle.module_hit.connect(func(part: Field.Machine.Modules.Part, point: Vector3):
		titles.show_part(part.label,part.hp,part.capacity,battle.seconds)
		exhaust.damage_part(part,point))
	battle.press.locked.connect(func(p: Vector3): foley.at("press_lock",p,-13.))
	battle.press.dropped.connect(func(point: Vector3):
		exhaust._shockwave(point,battle.press.RADIUS,exhaust.FUCHSIA)
		exhaust.quake.emit(point,.28)
		# One strike, even with both wing hammers down.
		if point==battle.press.anchor: foley.at("press",point,-8.))
	battle.special_impact.connect(func(point: Vector3, radius: float):
		exhaust._shockwave(point,radius,exhaust.FUCHSIA if battle.introduced else exhaust.ORANGE)
		exhaust.quake.emit(point,minf(.24,radius*.018))
		if is_equal_approx(radius,1.65) or is_equal_approx(radius,Field.Regent.Special.SHELL_RADIUS):
			sound.at("detonate",point,-15.))
	battle.reveal.connect(_reveal)
	battle.evacuating.connect(_evacuate_pilot)
	battle.regent_felled.connect(_topple)
	return battle

func _impact(point: Vector3) -> void:
	fx.blast(point)
	foley.at("quartz",point,-9.)

func _reveal() -> void:
	battle.director.fired.connect(_impact)
	titles.regent = false
	score.start()
	_start_camera()
	_frame_intro()

func _start_camera() -> void:
	intro = 0.
	foley.stop()
	titles.part_until = 0.
	hud.hide()
	hud.fade = 0.
	if hud.gauges: hud.gauges.hit_time = 0.
	shot_camera = Camera3D.new()
	world.add_child(shot_camera)
	shot_camera.make_current()
	shot_camera.fov = 52.
	handling.reset(actor)
	speed = 0.

func _frame_intro(dt := 0.) -> void:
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
	intro = -1.
	shot_camera.queue_free()
	camera.make_current()
	hud.show()
	titles.show()
	battle.guns.taps = 0
	var target: Node3D = battle.opponent if titles.regent else battle.director
	var delta_pos := actor.to_local(target.position)
	battle.guns.look = Vector2(atan2(-delta_pos.x,-delta_pos.z),0.)
	view.update(0.,actor,camera,battle.guns)
	titles.display(battle.seconds,1.,1,"Перекрёстный залп и таран" if titles.regent else "БМ-09   /   Девять жизней")

func _last_shot(block: Node3D) -> void:
	hud.hide()
	actor.hide()
	titles.finale(.001,battle.precision)
	if battle.precision:
		hit_stop = .21
		exhaust._burst(block.global_position,24,12.)
		foley.at("shear",block.global_position,-7.)

func _topple(guard: Field.Regent) -> void:
	if guard.copy:
		# Never take the camera or stop the director's attacks for an assist.
		exhaust.rupture(guard.position+Vector3.UP*2.,2.4,exhaust.ORANGE)
		for part in guard.modules.parts:
			exhaust.shed(part,guard.basis*Vector3(signf(guard.to_local(part.mount.global_position).x),.25,.36))
		return
	fall = CrownFall.new()
	world.add_child(fall)
	fall.begin(guard,exhaust,float(prefs.values.shake))
	_last_shot(guard.fuse)

func _after_fall() -> void:
	hit_stop = 0.
	if battle.completed:
		finish(true)
		return
	fall.hide()
	fall.queue_free()
	fall = null
	exhaust.clear_wreck()
	actor.show()
	battle._arrive()

func _evacuate_pilot() -> void:
	var boss := battle.director
	escape = Escape.new()
	world.add_child(escape)
	_last_shot(boss.fuse)
	escape.begin(boss.rig,art,boss.stage,boss.clock,boss.modules,exhaust,float(prefs.values.shake))
	escape.launched.connect(func(): sound.cue("evac",-10.,"SFX"))
	sound.cue("latch",-14.,"SFX")

func _physics_process(dt: float) -> void:
	if ended: return
	if hit_stop>0.:
		hit_stop = maxf(0.,hit_stop-dt)
		titles.finale(.21-hit_stop,true)
		return
	if fall:
		fx.tick(dt,actor,0.)
		exhaust.tick(dt,actor,0.)
		if fall.tick(dt): _after_fall()
		else: titles.finale(fall.elapsed,battle.precision)
		return
	if escape:
		fx.tick(dt,actor,0.)
		exhaust.tick(dt,actor,0.)
		if escape.tick(dt): finish(true)
		else: titles.finale(escape.elapsed,battle.precision)
		return
	if intro>=0.:
		intro += dt
		score.advance(dt,1,false)
		alarms.advance(dt,false,sun)
		if intro>=(3.8 if titles.regent else 11.): _release()
		else: _frame_intro(dt)
		return
	foley.pause(mode!=Mode.FIGHT)
	super._physics_process(dt)
	if ended or escape or fall: return
	if battle.completed:
		finish(true)
		return
	if intro>=0.:
		hud.hide()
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
	if fall or escape or intro>=0.:
		if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE,KEY_SPACE]:
			if fall:
				_after_fall()
				return
			if escape:
				finish(true)
				return
			if not titles.regent:
				battle.director.position.z = -28.
				score.current.seek(11.)
			_release()
		return
	# A drill changes only the next selection. Never cut short a telegraph.
	if mode==Mode.FIGHT and event is InputEventKey and event.pressed and not event.echo:
		var code: Key = event.keycode if event.keycode else event.physical_keycode
		if code>=KEY_F1 and code<=KEY_F5:
			if battle.introduced:
				hud.note(battle.director.drill(code-KEY_F1))
			elif battle.opponent is Field.Regent:
				hud.note(battle.opponent.drill(code-KEY_F1))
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
	score.stop()
	foley.stop()
	sound.garage()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var result := "Регент повержен" if trial==Field.Trial.DUEL else "Руководство эвакуировано"
	hud.menu(result if win and battle.completed else "Испытание завершено")
	hud.button("Ещё раз",-204,-26,192,func(): get_tree().reload_current_scene())
	hud.button("Главное меню",12,-26,192,_menu)
