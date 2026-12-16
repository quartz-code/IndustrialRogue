extends Node3D

const Art = preload("res://art.gd")
const Parts = preload("res://parts.gd")
const Profile = preload("res://profile.gd")
const Hud = preload("res://hud.gd")
enum Mode { SHOP, DRIVE, FIGHT, PAUSE, CARDS, STORE }
var mode := Mode.SHOP
var previous := Mode.SHOP
var art := Art.new()
var profile := Profile.new()
var hud := Hud.new()
var world: Node3D
var actor: CharacterBody3D
var camera: Camera3D
var rack: Node3D
var car: StaticBody3D
var held := -1
var target := -1
var points: Array[Vector3] = [
	Vector3(-4.3,1.45,2),Vector3(-4.3,1.45,0),Vector3(-4.3,1.45,-2),
	Vector3(-.5,1.45,1.1),Vector3(.5,1.45,1.1),Vector3(0,1.55,0),Vector3(4.5,1.45,1)]

func _ready() -> void:
	add_child(hud)
	var env := Environment.new()
	art.sky(env)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("bdc2c7")
	env.ambient_light_energy = .67
	var sky := WorldEnvironment.new()
	sky.environment = env
	add_child(sky)
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-39,-58,0)
	sun.shadow_enabled = true
	sun.light_energy = .54
	var loaded := profile.restore()
	garage()
	hud.note("ЗЕНИТ   //   Инженер 07, техника числится за вами.")
	if not loaded:
		hud.note("Ошибка профиля. Запись отключена, исходный файл сохранён.")

func clear_world() -> void:
	rack = null
	if world:
		remove_child(world)
		world.queue_free()
	world = art.group(self)

func garage() -> void:
	hud.tools.hide()
	if hud.bar:
		hud.bar.hide()
		hud.hit.color = Color.TRANSPARENT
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
	camera.fov = 62
	camera.rotation.x = -.113
	held = -1
	target = -1
	refresh()
	resume(Mode.SHOP)

func refresh() -> void:
	if is_instance_valid(rack):
		rack.queue_free()
	rack = art.group(world)
	for i in 3:
		var pos := points[i]
		var available := profile.owned[i] and not profile.slots.has(i) and held != i
		if available:
			art.module(rack,pos-Vector3.UP*.265,i).rotation.y = PI/2
		var title: String = Parts.NAMES[i] if profile.owned[i] else "Щит  /  24 кр."
		art.sign3(rack,pos+Vector3(-.6,.68,0),title,Art.MINT if available else Art.WHITE,.004).rotation.y = PI/2
	for i in 2:
		var part := profile.slots[i]
		if part >= 0 or held >= 0:
			art.module(rack,points[3+i]-Vector3.UP*.064,part if part>=0 else held,part<0)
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
		actor.rotate_y(-event.relative.x*.0025)
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*.0025,-1.4,1.4)
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if mode==Mode.FIGHT and key in [KEY_Q,KEY_F]:
			if run.use_ability(0 if key==KEY_Q else 1,actor.position):
				hud.note("Защита на 3 с" if key==KEY_Q else "Ударная волна   /   Остановка на 2 с")
			return
		if mode==Mode.CARDS and key==KEY_R and run.reroll():
			hud.cards(run,pick)
			unlock_at = Time.get_ticks_msec()+180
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
				hud.menu("ПАУЗА    /    Esc — продолжить")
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
		if i in [3,4] and held<0 and profile.slots[i-3]<0:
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
			msg = "E   /   Вернуть на стенд" if held>=0 else "E   /   "+Parts.NAMES[target]+"    •    "+Parts.EFFECTS[target]
			if held<0 and not profile.owned[target]:
				msg = "Доступно в терминале за 24 кр."
			elif held<0 and profile.slots.has(target):
				msg = "Уже установлено"
		3,4:
			msg = "E   /   Установить" if profile.slots[target-3]<0 else "E   /   Снять на стенд"
		5: msg = "E   /   В кабину    •    Выезд через ворота"
		6: msg = "E   /   Открыть терминал"
	hud.hint.text = msg

func interact(index: int) -> void:
	match index:
		0,1,2:
			if held>=0:
				held = -1
			elif profile.owned[index] and not profile.slots.has(index):
				held = index
		3,4:
			var empty := profile.slots[index-3]<0
			if profile.fit(index-3,held if empty else -1):
				if empty:
					held = -1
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
	refresh()

const Run = preload("res://run.gd")
var run: Run
var speed := 0.0

func board() -> void:
	car.hide()
	car.collision_layer = 0
	rack.hide()
	actor.position = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	camera.fov = 78
	camera.rotation = Vector3.ZERO
	camera.position = Vector3(0,1.65,-.48)
	var hit: CollisionShape3D = actor.get_child(0)
	var shape := CylinderShape3D.new()
	shape.radius = 1.28
	shape.height = 1.6
	hit.shape = shape
	art.cockpit(camera)
	speed = 0
	resume(Mode.DRIVE)
	hud.status.text = "Z  /  07     •     %d м/с     •     корпус %d"%[profile.speed(),profile.hull()]
	hud.hint.text = "W S   ход   •   A D   руль   •   Пробел   тормоз"

func drive(delta: float, throttle: float, turn: float, brake: bool) -> void:
	var limit := float(profile.speed())
	var goal := throttle*limit*(.55 if throttle<0 else 1.0)
	speed = move_toward(speed,0 if brake else goal,delta*(42 if brake else 14))
	actor.rotate_y(turn*delta*2.15)
	camera.rotation.z = lerpf(camera.rotation.z,-turn*speed*.0018,minf(1,delta*6))
	if mode == Mode.DRIVE:
		art.gauges(speed,1,0)
	actor.velocity = -actor.basis.z*speed
	actor.move_and_slide()
	if mode == Mode.DRIVE and actor.position.z < -8.45:
		launch()

func launch() -> void:
	world.remove_child(actor)
	clear_world()
	world.add_child(actor)
	art.arena(world)
	run = Run.new()
	world.add_child(run)
	run.setup(profile)
	run.collected.connect(hud.note)
	actor.position = Vector3(0,0,20)
	actor.rotation = Vector3.ZERO
	speed = 0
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
	hud.battle(run)
	art.gauges(speed,float(run.hp)/run.max_hp,float(run.xp)/run.need)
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
	hud.note("%s    /    +%d кр.    •    ЗЕНИТ благодарит за переработку."%[title,reward])
	if not saved:
		hud.note("%s   /   +%d кр. только в памяти. Ошибка записи."%[title,reward])

var unlock_at := 0

func offer() -> void:
	mode = Mode.CARDS
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	run.roll()
	hud.cards(run,pick)
	unlock_at = Time.get_ticks_msec()+180

func pick(index: int, token: int) -> void:
	if mode!=Mode.CARDS or Time.get_ticks_msec()<unlock_at:
		return
	if run.choose(index,token):
		hud.note("Усиление подключено")
		if run.pending:
			offer()
		else:
			resume(Mode.FIGHT)

func terminal(message := "") -> void:
	previous = Mode.SHOP
	mode = Mode.STORE
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.menu("ТЕРМИНАЛ    /    %d КР.    •    Esc — закрыть"%profile.credits)
	for id in [2,3,4]:
		var status := "Куплено" if profile.owned[id] else "%d кр."%Parts.PRICE[id]
		var btn := hud.option(id-2,"[ %d ]    %s\n\n%s\n\n%s\n%s"%[
			id-1,Parts.NAMES[id],Parts.EFFECTS[id],status,"На стенд" if id==2 else "Постоянно"],
			Art.MINT if id==2 else Art.GOLD,purchase.bind(id))
		btn.disabled = profile.owned[id]
		if id == 4 and not profile.blueprint:
			btn.disabled = true
			btn.text = "СКАНЕР\n\nНайдите чертёж\nна арене"
	var info := hud.label(hud.panel,message,22,Art.MINT)
	info.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	info.position.y -= 86
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func purchase(id: int) -> void:
	if mode!=Mode.STORE or profile.owned[id] or (id==4 and not profile.blueprint):
		return
	if profile.credits<Parts.PRICE[id]:
		terminal("Недостаточно кредитов")
	elif profile.buy(id):
		refresh()
		terminal("Куплено    /    "+Parts.NAMES[id])
	else:
		terminal("Ошибка записи. Оплата отменена.")
