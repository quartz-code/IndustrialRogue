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
var points: Array[Vector3] = [
	Vector3(-4.3,1.45,2),Vector3(-4.3,1.45,0),Vector3(-4.3,1.45,-2),
	Vector3(-.5,1.45,1.1),Vector3(.5,1.45,1.1),Vector3(0,1.55,0),Vector3(4.5,1.45,1)]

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
	art.collider(car,Vector3(2.7,2,3.55)).position.y = 1
	art.chassis(car)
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

func refresh(moving := -1, origin := Vector3.ZERO) -> void:
	if is_instance_valid(rack):
		rack.hide()
		rack.queue_free()
	rack = art.group(world)
	for i in 3:
		var pos := points[i]
		var available := profile.owned[i] and not profile.slots.has(i) and held != i
		if available:
			var part_node := art.module(rack,pos-Vector3.UP*.265,i)
			part_node.rotation.y = PI/2
			if moving==i:
				assembly.travel(part_node,origin,false)
		var title: String = Parts.NAMES[i] if profile.owned[i] else "Щит  /  24 кр."
		art.sign3(rack,pos+Vector3(-.6,.68,0),title,Art.MINT if available else Art.WHITE,.004).rotation.y = PI/2
	for i in 2:
		var part := profile.slots[i]
		if held>=0:
			assembly.marks(art,rack,points[3+i],part<0)
		if part >= 0 or held >= 0:
			var model := art.module(rack,points[3+i]-Vector3.UP*.064,part if part>=0 else held,part<0)
			if moving==3+i:
				assembly.travel(model,origin,true)
		else:
			art.sign3(rack,points[3+i]-Vector3.UP*.18,"0%d"%(i+1),Art.MINT,.003)
	hud.status.text = "ЦЕХ   /   07      %d КР.\n%d м/с    •    сбор %d м    •    корпус %d\n%s"%[
		profile.credits,profile.speed(),profile.radius(),profile.hull(),
		"В руках   /   "+Parts.NAMES[held] if held>=0 else "Стенд слева    /    Терминал справа"]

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
			purchase(key-KEY_1+2)
		elif key == KEY_E and mode == Mode.SHOP:
			interact(target)

func _physics_process(delta: float) -> void:
	if mode == Mode.SHOP:
		var walk := Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized()
		actor.velocity = actor.basis*walk*4.8
		actor.move_and_slide()
		actor.position.z = maxf(actor.position.z,-8.1)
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
	target = -1
	var best := .88
	for i in points.size():
		var offset := points[i]-camera.global_position
		var score := -camera.global_basis.z.dot(offset.normalized())
		if offset.length() > (3.8 if i == 5 else 3.0):
			continue
		if i in [3,4] and (actor.position.z<.15 or (held<0 and profile.slots[i-3]<0)):
			continue
		if i == 5 and held>=0:
			continue
		if score > best:
			best = score
			target = i
	var msg := "WASD  •  мышь    /    Подойдите к кабине и нажмите E    /    Esc — пауза"
	if held>=0:
		msg = "Наведите на гнездо сзади    /    E у стенда — вернуть"
	match target:
		0,1,2:
			msg = "E   /   Вернуть на стенд" if held>=0 else "E   /   Взять   •   "+Parts.ROLE[target]+"\n"+Parts.compare(profile,target)
			if held<0 and not profile.owned[target]:
				msg = "Доступно в терминале за 24 кр."
			elif held<0 and profile.slots.has(target):
				msg = "Уже установлено"
		3,4:
			var old := profile.slots[target-3]
			if held>=0 and old>=0:
				msg = "Занято   /   Верните деталь на стенд или выберите другое гнездо"
			else:
				msg = ("E   /   Закрепить   •   " if held>=0 else "E   /   Снять   •   ")+Parts.compare(profile,held if held>=0 else old)
		5: msg = "E   /   В кабину    •    Выезд через ворота"
		6: msg = "E   /   Открыть терминал"
	hud.hint.text = msg

func interact(index: int) -> void:
	if mode!=Mode.SHOP:
		return
	hud.dismiss_result()
	var moving := -1
	var source := Vector3.ZERO
	match index:
		0,1,2:
			if held>=0:
				sound.at("pickup",points[index])
				source = assembly.release()
				moving = held
				held = -1
			elif profile.owned[index] and not profile.slots.has(index):
				sound.at("pickup",points[index])
				held = index
				assembly.pickup(art,camera,index,points[index])
		3,4:
			var empty := profile.slots[index-3]<0
			if empty == (held<0):
				return
			moving = index if empty else profile.slots[index-3]
			source = assembly.release() if empty else points[index]
			if profile.fit(index-3,held if empty else -1):
				if empty:
					held = -1
				sound.at("lock",points[index])
				hud.note("Узел закреплён" if empty else "Модуль возвращён на стенд")
				if not profile.save():
					hud.note("Сборка только в памяти. Ошибка записи.")
		6:
			terminal()
			return
		5:
			if held < 0:
				board()
				return
	refresh(moving,source)

const Run = preload("res://run.gd")
var run: Run
var speed := 0.0

func board() -> void:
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
	Vehicle.setup(art,actor,true)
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
	speed = handling.step(delta,actor,throttle,turn,brake,profile.speed())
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
		run.safe_drive>0,run.reloads[1]>11.5,run.safe>run.immunity-.24)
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
	hud.store(profile,purchase,message)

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
