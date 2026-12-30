extends "res://director/pattern.gd"
## Ground locks stay put even as the airframe moves. All durations use the
## simulation clock. Only the tether can remain attached to a moving driver.
const Rig = preload("res://models/kuzina_rig.gd")
enum Move { NONE, WIND, CUT, VACUUM, RAM, BURST, ORBIT, HOOK, MAIL, DOWN, BOMBS, LAND }
const NAMES := ["","Снос","Мясорубка","Вакуум","Встречная полоса","Отсечка",
	"Воздушная карусель","На крючке","Авиапочта","Нисходящий поток","Бомбардировка","Касание"]
const DODGE := ["","Уходите поперёк очереди","Держитесь дальше от винта","Дайте газ от КВ-02",
	"Сойдите с полосы тарана","Меняйте курс","Уходите из-под очереди",
	"Уезжайте из круга","Оставьте место для груза","Выезжайте из потока","Уходите поперёк полосы","Покиньте зону посадки"]
const RADII := [0.,7.,6.,8.,6.,5.,6.,6.,7.,9.,5.,9.]
const WARNING := [0.,1.45,1.56,1.45,1.58,1.22,1.42,1.7,2.1,1.72,1.55,1.95]
const DURATION := [0.,1.28,1.24,1.2,1.46,1.12,1.82,1.84,.32,1.46,1.7,1.4]
var move := Move.NONE
var origin := Vector3.ZERO
var aim := Vector3.ZERO
var axis := Vector3.BACK
var lateral := Vector3.RIGHT
var elapsed := 0.
var delay := 0.
var hint := ""
var marks: Array[MeshInstance3D] = []
var tracers: Array[MeshInstance3D] = []
var missiles: Array[MeshInstance3D] = []
var targets: Array[Vector3] = []
var muzzle_time := 0.
var grounded_boxes: Array[AABB] = []
var struck := false
var latched := false
var magnet: Node3D
var cable: MeshInstance3D
var cargo: StaticBody3D
var depot: Array[StaticBody3D] = []
var obstacles: Array[StaticBody3D] = []
var pickup := Vector3.ZERO
var last_shot := -1
var next_bomb := 0
signal gunshot(index: int, point: Vector3)

func build(source: Art) -> void:
	super.build(source)
	for i in 4:
		var p := Vector3(44. if i%2 else -44.,1.65,38. if i<2 else -38.)
		var box := art.solid(get_parent(),p,Vector3(6.,3.3,3.),Color("bc4e23"))
		box.top_level = true
		box.global_position = p
		for j in 10:
			art.box(box,Vector3(-2.7+j*.6,0,0),Vector3(.17,3.35,3.14),Color("8e422a"))
		for s: float in [-1.,1.]:
			art.box(box,Vector3.UP*1.52*s,Vector3(6.14,.28,3.23),Art.INK)
		depot.append(box)
		obstacles.append(box)

func obstacle_boxes() -> Array[AABB]:
	grounded_boxes.clear()
	for box in obstacles:
		if box.collision_layer!=0:
			grounded_boxes.append(AABB(box.position-Vector3(3.,1.7,1.5),Vector3(6.,3.4,3.)))
	return grounded_boxes

func clip_shot(a: Vector3, b: Vector3) -> Vector3:
	var end := clip(a,b)
	for shape in obstacle_boxes():
		var hit: Variant = shape.intersects_segment(flat(a),end)
		if hit!=null: end = hit
	return end

func clear_shot(a: Vector3, b: Vector3) -> bool:
	return clip_shot(a,b).is_equal_approx(flat(b))

func cancel() -> void:
	if cargo:
		cargo.position = pickup
		cargo.collision_layer = 1
		depot.append(cargo)
		cargo = null
	clear_parts()
	magnet = null
	cable = null
	marks.clear()
	targets.clear()
	tracers.clear()
	missiles.clear()
	move = Move.NONE
	latched = false
	hint = ""

func _zone(point: Vector3) -> void:
	targets.append(point)
	marks.append(disc(point,RADII[move],move in [Move.HOOK,Move.LAND,Move.RAM]))

func begin(kind: Move, source: Vector3, target: Vector3, rig: Rig) -> void:
	cancel()
	move = kind
	origin = flat(source)
	aim = flat(target)
	axis = origin.direction_to(aim)
	if axis.is_zero_approx(): axis = Vector3.BACK
	lateral = axis.cross(Vector3.UP)
	elapsed = 0.
	delay = WARNING[move]
	hint = NAMES[move]+"   /   "+DODGE[move]
	last_shot = -1
	next_bomb = 0
	struck = false
	for i in 2: tracers.append(line(HOT))
	match move:
		Move.BOMBS:
			for i in 5:
				_zone(aim+axis*(i-2)*7.)
				missiles.append(projectile(false))
				missiles.back().hide()
		Move.RAM:
			for i in 2:
				if not rig.alive(Rig.Part.ROCKET_L+i): continue
				_zone(aim+lateral*(10. if i else -10.))
				var rocket := projectile(true)
				rocket.hide()
				rocket.set_meta("pod",Rig.Part.ROCKET_L+i)
				missiles.append(rocket)
			var lane := line(Color("ff592e70"))
			span(lane,origin+Vector3.UP*.15,clip_shot(origin,aim+axis*16.)+Vector3.UP*.15,10.,.04)
		Move.HOOK, Move.MAIL:
			_zone(aim)
			cable = line(Color("ffd377"))
			magnet = art.group(self)
			art.drum(magnet,Vector3.ZERO,1.37,.64,Art.INK)
			art.drum(magnet,Vector3.UP*.04,1.42,.34,Art.GOLD)
			if move==Move.MAIL:
				depot.sort_custom(func(a: StaticBody3D,b: StaticBody3D) -> bool:
					return a.position.distance_squared_to(origin)<b.position.distance_squared_to(origin))
				cargo = depot.pop_front()
				pickup = cargo.position
				cargo.collision_layer = 0
		_:
			_zone(aim)

func _force(car: Node3D, delta: Vector3) -> void:
	if car is CharacterBody3D: car.move_and_collide(delta)

func _shoot(rig: Rig, driver: Vector3, point: Vector3, t: float, main: bool) -> void:
	var shot := int(t/.148)
	if last_shot==shot: return
	last_shot = shot
	var gun := 0 if main else 1+shot%2
	if not rig.alive(gun): return
	var target := clip_shot(rig.global_position,point)
	var end := target+Vector3.UP*.73
	for i in (2 if main else 1):
		span(tracers[i],rig.muzzle(gun,1. if i else -1.),end+lateral*(i-.5)*.51,.091,.091)
	rig.strokes[gun] = .13
	muzzle_time = .067
	gunshot.emit(gun,end)
	if driver.distance_to(target)<RADII[move] and clear_shot(rig.global_position,driver):
		harm.emit(23 if main else 16,rig.global_position)

func _hook(rig: Rig, driver: Vector3, t: float) -> void:
	var mount := rig.winch.global_position
	if t>=0. and not struck:
		struck = true
		latched = driver.distance_to(aim)<RADII[move]
		if latched:
			hint = "На крючке   /   F — сбросить трос"
	if latched:
		magnet.position = driver+Vector3.UP*(2.62+lift())
	else:
		magnet.position = mount.lerp(aim+Vector3.UP*2.6,smoothstep(0.,delay,elapsed)-smoothstep(0.,.56,t))
	span(cable,mount,magnet.position,.16,.16)
	if latched and t>=1.64:
		harm.emit(49,driver)
		impact.emit(driver,4.)
		latched = false

func lift() -> float:
	var t := elapsed-delay
	return 3.25*(smoothstep(0.,.65,t)-smoothstep(1.34,1.64,t)) if latched else 0.

func _mail(rig: Rig, driver: Vector3, t: float) -> void:
	if not cargo or struck: return
	var mount := rig.winch.global_position
	var load_point := mount-Vector3.UP*3.
	var start := pickup.lerp(load_point,smoothstep(.43,1.16,elapsed))
	cargo.position = start.lerp(aim+Vector3.UP*1.65,smoothstep(1.16,delay,elapsed))
	magnet.position = mount.lerp(start+Vector3.UP*1.91,smoothstep(0.,.43,elapsed)-smoothstep(1.16,1.58,elapsed))
	span(cable,mount,magnet.position,.16,.16)
	if t>=0.:
		struck = true
		impact.emit(aim,7.)
		if driver.distance_to(aim)<7.: harm.emit(46,aim)
		# Never materialise a static collider around the car.
		var clear := true
		for box in obstacles:
			if box!=cargo and flat(box.position).distance_to(aim)<7.: clear = false
		if clear and driver.distance_to(aim)>6. and Ground.clear_path(aim-Vector3(3,0,1.5),aim+Vector3(3,0,1.5)) and maxf(absf(aim.x),absf(aim.z))<55.:
			cargo.collision_layer = 1
			cargo = null

func _salvo(rig: Rig, driver: Vector3, t: float) -> void:
	for i in range(next_bomb,missiles.size()):
		var projectile_node := missiles[i]
		var due := t-(i*.32 if move==Move.BOMBS else 0.)
		var flight := .71 if move==Move.BOMBS else 1.24
		charge(marks[i],1.+due/delay)
		if due < -flight: continue
		var rack: int = projectile_node.get_meta("pod",Rig.Part.WINCH)
		if move==Move.RAM and not rig.alive(rack):
			projectile_node.hide()
			marks[i].hide()
			continue
		var src := rig.hardpoints[rack].global_position
		var goal := targets[i]
		var weight := clampf(1.+due/flight,0.,1.)
		projectile_node.visible = true
		projectile_node.position = src.lerp(goal,weight)
		projectile_node.position.y += sin(PI*weight)*2.
		projectile_node.quaternion = Quaternion(Vector3.UP,src.direction_to(goal))
		if due>=0.:
			next_bomb += 1
			marks[i].hide()
			projectile_node.hide()
			impact.emit(goal,RADII[move])
			if driver.distance_to(goal)<RADII[move]: harm.emit(38,goal)

func advance(dt: float, driver_pos: Vector3, car: Node3D, rig: Rig) -> void:
	elapsed += dt
	var driver := flat(driver_pos)
	var t := elapsed-delay
	var u := clampf(t/DURATION[move],0.,1.)
	var source := flat(rig.global_position)
	var gap := source.distance_to(driver)
	var direct := clear_shot(source,driver)
	muzzle_time -= dt
	if muzzle_time<=0.:
		for tracer in tracers: tracer.hide()
	for mark in marks: charge(mark,elapsed/delay)
	match move:
		Move.HOOK: _hook(rig,driver,t)
		Move.MAIL: _mail(rig,driver,t)
		Move.BOMBS,Move.RAM:
			_salvo(rig,driver,t)
			if move==Move.RAM and t>0. and gap<8. and direct and not struck:
				harm.emit(42,source)
				struck = true
		Move.LAND:
			if t>=0. and rig.position.y<1. and not struck:
				struck = true
				impact.emit(source,9.)
				if gap<9. and direct: harm.emit(48,source)
			if t>.2: _shoot(rig,driver,aim,t,false)
		Move.DOWN:
			if t>=0. and gap<9.:
				_force(car,(aim-driver).limit_length(5.)*dt)
				harm.emit(22,source)
		Move.CUT:
			if t>=0. and direct and not struck:
				for i in 2:
					if rig.alive(Rig.Part.PORT+i) and flat(rig.rotors[i].global_position).distance_to(driver)<6.:
						struck = true
						harm.emit(45,source)
						impact.emit(driver,3.)
						break
		Move.WIND,Move.VACUUM:
			if t>=0. and direct and driver.distance_to(aim)<13.:
				var wind := lateral*9. if move==Move.WIND else driver.direction_to(source)*15.
				_force(car,wind*dt)
				if move==Move.VACUUM and gap<11.: harm.emit(39,source)
			if t>=.46 and rig.alive(Rig.Part.TWIN):
				var offset := lateral*6. if move==Move.WIND else -axis*9.
				_shoot(rig,driver,aim+offset,t-.46,true)
		Move.ORBIT,Move.BURST:
			if t>=0.:
				_shoot(rig,driver,aim+lateral*(u-.5)*6.,t,move==Move.ORBIT)
	if u>=1.: cancel()
