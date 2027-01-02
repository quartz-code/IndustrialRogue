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
enum Mode { SHOP, DRIVE, FIGHT, PAUSE, CARDS, STORE, FLEET, LOBBY, SEATED }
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
var gate_view:={look=Vector2.ZERO,boom=0.}
var view:=preload("res://driving_view.gd").new()
var camera: Camera3D
const Lift = preload("res://models/lift.gd")
var lift:Lift
var mounts_root:Node3D
var rack: Node3D
var car: StaticBody3D
var assembly := preload("res://assembly.gd").new()
var held:int:
	get: return profile.held
	set(value): profile.held=value
var distance:=0.
var last_sale:=-1
var last_frame:=-1
var target := -1
const Livery=preload("res://livery.gd")
const Service=preload("res://models/service.gd")
const OPEN_ANGLE:=1.32
var objects:Dictionary={}
var hood:Node3D
var hood_motion:Tween
var hood_busy:=false
var last_focus:=-2
var page:=0
var driving_stats:Dictionary={}

var session
var cooperative
signal leave_session

func _ready() -> void:
	get_tree().auto_accept_quit = false
	add_child(sound)
	add_child(hud)
	hud.layout=prefs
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
	var loaded := profile.restore() if not session else not profile.blocked
	garage()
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
		# Keep UI resolution, reduce software rasterization stalls between ENet polls.
		if session and (RenderingServer.get_video_adapter_type()==RenderingDevice.DEVICE_TYPE_CPU or "llvmpipe" in RenderingServer.get_video_adapter_name().to_lower()):
			get_viewport().scaling_3d_scale=.6
			get_viewport().msaa_3d=Viewport.MSAA_DISABLED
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
	if session:
		sun.light_color=Color("c0daff")
		sun.light_energy=.61
		cooperative=preload("res://net/workshop.gd").new()
		add_child(cooperative)
		cooperative.setup(self,session)
	else: art.garage(world)
	build_vehicle()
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

func build_vehicle() -> void:
	var model:=profile.chassis
	car=StaticBody3D.new()
	world.add_child(car)
	car.position=model.service
	art.collider(car,model.bounds).position.y=model.bounds.y*.5
	model.generator.setup(art,car)
	lift=Lift.new()
	world.add_child(lift)
	lift.position=model.service
	lift.setup(art,car,profile)
	hood=Service.bay(art,car,model.mounts,model.hinge)
	hood.rotation.x=OPEN_ANGLE if profile.hood_open else 0.
	Service.local_materials(car)
	Livery.markings(art,car,model)
	Livery.apply(car,model,profile.current.style)

func can_switch() -> bool:
	return mode in [Mode.SHOP,Mode.STORE,Mode.FLEET] and not (profile.buying or assembly.busy() or hood_busy or lift.busy())

func return_hand() -> void:
	if is_instance_valid(assembly.carried):
		assembly.carried.hide()
		assembly.carried.queue_free()
		assembly.carried=null
	held=-1

func switch_car(id:int) -> bool:
	if not can_switch() or not profile.select_car(id): return false
	rebuild_vehicle()
	return true

func rebuild_vehicle() -> void:
	return_hand()
	var bounds:Vector3=profile.chassis.bounds
	if absf(actor.position.x)<bounds.x*.5+.35 and absf(actor.position.z)<bounds.z*.5+.35:
		actor.position=Vector3(2.44,0,4.35)
	for old in [car,lift]:
		world.remove_child(old)
		old.queue_free()
	mounts_root=null
	build_vehicle()
	refresh()
	resume(Mode.SHOP)
	hud.transition()
	hud.note("На площадке   /   "+profile.current.title+"   •   "+profile.chassis.title)

func refresh() -> void:
	if is_instance_valid(rack):
		rack.hide()
		rack.queue_free()
	rack=art.group(world)
	objects.clear()
	Service.storage(art,rack,profile,held,objects)
	if is_instance_valid(mounts_root):
		mounts_root.hide()
		mounts_root.queue_free()
	mounts_root=art.group(car)
	Service.service_frame(car,profile.hood_open)
	Service.mounts(art,mounts_root,profile,held,objects)
	if cooperative: cooperative.commit()
	Service.local_materials(mounts_root)
	Livery.apply(mounts_root,profile.chassis,profile.current.style)
	hud.workshop.update_car(profile,held)
	target=-1
	last_focus=-2

func toggle_hood() -> void:
	if hood_busy: return
	hood_busy=true
	sound.at("hinge",hood.global_position)
	hood_motion=hood.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if profile.hood_open:
		hood_motion.tween_property(hood,"rotation:x",.075,.32)
		hood_motion.tween_property(hood,"rotation:x",0.,.09).set_ease(Tween.EASE_IN)
	else:
		hood_motion.tween_property(hood,"rotation:x",.07,.08)
		hood_motion.tween_property(hood,"rotation:x",OPEN_ANGLE+.025,.35)
		hood_motion.tween_property(hood,"rotation:x",OPEN_ANGLE,.1)
	hood_motion.tween_callback(func():
		profile.hood_open=not profile.hood_open
		hood_busy=false
		if not profile.save(): hud.note("Положение капота не сохранено")
		sound.at("latch",hood.global_position)
		refresh())

func resume(next: Mode) -> void:
	if mode==Mode.FLEET:
		hud.menu("")
	if next==Mode.SHOP: hud.workshop.expanded=false
	mode = next
	hud.panel.hide()
	hud.workshop.visible = mode==Mode.SHOP
	hud.status.hide()
	hud.hint.visible = mode==Mode.DRIVE
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event: InputEvent) -> void:
	if mode==Mode.DRIVE or (mode==Mode.FIGHT and run and run.hp>0 and (not session or not session.sortie.drafting)):
		var aim:Variant=gate_view if mode==Mode.DRIVE else run.guns
		if mode==Mode.FIGHT and (not session or session.sortie.phase==session.sortie.Phase.COMBAT) and weapon_press(event): return
		if event is InputEventMouseMotion:
			if mode==Mode.FIGHT and run.guns.mortar and run.guns.mortar.aiming:
				var m:=run.guns.mortar
				m.place(m.cursor+Vector3(event.relative.x,0,event.relative.y)*.055*prefs.values.sensitivity,actor,run.yard)
				return
			var v:Vector2=aim.look-event.relative*.0025*prefs.values.sensitivity
			aim.look=Vector2(wrapf(v.x,-PI,PI),clampf(v.y,-.92,.52))
		if event is InputEventMouseButton and event.pressed and view.outside and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			view.distance=clampf(view.distance+(-.75 if event.button_index==MOUSE_BUTTON_WHEEL_UP else .75),5.,12.)
			view.save()
		if not session and event is InputEventKey and event.pressed and not event.echo:
			var key:int=event.physical_keycode if event.physical_keycode else event.keycode
			if mode==Mode.DRIVE:
				if key==KEY_V: view.toggle(aim)
				if key==KEY_C: view.center(aim)
			elif weapon_key(key): return
	if session and session.sortie.phase!=0:
		if event is InputEventKey and event.pressed and not event.echo:
			session.sortie.key_pressed(event.physical_keycode if event.physical_keycode else event.keycode)
		return
	if event is InputEventMouseMotion and mode == Mode.SHOP:
		assembly.swing += event.relative*.00032
		actor.rotate_y(-event.relative.x*.0025*prefs.values.sensitivity)
		camera.rotation.x = clampf(camera.rotation.x-event.relative.y*.0025*prefs.values.sensitivity,-1.4,1.4)
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if cooperative:
			if key==KEY_TAB and mode in [Mode.SHOP,Mode.SEATED,Mode.LOBBY]:
				cooperative.toggle()
				return
			if mode==Mode.LOBBY:
				if key==KEY_ESCAPE: cooperative.toggle()
				return
			if mode==Mode.SEATED:
				if key in [KEY_ESCAPE,KEY_E]: cooperative.seat()
				return
		if mode==Mode.SHOP and (key==KEY_F or (key==KEY_ESCAPE and hud.workshop.expanded)):
			hud.workshop.toggle_comparison()
			return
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
		if mode==Mode.FLEET: return
		if mode in [Mode.SHOP,Mode.STORE] and key==KEY_G:
			open_fleet()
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
				if mode==Mode.FIGHT: run.guns.cancel_requests()
				mode = Mode.PAUSE
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				sound.cue("menu")
				hud.pause(prefs,change_setting,unpause)
				if previous==Mode.FIGHT: hud.button("Эвакуация",-431,238,238,evacuate)
				if leave_session.has_connections():
					hud.button("Главное меню",193,238,238,leave_session.emit)
		elif mode == Mode.STORE and key in [KEY_1,KEY_2,KEY_3]:
			if key-KEY_1<Parts.SHOP[page].size(): purchase(Parts.SHOP[page][key-KEY_1])
		elif key == KEY_E and mode == Mode.SHOP:
			focus()
			interact(target)

func service_height() -> float:
	return 3.13+car.position.y

func inspection_height() -> float:
	var x := absf(actor.position.x)
	if Input.is_key_pressed(KEY_SHIFT) and x>1.3 and x<2.8 and absf(actor.position.z+.28)<1.55:
		return service_height()
	var z := absf(actor.position.z+2.42)
	return 1.64 + (.38+car.position.y)*(1.-smoothstep(.72,1.56,x))*(1.-smoothstep(.22,1.02,z)) if profile.hood_open else 1.64

func _physics_process(delta: float) -> void:
	if session and session.sortie.phase!=0: return
	if mode == Mode.SHOP:
		var walk := Vector3(axis(KEY_D,KEY_A),0,axis(KEY_S,KEY_W)).normalized()
		actor.velocity = actor.basis*walk*4.8
		actor.move_and_slide()
		if not cooperative: actor.position.z = maxf(actor.position.z,-8.1)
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
	var ui:=hud.workshop
	ui.busy=assembly.busy() or hood_busy or lift.busy()
	if ui.busy:
		if last_focus!=-3:
			if profile.mounts.has(last_focus) and profile.can_fit(last_focus,held):
				objects[last_focus].hide()
			ui.clear_detail()
			if lift.busy():
				ui.prompt("","Подъём машины" if lift.raised else "Опускание машины")
			else:
				ui.prompt("Esc","Отмена")
		last_focus=-3
		target=-1
		return
	target=assembly.aim(self)
	if target==last_focus: return
	for idx:int in profile.mounts:
		if profile.can_fit(idx,held) and objects.has(idx):
			objects[idx].visible=target==idx
	last_focus=target
	ui.clear_detail()
	var key:="E"
	var msg:=""
	if target<0:
		key=""
		if held>=0: msg=ui.placement
		elif not ui.reason.is_empty(): msg=ui.reason
		elif ui.guide and profile.outings==0:
			key="WASD"
			msg="Подойдите к двери сбоку"
	if target==5:
		ui.guide=false
		msg="Сесть за руль" if profile.missing().is_empty() else "Проверить машину"
	elif target==Service.HULL_TERMINAL:
		msg="Корпуса   /   Покупка и установка"
	elif target==6:
		key="E"
		msg="Магазин деталей" if held<0 else "Вернуть деталь и открыть магазин"
	elif target==7:
		key="E"
		msg="Закрыть капот" if profile.hood_open else "Открыть капот"
		if profile.mounts[40].has("service_frame"):
			msg="Вернуть обшивку" if profile.hood_open else "Обслужить двигатель и ходовую"
	elif profile.mounts.has(target):
		var site:Dictionary=profile.mounts[target]
		var old:=profile.at(target)
		if held>=0 and not profile.compatible(target,held):
			ui.accent=ui.CORAL
			key=""
			msg="Миномёт ставится только на крышу" if profile.catalog(held) in Parts.MORTARS else "Не подходит"
		elif held>=0 and old>=0:
			ui.accent=Service.ORANGE
			key=""
			msg="Крепление занято"
		elif held>=0 or old>=0:
			ui.describe(profile,held if held>=0 else old,target,held<0)
			ui.marker=held>=0
			key="E"
			msg=("Снять" if held<0 else "Установить")+"  ·  "+Parts.spec(ui.serial).title
		else:
			key=""
			msg=site.title+"  ·  пусто"
	elif target>=0:
		var id:=Parts.shelf_code(target)
		if held>=0:
			key=""
			msg=ui.placement
		elif not objects.has(target):
			var product:=Parts.shelf_product(id)
			msg="В магазин  ·  "+Parts.NAMES[product]
		else:
			ui.describe(profile,objects[target].get_meta("serial"),-1,false)
			msg="Взять  ·  "+Parts.spec(id).title
	ui.prompt(key,msg)

func put_back() -> void:
	if held>=0 and not assembly.busy() and not hood_busy:
		assembly.begin(self,Parts.storage(profile.catalog(held)),held,false)

func interact(index:int) -> void:
	if mode!=Mode.SHOP or assembly.busy() or hood_busy or index<0: return
	if lift.busy() and index!=5: return
	hud.dismiss_result()
	hud.workshop.guide=false
	if index==7:
		toggle_hood()
	elif index==Service.HULL_TERMINAL:
		open_hulls()
	elif index==6:
		if held>=0:
			return_hand()
			refresh()
		page=0
		terminal()
	elif index==5:
		board()
	elif profile.mounts.has(index):
		if not profile.accessible(index): return
		if held>=0 and profile.can_fit(index,held):
			assembly.begin(self,index,held,false)
		elif held<0 and profile.at(index)>=0:
			assembly.begin(self,index,profile.at(index),true)
	else:
		if held>=0:
			put_back()
		elif objects.has(index):
			var id:int=objects[index].get_meta("serial")
			if profile.owns(id) and profile.owner_of(id)<0: assembly.begin(self,index,id,true)
		else:
			var code:=Parts.shelf_code(index)
			if code<0 or code>=Parts.INSTANCES.size(): return
			var product:=Parts.shelf_product(code)
			page=Parts.shop_page(product)
			terminal(Parts.NAMES[product])

const Run = preload("res://run.gd")
var run: Run
var speed := 0.0

func board() -> void:
	if mode!=Mode.SHOP or assembly.busy() or hood_busy or held>=0: return
	if lift.busy():
		hud.note("Дождитесь остановки подъёмника")
		return
	var missing:=profile.missing()
	if not missing.is_empty():
		hud.note("МАШИНА НЕ ГОТОВА\n"+"\n".join(missing))
		return
	if cooperative:
		cooperative.seat()
		return
	driving_stats=profile.stats(profile.mounted)
	sound.start()
	lift.hide()
	car.hide()
	car.collision_layer = 0
	rack.hide()
	actor.position = Vector3.ZERO
	actor.rotation = Vector3.ZERO
	camera.fov = prefs.values.fov
	camera.rotation = Vector3.ZERO
	handling.eye=profile.chassis.eye
	camera.position = handling.eye
	var hit: CollisionShape3D = actor.get_child(0)
	Profile.Chassis.driving_hitbox(hit,profile.chassis)
	profile.chassis.generator.setup(art,actor,true,profile.resolve(profile.mounted),profile.mounts,profile.chassis.hinge,true)
	for site:Dictionary in profile.mounts.values():
		var code:=profile.catalog(profile.mounted[site.key])
		if site.side in ["back","roof","flank"] and code>=0:
			var part:=Service.component(art,actor.get_node("Suspension"),code)
			part.name=site.key
			part.position=site.pos
			if site.kind=="control":
				var slot:=Parts.CONTROLS.find(site.key)
				part.position=profile.mounts[40+slot].pos+Parts.adapter(profile.catalog(profile.mounted[Parts.GUNS[slot]]))
			part.rotation.y=site.yaw
	Service.local_materials(actor)
	Livery.markings(art,actor.get_node("Suspension"),profile.chassis)
	Livery.apply(actor,profile.chassis,profile.current.style)
	for mesh:GeometryInstance3D in actor.find_children("*","GeometryInstance3D",true,false):
		mesh.layers=2
	camera.set_cull_mask_value(2,false)
	handling.reset(actor)
	hud.transition()
	art.cockpit(camera)
	Livery.apply(camera,profile.chassis,profile.current.style)
	fx = Fx.new()
	world.add_child(fx)
	speed = 0
	resume(Mode.DRIVE)
	view.center(gate_view)
	view.update(0.,actor,camera,gate_view)
	hud.hint.text = "W   Вперёд     ·     A D   Руль     ·     V   Камера"

func drive(delta: float, throttle: float, turn: float, brake: bool) -> void:
	var limit:float=driving_stats.cruise
	var accel:float=driving_stats.base_accel
	var grip:=1.
	if mode==Mode.FIGHT:
		run.systems.control(throttle,brake,speed)
		limit=run.systems.speed_limit()
		accel=run.systems.acceleration()
		grip=driving_stats.grip*.01
	var start:=actor.position
	speed = handling.step(delta,actor,throttle,turn,brake,limit,accel,grip,driving_stats.handling,driving_stats.braking)
	if mode==Mode.FIGHT: distance+=actor.position.distance_to(start)
	sound.drive(delta,speed,brake,handling.bump)
	handling.view(delta,camera,prefs.values.shake)
	view.update(delta,actor,camera,run.guns if mode==Mode.FIGHT else gate_view,prefs.values.shake)
	profile.chassis.generator.animate(actor,delta,speed,handling.steer)
	fx.tick(delta,actor,speed)
	if mode == Mode.DRIVE:
		Vehicle.instruments(camera,delta,speed,1,0)
	if mode == Mode.DRIVE and actor.position.z < -8.45:
		launch()

func create_field() -> Run:
	art.arena(world)
	var field := Run.new()
	field.yard = true
	return field

func launch() -> void:
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 68
	sun.light_color=Color("ffe1c1")
	sun.light_energy=.78
	world.remove_child(actor)
	clear_world()
	world.add_child(actor)
	distance=0.
	run = create_field()
	world.add_child(run)
	run.setup(profile)
	run.guns.shot.connect(fire_visual.bind(run,true))
	run.guns.explosion.connect(detonate)
	driving_stats=run.systems.spec
	run.systems.notice.connect(hud.note)
	fx = Fx.new()
	world.add_child(fx)
	run.destroyed.connect(func(pos: Vector3) -> void: sound.at("burst",pos))
	run.struck.connect(func(_origin: Vector3,pos: Vector3) -> void: sound.at("pulse",pos,-20))
	run.experienced.connect(func() -> void: sound.cue("xp",-22))
	run.warning.connect(enemy_warning)
	watch_boss(run)
	run.spark.connect(weapon_hit)
	run.hurt.connect(enemy_hit)
	run.destroyed.connect(fx.blast)
	run.struck.connect(fx.strike)
	run.collected.connect(hud.note)
	actor.position = Vector3(0,0,20)
	if run.yard: actor.position.y=Run.Yard.height(0.,20.)
	actor.rotation = Vector3.ZERO
	speed = 0
	handling.reset(actor)
	hud.transition()
	resume(Mode.FIGHT)
	hud.hint.text = ""
	view.center(run.guns)
	hud.note("V   Вид камеры    •    C   Вперёд    •    Колесо   Дистанция")

func watch_boss(field:Run) -> void:
	field.boss_arrived.connect(func(rank:int): hud.note("ЧЕРТОПОЛОХ • Ранг %d   /   Уходите с линии огня" % rank))
	field.boss_fired.connect(func(p:Vector3): sound.at(Parts.spec(19).mesh,p,-9.))

func enemy_warning(pos:Vector3,crawler:bool) -> void:
	if actor.position.distance_squared_to(pos)<22.*22.:
		sound.at("ignition" if crawler else "servo",pos,-10.)

func enemy_hit(point:Vector3,own:=true) -> void:
	fx.collision(point)
	sound.at("crash",point-Vector3.UP*.8,-9.)
	if own:
		handling.shock()
		view.impact=.22
		if hud.gauges: hud.gauges.hit(point-actor.position)

func combat(delta: float) -> void:
	if mode != Mode.FIGHT:
		return
	var searching := not run.found
	run.guns.trigger=buttons()
	run.tick(delta,actor)
	run.guns.pose(actor,delta)
	if run.guns.special_roof(): fx.projectiles(run.guns.rockets)
	if run.guns.mortar: mortar_effects(run,actor,true)
	weapon_audio(delta)
	if searching and run.found:
		hud.note("Чертёж получен    /    Сканер доступен после вылазки")
	hud.battle(run,actor)
	Vehicle.instruments(camera,delta,speed,float(run.hp)/run.max_hp,float(run.xp)/run.need,
		run.safe_drive>0,run.reloads[1]>run.durations[1]-.5,run.safe>run.immunity-.24)
	if run.hp<=0:
		finish(false)
	elif run.pending>0:
		offer()

func evacuate() -> void:
	if not session and mode==Mode.PAUSE and previous==Mode.FIGHT and run.hp>0:
		resume(Mode.FIGHT)
		finish(true)

func finish(win: bool) -> void:
	if mode != Mode.FIGHT:
		return
	var reward := run.kills*3
	profile.remember_modes(run.guns)
	profile.record(win,run.kills,reward,run.seconds,distance)
	profile.blueprint = profile.blueprint or run.found
	var saved := profile.save()
	var title := "Эвакуация" if win else "Поражение"
	garage()
	sound.cue("success" if win else "evac",-14,"Music")
	hud.result(win,run.kills,reward,run.level)
	if not saved:
		hud.note("%s   /   +%d кр. только в памяти. Ошибка записи."%[title,reward])

var unlock_at := 0

func offer() -> void:
	run.guns.cancel_requests()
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
	hud.workshop.hide()
	hud.store(message)

func change_page(index:=-1) -> void:
	if mode!=Mode.STORE or index>=Parts.SHOP.size(): return
	page=(page+1)%Parts.SHOP.size() if index<0 else index
	terminal()

func purchase(id: int) -> void:
	if mode!=Mode.STORE or id<2 or id>=Parts.PRICE.size(): return
	if (id in [3,4] and profile.owned[id]) or (id==4 and not profile.blueprint): return
	if last_sale==id and last_frame==Engine.get_process_frames(): return
	last_sale=id
	last_frame=Engine.get_process_frames()
	if profile.buying:
		return
	if profile.credits<Parts.PRICE[id]:
		terminal("Недостаточно кредитов")
	elif profile.buy(id):
		refresh()
		sound.cue("buy")
		var code:int=Parts.PRODUCTS[id]
		var destination:="Весь автопарк"
		if code>=0:
			var station:=Parts.station(code)
			destination="%02d  %s, %s"%[station+1,Parts.STATIONS[station],Parts.LOCATION[station]]
		terminal("Куплено   ·   "+Parts.NAMES[id]+"    →    "+destination)
	else:
		terminal("Ошибка записи. Оплата отменена.")

var closing := false

func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or closing or not is_inside_tree():
		return
	closing = true
	if session: session.close()
	var tree := get_tree()
	tree.paused = true
	# Release looped streams while the mixer is still running.
	sound.queue_free()
	await tree.process_frame
	await tree.create_timer(.2,true,false,true).timeout
	tree.quit()

func open_fleet() -> void:
	if mode not in [Mode.SHOP,Mode.STORE] or not can_switch(): return
	var direct:=mode==Mode.SHOP
	if direct:
		if held>=0:
			hud.note("Сначала верните деталь на стеллаж клавишей Q")
			return
		hud.dismiss_result()
		hud.workshop.hide()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		sound.cue("menu")
	mode=Mode.FLEET
	hud.menu("")
	var view:=preload("res://ui/fleet.gd").new()
	hud.place(view,-640,-360,1280,720)
	view.open(self,direct)

const Mortar=preload("res://mortar.gd")

func mortar_effects(field:Run,body:Node3D,local:bool) -> void:
	var m:=field.guns.mortar
	fx.mortar_markers(body,m,field.yard,local)
	if m.cycle<=0 or m.last_sound>=m.cycle: return
	if (m.heavy and m.phase==Mortar.Phase.RELOAD) or (not m.heavy and m.phase==Mortar.Phase.EJECT):
		m.last_sound=m.cycle
		var cue:="hydraulic" if m.heavy else "cassette"
		if local: sound.cue(cue,-14.,"SFX")
		else: sound.at(cue,body.global_position,-17.)

func weapon_press(event:InputEvent) -> bool:
	if not (event is InputEventKey or event is InputEventMouseButton) or not event.is_pressed() or event.is_echo(): return false
	var guns:=run.guns
	var action:Variant=prefs.bindings.find_key(Preferences.binding_code(event))
	if guns.mortar and action in ["mortar_aim","mortar_cancel","mortar_fire"]:
		var m:=guns.mortar
		var point:=m.cursor
		var cmd:=Mortar.Action.CANCEL
		if action=="mortar_aim" and not m.aiming:
			cmd=Mortar.Action.AIM
			point=actor.global_position-actor.global_basis.z*16.
		elif action=="mortar_fire":
			if not m.aiming: return true
			cmd=Mortar.Action.FIRE
		var ok:bool=session.sortie.mortar_command(cmd,point) if session else m.command(cmd,point,run,actor)
		if not ok:
			hud.note("Точка недоступна" if not m.valid else ("Дождитесь готовности" if m.phase!=Mortar.Phase.READY else "Проверьте питание и нагрев"))
		elif cmd!=Mortar.Action.FIRE: sound.cue("selector")
		return true
	if action=="primary": guns.taps|=1
	elif action=="secondary": guns.taps|=2
	elif not guns.special_roof(): return false
	elif action=="flanks": guns.taps|=4
	elif action=="auto": toggle_control()
	elif guns.has_module() and action in ["atgm","cancel_atgm"]:
		# Never poll this key. One press starts a search, a separate one launches.
		if session: session.sortie.atgm_command(action=="cancel_atgm")
		else: guns.atgm_command(action=="cancel_atgm")
	else: return false
	return true

func buttons() -> int:
	var taps:=run.guns.taps
	run.guns.taps=0
	return taps | prefs.held_weapons(run.guns.special_roof())

const Targeting=preload("res://targeting.gd")
const Turret=preload("res://models/turret.gd")

func weapon_audio(dt:float) -> void:
	var guns:=run.guns
	if guns.has_module():
		var state:int=guns.stations[0].lock_state
		if state!=guns.last_lock_sound:
			match state:
				Targeting.State.SEARCH: sound.cue("seek")
				Targeting.State.TRACK:
					if guns.last_lock_sound!=Targeting.State.READY: sound.cue("tracking")
				Targeting.State.READY: sound.cue("locked")
				Targeting.State.LOST: sound.cue("lost")
				Targeting.State.IDLE:
					if guns.last_lock_sound in [Targeting.State.TRACK,Targeting.State.READY,Targeting.State.SEARCH]: sound.cue("selector")
			guns.last_lock_sound=state
	guns.servo_delay-=dt
	var powered:=true
	for g in guns.stations:
		if g.status==3: powered=false
		if g.status==2 and guns.servo_delay<=0:
			sound.at("servo",actor.position,-29)
			guns.servo_delay=.42
	if not powered and guns.prior_power: sound.cue("cutoff",-19)
	guns.prior_power=powered

func weapon_key(key:int) -> bool:
	var a:=run.guns
	if key>=KEY_1 and key<=KEY_3: a.selected=key-KEY_1
	elif key==KEY_C: view.center(a)
	elif key==KEY_V: view.toggle(a)
	elif key==KEY_R and not a.special_roof(): toggle_control()
	else: return false
	return true

func toggle_control() -> void:
	var a:=run.guns
	if a.mortar and a.selected==0:
		hud.note("Миномёт работает по выбранной точке без СУО")
		return
	if not a.stations[a.selected].chip:
		hud.note("Требуется СУО МК-I")
		return
	if session and not session.sortie.host: session.sortie.switch_mode.rpc_id(1,session.sortie.uid,a.selected)
	else: a.toggle(a.selected)
	sound.cue("selector")

func fire_visual(i:int,a:Vector3,b:Vector3,r:Run,local:bool) -> void:
	if i==0 and r.guns.mortar:
		var heavy:=r.guns.mortar.heavy
		var cue:="dragonfire" if heavy else "vasilek"
		if local:
			sound.cue(cue,-7. if heavy else -10.,"SFX")
			view.recoil=.27 if heavy else .15
		else: sound.at(cue,a-Vector3.UP*.8,-11.)
		fx.module_launch(a,b,"shell100" if heavy else "ags")
		return
	if i in [0,3,4] and r.guns.has_module():
		var roof:=r.guns.stations[0]
		var clip:="auto30"
		var kick:=.08
		var volume:=-12.
		if i==4:
			clip="atgm"
			if roof.code==23: roof.secondary_flash=Turret.SECONDARY_FLASH*.6
			kick=.12
			volume=-8.
		elif i==3:
			roof.secondary_flash=Turret.SECONDARY_FLASH
			clip="shell100" if roof.code==23 else "ags"
			kick=.23 if roof.code==23 else .10
			volume=-7. if roof.code==23 else -11.
		else:
			roof.flash=Turret.PRIMARY_FLASH
		if local:
			sound.cue(clip,volume,"SFX")
			view.recoil=maxf(view.recoil,kick)
		else: sound.at(clip,a-Vector3.UP*.8,volume-3.)
		if i==0: fx.gunfire(a,b,1)
		else: fx.module_launch(a,b,clip)
		return
	var g:=r.guns.stations[i]
	if g.code<0: return
	var kind:int=g.code-18
	g.flash=r.guns.RECOVERY[kind]
	var clip:String=Parts.spec(g.code).mesh
	if local:
		sound.cue(clip,[-13.,-8.,-11.,-10.][kind],"SFX")
		view.recoil=maxf(view.recoil,r.guns.STROKE[kind])
	else:
		sound.at(clip,a-Vector3.UP*.8,-14.)
	fx.gunfire(a,b,kind)

func detonate(p:Vector3) -> void:
	for m in fx.flames.duplicate():
		if m.pos.distance_to(p)<5.: fx.flames.erase(m)
	fx.blast(p-Vector3.UP)
	fx._burst(p,18,8.)
	sound.at("detonate",p)

func weapon_hit(pos:Vector3) -> void:
	fx._burst(pos+Vector3.UP*.95,8,7.)
	sound.at("latch",pos,-20)

func open_hulls() -> void:
	if mode!=Mode.SHOP or not can_switch(): return
	if held>=0 or profile.hood_open:
		hud.note("Закройте капот или верните обшивку и освободите руки")
		return
	if session:
		if session.stopping or session.sortie.phase!=session.sortie.Phase.WORKSHOP: return
		session.submit(session.Spec.snapshot(profile),false)
	mode=Mode.FLEET
	hud.workshop.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	sound.cue("menu")
	hud.menu("")
	var terminal_view:=preload("res://ui/hulls.gd").new()
	hud.place(terminal_view,-640,-360,1280,720)
	terminal_view.open(self)
