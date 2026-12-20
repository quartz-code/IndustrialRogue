extends Node3D

const Yard=preload("res://models/scrapyard.gd")
const Art = preload("res://art.gd")
const Profile = preload("res://profile.gd")
const Engineering = preload("res://engineering.gd")
var systems:Engineering
const LIMIT := 40
const WAVE_TIME := 30.0
const REST := 4.0
const Thistle=preload("res://models/thistle.gd")
var boss_wave:=0
var boss_arrivals:=0
signal boss_arrived(rank:int)
signal boss_fired(pos:Vector3)
const Bot = preload("res://models/bots.gd")
const Upgrades = preload("res://upgrades.gd")
const MAX_DROPS := 64

signal spark(pos:Vector3)
signal struck(origin: Vector3, target: Vector3)
signal destroyed(pos: Vector3)
signal warning(pos:Vector3,crawler:bool)
signal hurt(from_pos: Vector3)
signal experienced()

var threat := Vector3.ZERO
var threat_range := INF
var _spread_delay := 0.0
var _slots: Array[int] = []
var art := Art.new()
var bots: Array[Bot] = []
var drops: Array[Node3D] = []
var seconds := 0.
var hp: int
var max_hp: int
var radius: float
var power := 10
var cooldown := .64
var reach := 19.0
var immunity := .95
var safe := 0.0
var kills := 0
var team_credits := -1
var level := 1
var xp := 0
var need := 9
var pending := 0
var spawn_delay := 0.0
var guns:=preload("res://arsenal.gd").new()
var attack_delay := 0.0
var spawned := 0
var yard:=false
var plan: Node3D
var found := false

signal collected(message: String)
const SUPPLIES := ["Ремкомплект","Маховик","Сборщик"]
var cases: Array[Node3D] = []
var surge := 0.0
var suction := 0.0
var safe_drive := 0.0
var durations:Array[float]=[17.,12.]
var reloads: Array[float] = [0.0,0.0]
var salvage := 0
var recovery := 0.0
var bonus_xp := 0.0
var extra := 0.0
var rerolls := 1

func cache_at(id: int, pos: Vector3) -> Node3D:
	var crate := art.model(self,"kit"+str(id),Yard.on_ground(pos) if yard else pos)
	var title := art.sign3(crate,Vector3(0,3.04,0),"ЧЕРТЁЖ" if id==3 else SUPPLIES[id],Art.WHITE,.007)
	title.outline_size = 16
	title.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	title.visibility_range_end = 36
	return crate

func use_ability(id: int, origin: Vector3) -> bool:
	if id not in [0,1] or reloads[id]>0:
		return false
	if not systems.spend(id): return false
	if id==0:
		safe_drive = 3.0
		reloads[0] = durations[0]
	else:
		reloads[1] = durations[1]
		for bot in bots:
			if origin.distance_to(bot.position)<13:
				bot.push_away(origin)
	return true

func field_tick(delta: float, player: Node3D) -> void:
	var near_bot:=threat_range<=Engineering.FIELD_RANGE
	var protected_time:=minf(safe_drive,delta)
	if protected_time>0: systems.advance(protected_time,near_bot,true)
	if delta>protected_time: systems.advance(delta-protected_time,near_bot,false)
	for i in 2:
		reloads[i] = maxf(0,reloads[i]-delta)
	safe_drive = maxf(0,safe_drive-delta)
	surge = maxf(0,surge-delta)
	suction = maxf(0,suction-delta)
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

func configure(stats:Dictionary, slots:Array) -> void:
	_slots.assign(slots)
	systems=Engineering.new(stats)
	durations=[stats.shield,stats.wave]
	cooldown=stats.interval
	max_hp = stats.hull
	hp = max_hp
	radius = stats.radius
	reach = stats.reach

func setup(profile: Profile) -> void:
	guns.configure(profile.resolve(profile.mounted),profile.fire_modes())
	configure(profile.stats(profile.mounted),profile.slots)
	supplies(profile.blueprint,profile.outings)

func supplies(has_plan:bool, outings:int) -> void:
	if not has_plan:
		plan = cache_at(3,Vector3(10,0,1))
	var locations: Array[Vector3] = [Vector3(-16,0,5),Vector3(23,0,-22),Vector3(-22,0,-25)]
	var start := outings%3
	for i in 3:
		cases.append(cache_at(i,locations[(start+i)%3]))

func _spawn_point(player: Node3D,padding:=.92) -> Vector3:
	if yard:
		var first:=Yard.portal_for(player.position,spawned)
		for j in 6:
			var p:=Yard.portal_for(player.position,spawned+j)
			if not Yard.clear(Vector2(p.x,p.z),padding): continue
			first=p
			if not bots.any(func(other:Bot) -> bool: return p.distance_squared_to(other.position)<(padding+other.footprint+.26)**2): return p
		return first
	var early := spawned < 10
	var angle := player.rotation.y + (sin(spawned*5.0)*.71 if early else spawned*2.4)
	var distance := randf_range(10,12) if early else randf_range(14,22)
	var best := Vector3.ZERO
	var clearance := -1.0
	# Rotate invalid points inward instead of stacking units in the same corner.
	for attempt in 18:
		var point := player.position + Vector3.FORWARD.rotated(Vector3.UP, angle + attempt*2.4)*distance
		point.y = 0
		if maxf(absf(point.x),absf(point.z)) > Bot.EDGE:
			continue
		var gap := 9.0
		for other in bots:
			gap = minf(gap,point.distance_squared_to(other.position))
		if gap > clearance:
			best = point
			clearance = gap
		if gap >= 9.0:
			break
	return best

func spawn(player: Node3D, health_scale:=1.) -> void:
	if bots.size() >= LIMIT:
		return
	var bot := Bot.new()
	var heavy := spawned % 4 == 3
	var tier := floori(seconds/60.)
	var health := mini(Upgrades.POWER_CAP,24 + 6*tier) if heavy else 20 + 2*tier
	add_child(bot)
	bot.yard=yard
	bot.winding.connect(warning.emit)
	bot.setup(art,heavy,mini(255,roundi((health+maxi(0,tier-2)*4)*health_scale)),spawned)
	bot.set_meta("serial",spawned+1)
	bot.position = _spawn_point(player)
	var aim := player.position - bot.position
	bot.rotation.y = atan2(aim.x,aim.z)
	bots.append(bot)
	spawned += 1

func damage(amount: int, from_pos := Vector3.ZERO) -> void:
	if safe <= 0 and safe_drive<=0:
		if systems.field: amount=roundi(amount*(1.-systems.spec.mitigation))
		hp = maxi(0,hp-amount)
		safe = immunity
		hurt.emit(from_pos)

func gain(amount: int) -> void:
	xp += amount
	while xp>=need:
		xp -= need
		level += 1
		pending += 1
		need += 2

func strike(bot: Bot, origin: Vector3,amount:=-1) -> void:
	if bot.hp<=0: return
	if amount<0: attack_delay = cooldown*(.5 if surge>0 else 1.0)
	bot.hp -= power if amount<0 else amount
	if bot.flash<.09: spark.emit(bot.position)
	bot.impact()
	if amount<0: struck.emit(origin,bot.position)
	if bot.hp<=0:
		kills += 1
		if hp>0 and kills%5==0:
			hp = mini(max_hp,hp+salvage)
		for j in 2:
			reloads[j] = maxf(0,reloads[j]-recovery)
		destroyed.emit(bot.position)
		var value:=5 if bot is Thistle else 1
		var place := bot.position + Vector3.UP*.58
		if drops.size() < MAX_DROPS:
			var drop := art.model(self,"cog",place)
			drop.rotation.z = PI/4
			drop.set_meta("count",value)
			drops.append(drop)
		else:
			var closest := drops[0]
			for existing in drops:
				if existing.position.distance_squared_to(place) < closest.position.distance_squared_to(place):
					closest = existing
			closest.set_meta("count",int(closest.get_meta("count",1)) + value)
			closest.scale = Vector3.ONE*1.35
		bots.erase(bot)
		bot.queue_free()

func _space_pack() -> void:
	# Bounded to 40 units. Share one symmetric separation pass at 10 Hz.
	for i in bots.size():
		var bot := bots[i]
		bot.separation = Vector3.ZERO
		for j in i:
			var other := bots[j]
			var off := bot.position-other.position
			if off.length_squared()>=36.:
				continue
			var spread := 2.45 if bot.heavy or other.heavy else 2.0
			if bot is Thistle or other is Thistle: spread=bot.footprint+other.footprint+.9
			var len := off.length()
			if len < spread:
				var away := off / len if len>.001 else Vector3.RIGHT
				var change := away * (spread-len) * 2.4
				bot.separation += change
				other.separation -= change
	for bot in bots:
		bot.separation = bot.separation.limit_length(3.0)

func wave_number() -> int:
	return 1+floori(seconds/WAVE_TIME)

func pressure() -> float:
	return minf(1.,seconds/180.)

func _boss_wave(point:Node3D,players:int,phase:float) -> void:
	var wave:=wave_number()
	if wave%Thistle.INTERVAL!=0: return
	if wave!=boss_wave:
		boss_wave=wave
		boss_arrivals=0
	var rank:=floori(float(wave)/Thistle.INTERVAL)
	var due:=2 if rank>=3 and phase>=10. else 1
	if boss_arrivals>=due: return
	boss_arrivals+=1
	var alive:=0
	var farthest:Bot
	for enemy in bots:
		if enemy is Thistle:
			alive+=1
		elif not farthest or point.position.distance_squared_to(enemy.position)>point.position.distance_squared_to(farthest.position):
			farthest=enemy
	if alive>=2: return
	# A saturated pack yields one slot without crediting a kill.
	if bots.size()>=LIMIT:
		bots.erase(farthest)
		farthest.queue_free()
	var boss:=Thistle.new()
	add_child(boss)
	boss.yard=yard
	boss.deploy(art,rank,players)
	boss.winding.connect(warning.emit)
	boss.fired.connect(boss_fired.emit)
	boss.position=_spawn_point(point,boss.clearance)
	var aim:=point.position-boss.position
	boss.rotation.y=atan2(aim.x,aim.z)
	spawned+=1
	boss.set_meta("serial",spawned)
	bots.append(boss)
	boss_arrived.emit(boss.rank)

func waves(dt:float,point:Node3D,intensity:=1.,health_scale:=1.,players:=1) -> bool:
	seconds+=dt
	var phase:=fmod(seconds,WAVE_TIME)
	if phase>=WAVE_TIME-REST:
		spawn_delay=0.
		return false
	_boss_wave(point,players,phase)
	spawn_delay-=dt
	if spawn_delay>0: return false
	var stage:=wave_number()-1
	var count:=mini(6,2+stage)
	for i in count:
		spawn(point,health_scale)
	spawn_delay=maxf(1.35,3.55-stage*.28)/intensity
	return true

func tick(delta: float, player: Node3D) -> void:
	field_tick(delta,player)
	if plan:
		if plan.position.distance_to(player.position)<2.6:
			found = true
			plan.queue_free()
			plan = null
	waves(delta,player)
	safe = maxf(0,safe-delta)
	attack_delay -= delta
	_spread_delay -= delta
	if _spread_delay<=0:
		_space_pack()
		_spread_delay = .1
	var nearest: Bot
	threat_range = INF
	var velocity: Vector3 = player.velocity if player is CharacterBody3D else Vector3.ZERO
	for bot in bots:
		if bot.advance(delta,player.position,velocity,pressure(),player):
			damage(bot.tuning().damage,bot.hit_point)
		var distance := player.position.distance_to(bot.position)
		if distance < threat_range:
			threat_range = distance
			nearest = bot
			threat = bot.position
	guns.step(delta,self,player)
	if nearest and nearest.hp<=0: threat_range=INF
	for i in range(drops.size()-1,-1,-1):
		var drop := drops[i]
		drop.rotate_y(delta*3)
		var dest := player.position+Vector3.UP*.58
		if suction>0 or drop.position.distance_to(dest)<=radius:
			drop.position = drop.position.move_toward(dest,delta*34)
			if drop.position.is_equal_approx(dest):
				drop.queue_free()
				drops.remove_at(i)
				var count := int(drop.get_meta("count",1))
				extra += bonus_xp * count
				var whole := floori(extra+.000001)
				gain(count+whole)
				extra = maxf(0.0,extra-whole)
				experienced.emit()

const RARITY := Upgrades.RARITY
const COLORS := Upgrades.COLORS
static var NAMES := Upgrades.CARDS.map(func(c: Dictionary) -> String: return c.name)
static var UNITS := Upgrades.CARDS.map(func(c: Dictionary) -> String: return c.unit)
static var DESCRIPTION := Upgrades.CARDS.map(func(c: Dictionary) -> String: return c.desc)
static var INCREMENT := Upgrades.CARDS.map(func(c: Dictionary) -> float: return c.step)
var ranks: Array[int] = []
var offers: Array[int] = []
var rarities: Array[int] = []
var generation := 0

func _init() -> void:
	ranks.resize(Upgrades.CARDS.size())
	ranks.fill(0)

func roll(excluded: Array[int] = []) -> void:
	generation += 1
	offers = Upgrades.choices(power,excluded)
	rarities.clear()
	for i in 3:
		rarities.append(Upgrades.rarity(randf()))

func synergy(id: int) -> String:
	return Upgrades.synergy(id,_slots)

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
	return Upgrades.improved(id,value(id),rarities[index],_slots)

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
	roll(offers)
	return true
