extends Node3D

const Vehicle = preload("res://models/vehicle.gd")
const Rendering = preload("res://rendering.gd")
const Fx = preload("res://fx.gd")
var fx: Fx
var sound := preload("res://sound.gd").new()
const Handling = preload("res://handling.gd")
const Preferences = preload("res://preferences.gd")
const Art = preload("res://art.gd")
const Parts = preload("res://parts.gd")
const Profile = preload("res://profile.gd")
const Hud = preload("res://hud.gd")
enum Mode { SHOP, DRIVE, FIGHT, PAUSE, CARDS, STORE }
var mode := Mode.SHOP
var previous := Mode.SHOP
var prefs := Preferences.new()
var handling := Handling.new()
var sun := DirectionalLight3D.new()
var art := Art.new()
var profile := Profile.new()
var hud := Hud.new()
var world: Node3D
var actor: CharacterBody3D
var camera: Camera3D
var rack: Node3D
var car: StaticBody3D
var assembly := preload("res://assembly.gd").new()
var held := -1
var target := -1
const Service=preload("res://models/service.gd")
const OPEN_ANGLE:=1.32
var objects:Dictionary={}
var hood:Node3D
var hood_motion:Tween
var hood_busy:=false
var last_focus:=-2
var page:=0
var driving_stats:Dictionary={}

func _ready() -> void:
	get_tree().auto_accept_quit = false
	add_child(sound)
	add_child(hud)
	var env := Environment.new()
	art.sky(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bdc2c7")
	env.ambient_light_energy = .67
	var sky := WorldEnvironment.new()
	sky.environment = env
	add_child(sky)
	add_child(sun)
	sun.rotation_degrees = Vector3(-39,-58,0)
	sun.shadow_enabled = true
	sun.light_energy = .54
	Rendering.light(env,sun)
	prefs.restore()
	apply_settings()
	var loaded := profile.restore()
	garage()
	hud.note("ЗЕНИТ   //   Инженер 07, техника числится за вами.")
	if not loaded:
		hud.note("Ошибка профиля. Запись отключена, исходный файл сохранён.")

func apply_settings() -> void:
	var options := prefs.values
	var master := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(master, options.volume<=0)
	AudioServer.set_bus_volume_db(master,linear_to_db(maxf(.001,options.volume)))
	Rendering.quality(options.quality)
	sun.shadow_enabled = options.quality>0
	if world and world.has_node("BayLight"):
		world.get_node("BayLight").shadow_enabled = options.quality>0
	get_viewport().msaa_3d = Viewport.MSAA_2X if options.quality==2 else Viewport.MSAA_DISABLED
	if DisplayServer.get_name()!="headless":
		var full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN,DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
		if full!=options.fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if options.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	if camera:
		camera.fov = prefs.values.fov-16 if previous==Mode.SHOP else prefs.values.fov

func change_setting(key: String, value: Variant) -> void:
	prefs.update(key,value)
	apply_settings()
	if not prefs.save():
		hud.note("Настройки действуют только до выхода")

func unpause() -> void:
	if mode==Mode.PAUSE:
		resume(previous)

func clear_world() -> void:
	rack = null
	if world:
		remove_child(world)
		world.queue_free()
	world = art.group(self)

func garage() -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 23
	sound.garage()
	hud.hide_battle()
	clear_world()
	art.garage(world)
	car = StaticBody3D.new()
	world.add_child(car)
	art.collider(car,Vector3(2.92,2,4.04)).position.y = 1
	art.chassis(car)
	hood=Service.bay(art,car)
	hood.rotation.x=OPEN_ANGLE if profile.hood_open else 0.
	Service.shelves(art,world)
	actor = CharacterBody3D.new()
	world.add_child(actor)
	actor.position = Vector3(2.44,0,4.35)
	actor.rotation.y = .568
	art.collider(actor,Vector3(.58,1.8,.58)).position.y = .91
	camera = Camera3D.new()
	actor.add_child(camera)
	camera.position.y = 1.64
	camera.fov = prefs.values.fov-16
	camera.rotation.x = -.113
	held = -1
	target = -1
	refresh()
	resume(Mode.SHOP)
	focus()

func refresh() -> void:
	if is_instance_valid(rack):
		rack.hide()
		rack.queue_free()
	rack=art.group(world)
	objects.clear()
	Service.storage(art,rack,profile,held,objects)
	Service.mounts(art,rack,profile,held,objects)
	var missing:=profile.missing()
	var stats:=profile.stats(profile.mounted)
	hud.status.text = "ЦЕХ   /   07      %d КР.\n%d м/с    •    сбор %d м    •    корпус %d\n%s"%[
		profile.credits,stats.speed,stats.radius,stats.hull,
		"В руках   /   "+Parts.title(held) if held>=0 else ("Готов к выезду" if missing.is_empty() else "До выезда   /   %d пункт."%missing.size())]
	target=-1
	last_focus=-2

func toggle_hood() -> void:
	if hood_busy: return
	hood_busy=true
	sound.at("pickup",Parts.HINGE)
	hood_motion=hood.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	hood_motion.tween_property(hood,"rotation:x",0. if profile.hood_open else OPEN_ANGLE,.47)
	hood_motion.tween_callback(func():
		profile.hood_open=not profile.hood_open
		hood_busy=false
		if not profile.save(): hud.note("Положение капота не сохранено")
		sound.at("lock",Parts.HINGE)
		refresh())

func resume(next: Mode) -> void:
	mode = next
	hud.panel.hide()
	hud.cross.visible = mode == Mode.SHOP
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mode == Mode.SHOP:
		assembly.swing += event.relative*.00032
		actor.rotate_y(-event.relative.x*.0025*prefs.values.sensitivity)
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*.0025*prefs.values.sensitivity,-1.4,1.4)
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if mode==Mode.SHOP and key in [KEY_Q,KEY_ESCAPE]:
			if hood_busy and key==KEY_ESCAPE:
				hood_motion.kill()
				hood_busy=false
				hood.rotation.x=OPEN_ANGLE if profile.hood_open else 0.
				return
			if assembly.busy():
				assembly.cancel(self)
				return
			if held>=0:
				put_back()
				return
		if mode==Mode.STORE and key==KEY_TAB:
			change_page()
			return
		if mode==Mode.FIGHT and key in [KEY_Q,KEY_F]:
			if run.use_ability(0 if key==KEY_Q else 1,actor.position):
				sound.cue("shield" if key==KEY_Q else "wave",-13,"SFX")
				fx.ability(0 if key==KEY_Q else 1,actor.position)
				hud.note("Защита на 3 с" if key==KEY_Q else "Ударная волна   /   Остановка на 2 с")
			return
		if mode==Mode.CARDS and key==KEY_R:
			reroll()
			return
		if mode == Mode.CARDS and KEY_1<=key and key<=KEY_3:
			pick(key-KEY_1,run.generation)
			return
		if key == KEY_ESCAPE:
			if mode in [Mode.PAUSE,Mode.STORE]:
				resume(previous)
			elif mode in [Mode.SHOP,Mode.DRIVE,Mode.FIGHT]:
				previous = mode
				mode = Mode.PAUSE
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				sound.cue("menu")
				hud.pause(prefs.values,change_setting,unpause)
		elif mode == Mode.STORE and key in [KEY_1,KEY_2,KEY_3]:
			var id:=key-KEY_1+2+page*3
			if id<Parts.PRICE.size(): purchase(id)
		elif key == KEY_E and mode == Mode.SHOP:
			focus()
			interact(target)

func inspection_height() -> float:
	var x := absf(actor.position.x)
	var z := absf(actor.position.z+2.42)
	return 1.64 + .38*(1.-smoothstep(.72,1.56,x))*(1.-smoothstep(.22,1.02,z)) if profile.hood_open else 1.64

func _physics_process(delta: float) -> void:
	if mode == Mode.SHOP:
		var walk := Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized()
		actor.velocity = actor.basis*walk*4.8
		actor.move_and_slide()
		actor.position.z = maxf(actor.position.z,-8.1)
		camera.position.y=lerpf(camera.position.y,inspection_height(),1-exp(-delta*9))
		sound.walk(delta,actor)
		assembly.follow(delta,camera,actor.velocity)
		focus()
	elif mode in [Mode.DRIVE, Mode.FIGHT]:
		drive(delta,axis(KEY_W,KEY_S),axis(KEY_A,KEY_D),Input.is_physical_key_pressed(KEY_SPACE))
		if mode == Mode.FIGHT:
			combat(delta)

func axis(plus: Key, minus: Key) -> float:
	return float(Input.is_physical_key_pressed(plus))-float(Input.is_physical_key_pressed(minus))

func focus() -> void:
	if assembly.busy() or hood_busy:
		hud.inspect.hide()
		hud.hint.text="Монтаж   /   Esc отменить" if assembly.busy() else "Капот   /   привод"
		last_focus=-2
		return
	target=assembly.aim(self)
	if target==last_focus: return
	last_focus=target
	hud.inspect.hide()
	hud.cross.modulate=Color.WHITE
	var msg:="WASD   /   E — осмотр и сборка   /   Кабина сбоку   /   Esc — пауза"
	if held>=0:
		msg="Q — на стеллаж   /   Наведите на крепление"
		if Parts.spec(held).kind in ["motor","cell","cooler"] and not profile.hood_open:
			msg="E — откройте капот спереди   /   Q — вернуть"
	if target==5:
		msg="E   /   В кабину" if profile.missing().is_empty() else "E   /   Проверить готовность"
	elif target==6:
		msg="E   /   Терминал снабжения" if held<0 else "Q   /   Сначала верните деталь"
	elif target==7:
		msg="E   /   Закрыть капот" if profile.hood_open else "E   /   Открыть капот"
	elif Parts.MOUNTS.has(target):
		var site:Dictionary=Parts.MOUNTS[target]
		var old:=profile.at(target)
		if held>=0 and not profile.compatible(target,held):
			hud.cross.modulate=Art.RED
			msg=site.title+"   /   Несовместимо   •   Q вернуть"
		elif held>=0 and old>=0:
			hud.cross.modulate=Service.ORANGE
			msg=site.title+"   /   Занято   •   Q вернуть"
		elif held>=0 or old>=0:
			hud.show_part(profile,held if held>=0 else old,target,held<0)
			msg=("E   /   Снять   •   " if held<0 else "E   /   Установить   •   ")+site.title
			if held>=0: msg+="    Q   /   Вернуть"
		else:
			msg=site.title+"   /   Пусто"
	elif target>=0:
		var id:=target if target<3 else target-16
		if held>=0:
			msg="E или Q   /   Вернуть на свой стеллаж"
		elif not profile.owns(id):
			msg="%s   /   Терминал   •   %d кр."%[Parts.title(id),Parts.PRICE[Parts.spec(id).buy]]
		elif id in profile.mounted.values():
			msg=Parts.title(id)+"   /   На машине"
		else:
			hud.show_part(profile,id,-1,false)
			msg="E   /   Взять   •   "+Parts.title(id)
	hud.hint.text=msg

func put_back() -> void:
	if held>=0 and not assembly.busy() and not hood_busy:
		assembly.begin(self,Parts.storage(held),held,false)

func interact(index:int) -> void:
	if mode!=Mode.SHOP or assembly.busy() or hood_busy or index<0: return
	hud.dismiss_result()
	if index==7:
		toggle_hood()
	elif index==6:
		if held<0:
			page=0
			terminal()
	elif index==5:
		board()
	elif Parts.MOUNTS.has(index):
		if not profile.accessible(index): return
		if held>=0 and profile.can_fit(index,held):
			assembly.begin(self,index,held,false)
		elif held<0 and profile.at(index)>=0:
			assembly.begin(self,index,profile.at(index),true)
	else:
		var id:=index if index<3 else index-16
		if held>=0:
			put_back()
		elif objects.has(index) and profile.owns(id) and id not in profile.mounted.values():
			assembly.begin(self,index,id,true)

const Run = preload("res://run.gd")
var run: Run
var speed := 0.0

func board() -> void:
	if mode!=Mode.SHOP or assembly.busy() or hood_busy or held>=0: return
	var missing:=profile.missing()
	if not missing.is_empty():
		hud.note("МАШИНА НЕ ГОТОВА\n"+"\n".join(missing))
		return
	hud.inspect.hide()
	driving_stats=profile.stats(profile.mounted)
	sound.start()
	car.hide()
	car.collision_layer = 0
	rack.hide()
	actor.position = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	camera.fov = prefs.values.fov
	camera.rotation = Vector3.ZERO
	camera.position = Vector3(0,1.65,-.48)
	var hit: CollisionShape3D = actor.get_child(0)
	var shape := CylinderShape3D.new()
	shape.radius = 1.28
	shape.height = 1.6
	hit.shape = shape
	Vehicle.setup(art,actor,true,profile.mounted)
	handling.reset(actor)
	hud.transition()
	art.cockpit(camera)
	fx = Fx.new()
	world.add_child(fx)
	speed = 0
	resume(Mode.DRIVE)
	hud.status.text = "Z  /  07     •     %d м/с     •     корпус %d"%[profile.speed(),profile.hull()]
	hud.hint.text = "W S   ход   •   A D   руль   •   Пробел   тормоз"

func drive(delta: float, throttle: float, turn: float, brake: bool) -> void:
	speed = handling.step(delta,actor,throttle,turn,brake,driving_stats.speed,driving_stats.accel,driving_stats.grip*.01 if mode==Mode.FIGHT else 1.)
	sound.drive(delta,speed,brake,handling.bump)
	handling.view(delta,camera,prefs.values.shake)
	Vehicle.animate(actor,delta,speed,handling.steer)
	fx.tick(delta,actor,speed)
	if mode == Mode.DRIVE:
		Vehicle.instruments(camera,delta,speed,1,0)
	if mode == Mode.DRIVE and actor.position.z < -8.45:
		launch()

func launch() -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 68
	world.remove_child(actor)
	clear_world()
	world.add_child(actor)
	art.arena(world)
	run = Run.new()
	world.add_child(run)
	run.setup(profile)
	fx = Fx.new()
	world.add_child(fx)
	run.destroyed.connect(func(pos: Vector3) -> void: sound.at("burst",pos))
	run.struck.connect(func(_origin: Vector3,pos: Vector3) -> void: sound.at("pulse",pos,-20))
	run.experienced.connect(func() -> void: sound.cue("xp",-22))
	run.hurt.connect(func(_pos: Vector3) -> void: sound.cue("damage",-12,"SFX"))
	run.destroyed.connect(fx.blast)
	run.struck.connect(fx.strike)
	run.hurt.connect(func(_from: Vector3) -> void: handling.shock())
	run.collected.connect(hud.note)
	actor.position = Vector3(0,0,20)
	actor.rotation = Vector3.ZERO
	speed = 0
	handling.reset(actor)
	hud.transition()
	resume(Mode.FIGHT)
	hud.hint.text = ""
	hud.note("Собирайте шестерёнки и ящики с флажками")

func combat(delta: float) -> void:
	if mode != Mode.FIGHT:
		return
	var searching := not run.found
	run.tick(delta,actor)
	if searching and run.found:
		hud.note("Чертёж получен    /    Сканер доступен после вылазки")
	hud.battle(run,actor)
	Vehicle.instruments(camera,delta,speed,float(run.hp)/run.max_hp,float(run.xp)/run.need,
		run.safe_drive>0,run.reloads[1]>run.durations[1]-.5,run.safe>run.immunity-.24)
	if run.hp<=0 or run.seconds<=0:
		finish(run.hp>0)
	elif run.pending>0:
		offer()

func finish(win: bool) -> void:
	if mode != Mode.FIGHT:
		return
	var reward := run.kills*3
	profile.credits += reward
	profile.outings += 1
	profile.blueprint = profile.blueprint or run.found
	var saved := profile.save()
	var title := "Смена завершена" if win else "Эвакуация"
	garage()
	sound.cue("success" if win else "evac",-14,"Music")
	hud.result(win,run.kills,reward,run.level)
	if not saved:
		hud.note("%s   /   +%d кр. только в памяти. Ошибка записи."%[title,reward])

var unlock_at := 0

func offer() -> void:
	mode = Mode.CARDS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	sound.cue("level")
	run.roll()
	hud.cards(run,pick,reroll)
	unlock_at = Time.get_ticks_msec()+180

func reroll() -> void:
	if mode==Mode.CARDS and run.reroll():
		sound.cue("menu")
		hud.cards(run,pick,reroll)
		unlock_at = Time.get_ticks_msec()+180

func pick(index: int, token: int) -> void:
	if mode!=Mode.CARDS or Time.get_ticks_msec()<unlock_at:
		return
	if run.choose(index,token):
		sound.cue("choose")
		hud.selected(index)
		hud.note("Усиление подключено")
		if run.pending:
			offer()
		else:
			resume(Mode.FIGHT)

func terminal(message := "") -> void:
	previous = Mode.SHOP
	mode = Mode.STORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if message.is_empty():
		sound.cue("menu")
	hud.store(profile,purchase,message,page,change_page)

func change_page() -> void:
	page=(page+1)%3
	terminal()

func purchase(id: int) -> void:
	if mode!=Mode.STORE or profile.owned[id] or (id==4 and not profile.blueprint):
		return
	if profile.credits<Parts.PRICE[id]:
		terminal("Недостаточно кредитов")
	elif profile.buy(id):
		refresh()
		sound.cue("buy")
		terminal("Куплено    /    "+Parts.NAMES[id])
	else:
		terminal("Ошибка записи. Оплата отменена.")

var closing := false

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or closing or not is_inside_tree():
		return
	closing = true
	var tree := get_tree()
	tree.paused = true
	# Release looped streams while the mixer is still running.
	sound.queue_free()
	await tree.process_frame
	await tree.create_timer(.2,true,false,true).timeout
	tree.quit()
