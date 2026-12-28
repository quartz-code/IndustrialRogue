extends "res://tests/arsenal.gd"

const Yard=preload("res://models/scrapyard.gd")
const Replicas=preload("res://net/replicas.gd")
const Bot=Run.Bot
const DT:=1./60.
var car:=CharacterBody3D.new()
var field:=Run.new()
var notices:=0

func make(heavy:bool,p:Vector3) -> Bot:
	var bot:=Bot.new()
	field.add_child(bot)
	bot.setup(field.art,heavy,30,1)
	bot.yard=true
	bot.position=Yard.on_ground(p)
	return bot

func step(bot:Bot,dt:=DT) -> bool:
	return bot.advance(dt,car.position,car.velocity,0.,car)

func exercise() -> void:
	root.add_child(car)
	root.add_child(field)
	field.setup(Profile.new())
	field.yard=true
	field.spawn_delay=100.
	field.attack_delay=100.
	for heavy in [false,true]:
		car.position=Yard.on_ground(Vector3(0,0,20))
		var bot:=make(heavy,Vector3(0,0,18))
		field.bots.append(bot)
		var hp:=field.hp
		field.safe=0.
		field.tick(DT,car)
		check(bot.phase==Bot.Phase.WINDUP and hp==field.hp,"touch without damage")
		for i in (50 if heavy else 26): field.tick(DT,car)
		check(bot.phase==Bot.Phase.WINDUP and hp==field.hp,"full telegraph")
		for i in 12: field.tick(DT,car)
		check(field.hp==hp-(18 if heavy else 10) and bot.phase==Bot.Phase.RECOVER,"one active hit")
		hp=field.hp
		for i in 25:
			field.safe=0.
			field.tick(DT,car)
		check(hp==field.hp and bot.phase==Bot.Phase.RECOVER,"cooldown even without immunity")
		field.bots.clear()
		bot.free()
		bot=make(heavy,Vector3(0,0,14))
		step(bot)
		var yaw:=bot.rotation.y
		car.position.x=5.
		var strikes:=0
		for i in 100:
			if step(bot): strikes+=1
		check(strikes==0 and bot.phase==Bot.Phase.RECOVER and is_equal_approx(bot.rotation.y,yaw),"sidestep fixed direction")
		bot.free()
		car.position.x=0.
		bot=make(heavy,Vector3(0,0,15))
		step(bot)
		bot.push_away(car.position)
		check(bot.phase==Bot.Phase.RECOVER and not step(bot),"wave interrupts preparation")
		bot.free()
	var ram:=make(true,Vector3(-13,0,5))
	car.position=Yard.on_ground(Vector3(-13,0,-12))
	ram.rotation.y=PI
	ram.phase=Bot.Phase.STRIKE
	ram.remaining=.72
	check(not step(ram,.72) and ram.phase==Bot.Phase.RECOVER and ram.position.z>=4.41,"wall stops swept charge")
	ram.free()
	car.position=Yard.on_ground(Vector3(0,0,20))
	ram=make(true,Vector3(0,0,12))
	step(ram)
	for i in 51: step(ram)
	car.position.z=10.
	var fast:=step(ram,.15)
	var gap:=Vector2(absf(ram.position.x)-1.32,absf(ram.position.z-car.position.z)-2.02).max(Vector2.ZERO)
	check(fast and gap.length()>=.819 and ram.hit_point.z>car.position.z,"fast opposing motion")
	check(not step(ram),"one contact per charge")
	ram.free()
	var cancel:=make(false,Vector3(0,0,15))
	step(cancel)
	check(not cancel.advance(DT,cancel.position,Vector3.ZERO,0.) and cancel.phase==Bot.Phase.RECOVER,"target lost")
	cancel.free()
	var pinned:=make(false,Vector3(-8,0,-3))
	car.position=Yard.on_ground(Vector3(-6.5,0,-3))
	pinned.separate(car)
	check(Yard.clear(Vector2(pinned.position.x,pinned.position.z),.92) and absf(pinned.position.z+3.)>=2.02,"escape along wall")
	pinned.free()
	var client:=Replicas.new(field)
	field.warning.connect(func(_p,_heavy): notices+=1)
	client.change(0,[42,0,Replicas.point(Vector3(0,0,12))])
	var source:=make(false,Vector3(0,0,12))
	source.rotation.y=-1.24
	for phase in [0,1,1,2,3,0]:
		source.phase=phase
		source.remaining=.23
		client.update([42,Replicas.point(source.position),Replicas.pack_bot(source)],[])
		var copy:Bot=client.bots[42]
		check(copy.phase==phase and absf(copy.remaining-.23)<.01 and copy.hp==30,"replica phase and clock")
		if phase==1: check(absf(copy.rotation.y+1.24)<.002,"fixed direction")
	check(notices==1,"one warning per preparation")
	field.free()
	car.free()
	print("ENEMY checks=",checks," failed=",failures)
	quit(int(failures>0))
