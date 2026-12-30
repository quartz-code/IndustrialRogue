extends "res://run.gd"

const Machine = preload("res://director/burmalda.gd")
const Rules = preload("res://director/encounter.gd")
const Guard = preload("res://director/yard_thistle.gd")
const Kuzina = preload("res://director/kuzina.gd")
const Shustrik = preload("res://director/shustrik.gd")
const Regent = preload("res://director/regent.gd")
const Court = preload("res://models/director_yard.gd")
const ENTRY := Vector3(49,0,-14)
enum Trial { THISTLE, DUEL, SUCCESSION, KUZINA, SHUSTRIK }
var trial := Trial.THISTLE
var opponent: Guard
var press := preload("res://director/press.gd").new()
var director: Machine
var escort: Guard
var rules := Rules.new()
var relay_strikes := 0
var completed := false
var introduced := false
var cooled := false
signal special_impact(point: Vector3, size: float)
signal reveal
signal evacuating

func _guard(at: Vector3, level_rank: int, kind: Rules.Kind, copy := false) -> Guard:
	var bot: Guard
	if kind==Rules.Kind.REGENT:
		var regent := Regent.new()
		regent.copy = copy
		bot = regent
	else:
		bot = Guard.new()
	return _deploy(bot,at,level_rank)

func _deploy(bot: Guard, at: Vector3, level_rank: int) -> Guard:
	add_child(bot)
	bot.deploy(art, level_rank, 1)
	if bot is Regent or bot is Kuzina or bot is Shustrik:
		bot.special.harm.connect(damage)
		bot.special.impact.connect(special_impact.emit)
	bot.position = at
	bot.winding.connect(warning.emit)
	bot.fired.connect(boss_fired.emit)
	spawned += 1
	bot.set_meta("serial",spawned)
	bots.append(bot)
	return bot

func supplies(_has_plan: bool, _outings: int) -> void:
	add_child(press)
	if trial not in [Trial.KUZINA,Trial.SHUSTRIK]: press.build(art)
	if trial==Trial.SHUSTRIK:
		opponent = _deploy(Shustrik.new(),Vector3(0,0,17),3)
	elif trial==Trial.KUZINA:
		opponent = _deploy(Kuzina.new(),Vector3(0,0,17),3)
	elif trial==Trial.THISTLE:
		opponent = _guard(Vector3(0,0,20),1,Rules.Kind.THISTLE)
	else:
		opponent = _guard(Vector3(0,0,20),2,Rules.Kind.REGENT)
	max_hp = 180
	hp = max_hp

func strike(bot: Bot, origin: Vector3, amount := -1) -> void:
	if bot.hp <= 0 or not bots.has(bot): return
	if bot is Kuzina or bot is Shustrik:
		var hit: int = bot.receive(origin,amount if amount>=0 else power)
		if hit<=0: return
		if hit>=bot.hp:
			if bot is Kuzina: bot._release_driver()
			else: bot.special.cancel()
			evacuating.emit()
			completed = true
			opponent = null
		super.strike(bot,origin,hit)
		if not completed: bot.update_stage()
		return
	if bot is Regent and amount>0: amount = bot.deflect(origin,amount)
	if bot == director:
		if director.hit_relay(origin): relay_strikes += 1
		elif amount > 0:
			amount = roundi(amount*director.damage_multiplier())
	if (amount if amount>=0 else power) >= bot.hp:
		if bot is Guard:
			var kind := Rules.Kind.REGENT if bot is Regent else Rules.Kind.THISTLE
			if not rules.record_victory(bot.get_meta("serial"),bot.rank,bot==escort,kind):
				bot.hp = 0
				destroyed.emit(bot.position)
				_retire()
				return
			opponent = null
			completed = trial==Trial.DUEL
		elif bot == director:
			completed = true
			press.hide()
			_retire()
			evacuating.emit()
	super.strike(bot,origin,amount)

func _retire() -> void:
	if is_instance_valid(escort):
		escort.hp = 0
		bots.erase(escort)
		escort.queue_free()
		escort = null

func _arrive() -> void:
	introduced = true
	rules.begin_encounter()
	if trial==Trial.SUCCESSION: hp = max_hp
	director = Machine.new()
	add_child(director)
	director.deploy(art)
	director.special.harm.connect(damage)
	director.special.impact.connect(special_impact.emit)
	director.position = Vector3(0,0,-46)
	director.rotation.y = PI
	director.winding.connect(warning.emit)
	spawned += 1
	director.set_meta("serial",spawned)
	bots.append(director)
	guns.rockets.clear()
	reveal.emit()

func tick(delta: float, player: Node3D) -> void:
	if completed: return
	if not introduced and bots.is_empty():
		_arrive()
		return
	super.tick(delta, player)

func waves(dt: float, point: Node3D, _intensity:=1., _scale:=1., _players:=1) -> bool:
	seconds += dt
	var pos := point.position
	cooled = Vector2(absf(pos.x)-Court.RING,pos.z).length()<=Court.PAD_RADIUS
	if cooled: systems._thermal_step(-dt*38.)
	if not introduced: return false
	# Resolve after the driver's movement and before any weapons this tick.
	var clear := pos.distance_to(ENTRY)>13. and director.position.distance_to(ENTRY)>16.
	rules.step(dt,100.*director.hp/Machine.HULL,2 if escort else 1,bots.size(),clear,relay_strikes,false,not director.airborne)
	relay_strikes = 0
	director.hot = systems.temperature >= 70.
	director.change(rules.phase,rules.call_state==Rules.Call.WARNING)
	if director.special.move==Machine.Special.Move.ORDER:
		press.order(director.special.aim)
	else:
		press.disarm()
	if press.advance(dt,pos,not director.calling):
		damage(press.DAMAGE,press.ring.position)
	if rules.call_state==Rules.Call.ACTIVE:
		if not escort:
			escort = _guard(ENTRY,rules.call_rank,rules.call_kind,true)
			boss_arrived.emit(rules.call_rank)
	else: _retire()
	return false

func reinforcement() -> String:
	return "Регент" if rules.call_kind==Rules.Kind.REGENT else "Чертополох"

func instruction() -> String:
	if completed: return "Проверка пройдена"
	if not introduced:
		if opponent is Regent or opponent is Kuzina or opponent is Shustrik: return opponent.hint()
		return "Уничтожьте Чертополох"
	if rules.call_state == Rules.Call.WARNING:
		return "РЕЛЕ   %d/2    •    %s через %.1f с" % [rules.relay_hits,reinforcement(),rules.remaining]
	if escort:
		var rank := "II" if rules.call_rank==2 else "I"
		var summary := "%s %s   •   %d с"%[reinforcement(),rank,ceili(rules.remaining)]
		if not director.hint.is_empty(): return summary+"   /   "+director.hint
		if escort is Regent and escort.special.move!=Regent.Special.Move.BASIC:
			return summary+"   /   "+escort.hint()
		if escort.phase==escort.Phase.WINDUP:
			return summary+"   /   "+("Залп помощника" if escort.shooting else "Таран помощника")
		return summary+"   /   Корпус %d%%"%ceili(100.*escort.hp/escort.hull)
	if cooled and director.hint.is_empty(): return "Охлаждение двигателя"
	return director.hint
