extends Node
# Host only. Existing Run objects hold personal equipment and attack state.
const Driver=preload("res://net/driver.gd")
const Run=Driver.Run
const INTENSITY:=[0.,1.,1.55,2.,2.4]
const HEALTH:=[0.,1.,1.15,1.30,1.45]
const EXPERIENCE:=[0.,1.,1.45,1.85,2.2]
var field:Run
var crew:Dictionary
var match_node
var connected:=0
var kills:=0
var pool:=0.
var rescues:=0
var peak:=0
var wave_index:=0
var targets:Dictionary={}
var clock_us:=0
var steps:=0
var drop_id:=0

func setup(parent) -> void:
	match_node=parent
	field=parent.field
	crew=parent.crew
	connected=crew.size()
	field.need=roundi(9*EXPERIENCE[connected])
	for d:Driver in crew.values():
		d.run.guns.shot.connect(parent.fire_event.bind(d.id))
		d.run.spark.connect(parent.game.weapon_hit)
		d.run.guns.explosion.connect(func(p): parent.effect(6,d.id,p,p))
		d.run.yard=field.yard
		d.run.bots=field.bots
		d.run.drops=field.drops
		d.run.cases=field.cases
		d.run.struck.connect(func(a,b): parent.effect(0,d.id,a,b))
		d.run.destroyed.connect(func(p): parent.effect(1,d.id,p,p))
		d.run.hurt.connect(func(p): parent.effect(4,d.id,p,p))
		d.run.collected.connect(func(msg): parent.notice(d.id,msg))
		d.run.systems.notice.connect(func(msg): parent.notice(d.id,msg))

func active() -> Array:
	return crew.values().filter(func(d): return d.active())

func nearest(bot:Run.Bot,drivers:Array) -> Driver:
	var serial:int=bot.get_meta("serial")
	var chosen:Driver
	var best:=INF
	for d:Driver in drivers:
		if d.picking>0: continue
		if bot.locked_id==d.body.get_instance_id(): return d
		var gap:=bot.position.distance_squared_to(d.body.position)
		if targets.get(serial)==d.id: gap*=.68
		if gap<best:
			chosen=d
			best=gap
	if chosen: targets[serial]=chosen.id
	return chosen

func attack(d:Driver,dt:float) -> void:
	var r:=d.run
	var target:Run.Bot
	r.threat_range=INF
	for bot in field.bots:
		var gap:=d.body.position.distance_to(bot.position)
		if gap<r.threat_range:
			target=bot
			r.threat_range=gap
			r.threat=bot.position
	var prev:=field.drops.size()
	var before:=r.kills
	if d.active():
		r.guns.trigger=((d.command>>6)|d.fire_edges)&7 if d.stale<.45 else 0
		d.fire_edges=0
		r.guns.step(dt,r,d.body)
	else:
		# Rounds fired before a breakdown still resolve hits and award their owner.
		r.guns.missiles(dt,r,d.body)
	d.inflicted=r.guns.damage
	if r.kills>before:
		kills+=r.kills-before
		pool+=(r.kills-before)*3./INTENSITY[connected]
		var alive:={}
		for b in field.bots: alive[b.get_meta("serial")]=true
		for serial in targets.keys():
			if not alive.has(serial): targets.erase(serial)
		for j in range(prev,field.drops.size()):
			drop_id+=1
			field.drops[j].set_meta("serial",drop_id)

func gain(amount:int) -> void:
	field.xp+=amount
	while field.xp>=field.need:
		field.xp-=field.need
		field.level+=1
		match_node.freeze_cards(true)
		field.need=roundi((9+2*(field.level-1))*EXPERIENCE[connected])
		for d:Driver in active():
			d.run.pending+=1
			d.run.level=field.level
			if d.picking<=0: offer(d)

func offer(d:Driver) -> void:
	d.run.roll()
	d.picking=1.
	match_node.cards_changed(d)

func choose(d:Driver,index:int,token:int) -> void:
	if not d.active() or d.picking<=0 or token!=d.run.generation: return
	if index==-1:
		if d.run.reroll(): match_node.cards_changed(d)
	elif d.run.choose(index,token):
		d.picking=0.
		match_node.cards_changed(d)
		if d.run.pending>0: offer(d)
		match_node.check_choices()

func loot(dt:float,drivers:Array) -> void:
	for d:Driver in drivers:
		if field.plan and d.body.position.distance_to(field.plan.position)<2.6:
			field.found=true
			field.plan.queue_free()
			field.plan=null
			match_node.notice(0,"Чертёж сканера   /   Для всего экипажа")
	for i in range(field.drops.size()-1,-1,-1):
		var drop:=field.drops[i]
		drop.rotate_y(dt*3)
		var collector:Driver
		var best:=INF
		for d:Driver in drivers:
			var gap:=drop.position.distance_to(d.body.position+Vector3.UP*.58)
			if gap<best and (d.run.suction>0 or gap<=d.run.radius):
				best=gap
				collector=d
		if not collector: continue
		var dest:=collector.body.position+Vector3.UP*.58
		drop.position=drop.position.move_toward(dest,dt*34.)
		if drop.position.is_equal_approx(dest):
			field.drops.remove_at(i)
			drop.queue_free()
			var count:=int(drop.get_meta("count",1))
			var r:=collector.run
			r.extra+=r.bonus_xp*count
			var whole:=floori(r.extra+.000001)
			r.extra=maxf(0.,r.extra-whole)
			gain(count+whole)
			match_node.effect(5,collector.id,dest,dest)

func disable(d:Driver) -> void:
	d.run.hp=0
	d.down=Driver.DOWN_TIME
	d.drive.reset(d.body)
	d.command=0
	d.fire_edges=0
	d.run.guns.cancel_requests()
	if d.run.guns.mortar: d.run.guns.mortar.interrupt()
	if d.run.guns.has_module(): d.run.guns.clear_lock()
	d.run.pending=0
	d.run.offers.clear()
	d.picking=0.
	match_node.condition(d)

func recover(dt:float,drivers:Array) -> void:
	var used:={}
	for d:Driver in crew.values():
		if d.left or d.down<=0: continue
		d.down=maxf(0.,d.down-dt)
		var helper:=0
		for other:Driver in drivers:
			if other.id in used or other.stale>.25 or other.command&32==0 or other.picking>0: continue
			if other.body.position.distance_to(d.body.position)>5.: continue
			helper=other.id
			if helper==d.helper: break
		if helper!=d.helper or d.down<=0:
			d.progress=0.
			d.helper=helper
		if d.down<=0:
			match_node.condition(d)
		elif helper:
			used[helper]=true
			d.progress+=dt
			if d.progress+.00001>=Driver.RESCUE_TIME:
				d.run.hp=ceili(d.run.max_hp*.35)
				d.run.safe=4.
				d.down=0.
				d.progress=0.
				d.helper=0
				crew[helper].rescues+=1
				rescues+=1
				match_node.condition(d)

func step(dt:float) -> void:
	var start:=Time.get_ticks_usec()
	var drivers:=active()
	connected=match_node.s.members.size()
	if drivers.is_empty():
		match_node.finish(false)
		return
	if match_node.drafting: return
	for d:Driver in drivers:
		var r:=d.run
		d.move(dt)
		r.field_tick(dt,d.body)
		r.safe=maxf(0.,r.safe-dt)
		r.attack_delay-=dt
	recover(dt,drivers)
	if field.waves(dt,drivers[wave_index%drivers.size()].body,INTENSITY[connected],HEALTH[connected],connected):
		wave_index+=1
	peak=maxi(peak,field.bots.size())
	field._spread_delay-=dt
	if field._spread_delay<=0:
		field._space_pack()
		field._spread_delay=.1
	var bodies:=drivers.map(func(driver): return driver.body)
	for bot in field.bots:
		if drivers.is_empty(): break
		var d:=nearest(bot,drivers)
		if not d:
			bot.advance(dt,bot.position,Vector3.ZERO,0.,null,bodies)
			continue
		if bot.advance(dt,d.body.position,d.body.velocity,field.pressure(),d.body,bodies):
			var was:=d.run.hp
			d.run.damage(bot.tuning().damage,bot.hit_point)
			d.received+=was-d.run.hp
			if d.run.hp<=0:
				disable(d)
				drivers.erase(d)
	for d:Driver in drivers:
		if d.picking<=0: attack(d,dt)
	for d:Driver in crew.values():
		if not d.left and not d.active() and d.run.guns.special_roof() and not d.run.guns.rockets.is_empty():
			attack(d,dt)
	loot(dt,drivers)
	for d:Driver in crew.values():
		d.run.team_credits=roundi(pool)
		d.run.xp=field.xp
		d.run.need=field.need
		d.run.seconds=field.seconds
		d.run.level=field.level
	clock_us+=Time.get_ticks_usec()-start
	steps+=1
	if active().is_empty(): match_node.finish(false)
