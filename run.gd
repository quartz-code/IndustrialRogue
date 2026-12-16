extends Node3D

const Art = preload("res://art.gd")
const Profile = preload("res://profile.gd")
const LIMIT := 40
const LENGTH := 180.0
class Bot extends Node3D:
	var hp := 20
	var heavy := false
	var stun := 0.0
	var flash := 0.0

var art := Art.new()
var bots: Array[Bot] = []
var drops: Array[Node3D] = []
var seconds := LENGTH
var hp: int
var max_hp: int
var radius: float
var power := 10
var cooldown := .64
var reach := 19.0
var immunity := .95
var safe := 0.0
var kills := 0
var level := 1
var xp := 0
var need := 9
var pending := 0
var spawn_delay := 0.0
var attack_delay := 0.0
var spawned := 0
var beam: MeshInstance3D
var plan: Node3D
var found := false
var pulse := 0.0
var sparks: Array[MeshInstance3D] = []

signal collected(message: String)
const SUPPLIES := ["Ремкомплект","Маховик","Сборщик"]
var cases: Array[Node3D] = []
var surge := 0.0
var suction := 0.0
var safe_drive := 0.0
var reloads: Array[float] = [0.0,0.0]
var salvage := 0
var recovery := 0.0
var bonus_xp := 0.0
var extra := 0.0
var rerolls := 1
var wave: MeshInstance3D
var wave_time := 0.0

func cache_at(id: int, pos: Vector3) -> Node3D:
	var crate := art.model(self,"kit"+str(id),pos)
	var title := art.sign3(crate,Vector3(0,3.04,0),"ЧЕРТЁЖ" if id==3 else SUPPLIES[id],Art.WHITE,.007)
	title.outline_size = 16
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.visibility_range_end = 36
	return crate

func use_ability(id: int, origin: Vector3) -> bool:
	if id not in [0,1] or reloads[id]>0:
		return false
	if id==0:
		safe_drive = 3.0
		reloads[0] = 17
	else:
		reloads[1] = 12
		wave.position = origin+Vector3.UP*.15
		wave_time = .42
		for bot in bots:
			if origin.distance_to(bot.position)<13:
				var away := origin.direction_to(bot.position)
				bot.position = (bot.position+away*8).clampf(-43,43)
				bot.position.y = 0
				bot.stun = 2.0
	return true

func field_tick(delta: float, player: Node3D) -> void:
	for i in 2:
		reloads[i] = maxf(0,reloads[i]-delta)
	safe_drive = maxf(0,safe_drive-delta)
	surge = maxf(0,surge-delta)
	suction = maxf(0,suction-delta)
	wave_time = maxf(0,wave_time-delta)
	wave.visible = wave_time>0
	if wave.visible:
		var size := 1.0-wave_time/.42
		wave.scale = Vector3(size,1,size)
	for i in cases.size():
		var crate := cases[i]
		if not crate or player.position.distance_to(crate.position)>2.35:
			continue
		match i:
			0:
				if hp>=max_hp:
					continue
				hp = mini(max_hp,hp+35)
			1: surge = 10
			2: suction = 8
		collected.emit(["Ремкомплект   /   до +35 корпуса","Маховик   /   двойной темп на 10 с","Сборщик   /   весь опыт на 8 с"][i])
		crate.queue_free()
		cases[i] = null

func setup(profile: Profile) -> void:
	max_hp = profile.hull()
	hp = max_hp
	radius = profile.radius()
	if profile.owned[4]:
		reach += 4
	if not profile.blueprint:
		plan = cache_at(3,Vector3(10,0,1))
	var locations: Array[Vector3] = [Vector3(-16,0,5),Vector3(23,0,-22),Vector3(-22,0,-25)]
	var start := profile.outings%3
	for i in 3:
		cases.append(cache_at(i,locations[(start+i)%3]))
	wave = MeshInstance3D.new()
	var rim := TorusMesh.new()
	rim.outer_radius = 13
	rim.inner_radius = 12.79
	rim.material = StandardMaterial3D.new()
	rim.material.albedo_color = Art.WHITE
	wave.mesh = rim
	wave.hide()
	add_child(wave)
	beam = art.box(self,Vector3.ZERO,Vector3(.05,.05,1),Art.MINT)
	beam.hide()

func spawn(player: Node3D) -> void:
	if bots.size() >= LIMIT:
		return
	var bot := Bot.new()
	bot.heavy = spawned%4 == 3
	bot.hp = 30 if bot.heavy else 20
	add_child(bot)
	art.robot(bot,bot.heavy)
	var angle := spawned*2.4 if spawned>=10 else sin(spawned*5.0)*.71
	var offset := Vector3(sin(angle),0,-cos(angle))*(randf_range(10,12) if spawned<10 else randf_range(14,22))
	bot.position = player.position+offset
	if maxf(absf(bot.position.x),absf(bot.position.z))>43:
		bot.position = player.position+player.position.direction_to(Vector3.ZERO)*18
	bots.append(bot)
	spawned += 1

func damage(amount: int) -> void:
	if safe <= 0 and safe_drive<=0:
		hp = maxi(0,hp-amount)
		safe = immunity

func gain(amount: int) -> void:
	xp += amount
	while xp>=need:
		xp -= need
		level += 1
		pending += 1
		need += 2

func strike(bot: Bot, origin: Vector3) -> void:
	attack_delay = cooldown*(.5 if surge>0 else 1.0)
	bot.hp -= power
	bot.flash = .12
	beam.position = (origin+bot.position)*.5+Vector3.UP
	beam.look_at(bot.position+Vector3.UP)
	beam.scale.z = origin.distance_to(bot.position)
	beam.show()
	pulse = .1
	if bot.hp<=0:
		kills += 1
		if hp>0 and kills%5==0:
			hp = mini(max_hp,hp+salvage)
		for j in 2:
			reloads[j] = maxf(0,reloads[j]-recovery)
		for i in 6:
			var piece := art.box(self,bot.position+Vector3.UP,Vector3(.13,.13,.38),Art.GOLD if i%2 else Art.RED)
			piece.rotation = Vector3(randf_range(-1,1),i*1.04,0)
			sparks.append(piece)
		var drop := art.model(self,"cog",bot.position+Vector3.UP*.58)
		drop.rotation.z = PI/4
		drops.append(drop)
		bots.erase(bot)
		bot.queue_free()

func tick(delta: float, player: Node3D) -> void:
	for i in range(sparks.size()-1,-1,-1):
		var piece := sparks[i]
		piece.position += piece.basis.z*delta*5
		piece.scale -= Vector3.ONE*delta*3.4
		if piece.scale.x<=.06:
			sparks.remove_at(i)
			piece.queue_free()
	field_tick(delta,player)
	if plan:
		if plan.position.distance_to(player.position)<2.6:
			found = true
			plan.queue_free()
			plan = null
	seconds = maxf(0,seconds-delta)
	safe = maxf(0,safe-delta)
	pulse -= delta
	beam.visible = pulse>0
	spawn_delay -= delta
	attack_delay -= delta
	if spawn_delay<=0:
		var count := 1 if seconds>154 else (3 if seconds>65 else 5)
		for i in count:
			spawn(player)
		spawn_delay = 2.55 if count==1 else 4.5-(1-seconds/LENGTH)*1.5
	var nearest: Bot
	var distance := reach
	for bot in bots:
		var offset := player.position-bot.position
		var d := offset.length()
		bot.flash = maxf(0,bot.flash-delta)
		bot.scale = Vector3.ONE*(1+bot.flash*1.6)
		bot.stun = maxf(0,bot.stun-delta)
		if not bot.heavy:
			bot.get_child(0).position.y = .123*sin(seconds*5+bot.get_index())
		bot.rotation.z = .23 if bot.stun>0 else 0.0
		if bot.stun>0:
			pass
		elif d>1.75:
			bot.rotation.y = atan2(offset.x,offset.z)
			var direction := offset.normalized()
			if not bot.heavy:
				direction = direction.rotated(Vector3.UP,.48*sin(seconds*3+bot.get_index()))
			bot.position += direction*delta*(2.85 if bot.heavy else 4.7)
		else:
			damage(18 if bot.heavy else 10)
		if d<distance:
			distance = d
			nearest = bot
	if nearest and attack_delay<=0 and distance>.01:
		strike(nearest,player.position)
	for i in range(drops.size()-1,-1,-1):
		var drop := drops[i]
		drop.rotate_y(delta*3)
		var dest := player.position+Vector3.UP*.58
		if suction>0 or drop.position.distance_to(dest)<=radius:
			drop.position = drop.position.move_toward(dest,delta*34)
			if drop.position.is_equal_approx(dest):
				drop.queue_free()
				drops.remove_at(i)
				extra += bonus_xp
				gain(1+floori(extra))
				extra -= floorf(extra)

const NAMES := ["Разряд","Ритм","Притяжение","Обшивка","Дальний поиск","Барьер","Утилизация","Привод","Находчивость"]
const UNITS := ["урон","атак/с","м сбора","прочность","м поиска","с защиты","ОЗ за 5 роботов","с отката за робота","доп. опыта за сбор"]
const RARITY := ["Обычная","Необычная","Редкая","Эпическая","Легендарная"]
const DESCRIPTION := [
	"Мощность одного импульса","Число атак в секунду","Радиус сбора шестерёнок",
	"Увеличивает текущий и максимальный запас корпуса","Дальность автоматического поиска",
	"Защита после попадания","Ремонт каждые пять уничтоженных роботов",
	"Каждая победа над роботом ускоряет возврат обеих способностей",
	"Дробные очки опыта суммируются до целого"]
const COLORS := [Color("e4dfcb"),Color("a9ca8a"),Color("9cc7d8"),Color("e7a49a"),Color("ffbb43")]
const INCREMENT := [2.0,.3,2.0,12.0,3.0,.15,2.0,.15,.2]
var ranks: Array[int] = [0,0,0,0,0,0,0,0,0]
var offers: Array[int] = []
var rarities: Array[int] = []
var generation := 0

func roll() -> void:
	generation += 1
	offers.assign(range(NAMES.size()))
	offers.shuffle()
	offers.resize(3)
	rarities.clear()
	for i in 3:
		var r := randf()
		rarities.append(int(r>.42)+int(r>.7)+int(r>.87)+int(r>.97))

func value(id: int) -> float:
	match id:
		0: return power
		1: return 1.0/cooldown
		2: return radius
		3: return max_hp
		4: return reach
		5: return immunity
		6: return salvage
		7: return recovery
		_: return bonus_xp

func after(index: int) -> float:
	var id := offers[index]
	var number: float = value(id)+INCREMENT[id]*(1+.5*rarities[index])
	return roundf(number) if id in [0,3,6] else number

func choose(index: int, token: int) -> bool:
	if pending<=0 or token!=generation or index<0 or index>=offers.size():
		return false
	var id := offers[index]
	var next := after(index)
	match id:
		0: power = int(next)
		1: cooldown = 1.0/next
		2: radius = next
		3:
			hp += int(next)-max_hp
			max_hp = int(next)
		4: reach = next
		5: immunity = next
		6: salvage = int(next)
		7: recovery = next
		8: bonus_xp = next
	ranks[id] += 1
	pending -= 1
	offers.clear()
	return true

func reroll() -> bool:
	if rerolls==0 or pending==0 or offers.size()!=3:
		return false
	rerolls -= 1
	var old := offers.duplicate()
	roll()
	var pool := range(NAMES.size()).filter(func(id: int) -> bool: return id not in old)
	pool.shuffle()
	offers.assign(pool.slice(0,3))
	return true
