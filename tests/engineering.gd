extends SceneTree

const Game=preload("res://main.gd")
const Eng=preload("res://engineering.gd")
const Profile=Game.Profile
const Act=preload("res://tests/action.gd")
var checks:=0
var failed:=0
var profile:=Profile.new()

func _initialize() -> void:
	call_deferred("test")

func check(condition:bool, label:String) -> void:
	checks+=1
	if not condition:
		failed+=1
		push_error(label)

func snapshot(patch:Dictionary={}) -> Dictionary:
	return profile.stats(Game.Parts.BASE.merged(patch,true))

func loaded(patch:Dictionary={}) -> Eng:
	var drive:=Eng.new(snapshot(patch))
	drive.control(1.,false,30.)
	return drive

func configuration() -> void:
	var standard:=snapshot()
	check(standard.mass==1550,"standard mass")
	check(standard.speed==16 and standard.accel==15,"standard motion")
	check(standard.power==180 and is_equal_approx(standard.specific,180./1.55),"power per tonne")
	var armored:=snapshot({panel=8})
	check(armored.mass==1750 and armored.hull==135,"plate")
	check(is_equal_approx(armored.braking,pow(1550./1750,.35)) and is_equal_approx(armored.handling,sqrt(1550./1750)),"braking and handling")
	var config:=Game.Parts.BASE.duplicate()
	for i in 12:
		config.panel=8
		check(profile.stats(config)==armored,"no stacking")
		config.panel=-1
		check(profile.stats(config)==standard,"restore after removal")
	for key in ["fl","fr","rl","rr"]:
		check(snapshot({key:-1}).mass==1525 and snapshot({key:13}).mass==1563,"individual wheel "+key)
	var none:=snapshot({engine=-1,aux_l=0})
	check(none.speed==0 and none.accel==0 and none.power==0,"no engine")
	var reserve:=snapshot({battery=6})
	check(reserve.mass==1575 and reserve.capacity==160 and reserve.regen==7 and reserve.shield==12.75 and reserve.wave==9,"reserve")
	var extra:=Eng.calculate({motor=3,other=9},profile.owned,{mass=950,reference_mass=1155,hull=80,radius=8,reach=15})
	check(extra.mass==1155 and extra.speed==16 and extra.grip==25,"custom chassis and arbitrary mount keys")
	for patch:Dictionary in [{},{engine=4},{engine=4,radiator=17},{engine=4,radiator=17,battery=6,panel=8,aux_l=0,aux_r=2}]:
		var s:=snapshot(patch)
		print("BUILD ",patch," mass %.0f speed %.3f accel %.3f power/t %.3f heat %.0f cooling %.0f capacity %.0f"%[s.mass,s.speed,s.accel,s.specific,s.max_heat,s.cooling,s.capacity])

func thermal() -> void:
	var cold:=loaded()
	cold.advance(90,false,false)
	check(cold.temperature==20,"MK-I full load")
	var dual:=loaded({engine=4,radiator=17})
	dual.advance(90,false,false)
	check(dual.temperature==20,"R-8 full load")
	var hot:=loaded({engine=4})
	hot.advance(25,false,false)
	check(is_equal_approx(hot.temperature,70.) and hot.phase==Eng.Phase.WARM and hot.speed_limit()==hot.spec.speed,"+2 per second, warning")
	hot.advance(7.5,false,false)
	check(hot.phase==Eng.Phase.HOT and is_equal_approx(hot.acceleration(),hot.spec.accel*.85),"85 derating")
	hot.advance(2,false,false)
	check(is_equal_approx(hot.speed_limit(),hot.spec.speed*.85),"no cumulative penalty")
	hot.advance(5.5,false,false)
	check(hot.phase==Eng.Phase.CRITICAL and is_equal_approx(hot.acceleration(),hot.spec.accel*.7),"100 critical")
	hot.advance(10,false,false)
	check(hot.phase==Eng.Phase.EMERGENCY and hot.temperature==120 and hot.acceleration()>0,"120 emergency, still drives")
	hot.spend(0)
	check(hot.temperature==120,"burst capped")
	hot.advance(8,false,false)
	check(hot.temperature>85 and hot.phase==Eng.Phase.EMERGENCY,"emergency retained")
	hot.advance(.75,false,false)
	check(is_equal_approx(hot.temperature,85.) and hot.phase==Eng.Phase.HOT,"forced cooldown under load")
	hot.control(0,false,0)
	hot.advance(30,false,false)
	check(hot.temperature==20 and hot.phase==Eng.Phase.NORMAL and hot.acceleration()==hot.spec.accel,"idle restores output")
	var boosted:=loaded({engine=4,aux_l=0})
	boosted.advance(12,false,false)
	check(boosted.phase==Eng.Phase.CRITICAL and not boosted.turbo,"turbo cut")
	boosted.control(0,false,0)
	boosted.advance(.5,false,false)
	boosted.control(1,false,25)
	check(not boosted.turbo and boosted.temperature<100,"thermal deadband")
	boosted.control(0,false,0)
	boosted.advance(.5,false,false)
	boosted.control(1,false,25)
	check(boosted.turbo,"thermal restart")
	var steps:=[]
	for fps in [30,60,120]:
		var sim:=loaded({engine=4,aux_l=0})
		for frame in 54*fps: sim.advance(1./fps,false,false)
		steps.append(sim)
	for sim:Eng in steps:
		check(absf(sim.temperature-steps[0].temperature)<.1 and absf(sim.energy-steps[0].energy)<.1 and sim.phase==steps[0].phase,"consistent simulation steps")

func electrical() -> void:
	var sys:=loaded({aux_l=0,aux_r=2})
	sys.advance(1,true,false)
	check(sys.turbo and sys.field and is_equal_approx(sys.energy,93.) and is_equal_approx(sys.temperature,23.),"combined consumption")
	sys.advance(1,false,false)
	check(not sys.field and is_equal_approx(sys.energy,90.),"field idle")
	sys=loaded({aux_l=0,aux_r=2,radiator=17})
	sys.energy=90
	sys.advance(30,false,false)
	check(not sys.turbo and sys.depleted and sys.energy==0,"empty cut")
	sys.advance(3,true,false)
	check(not sys.turbo and not sys.field and is_equal_approx(sys.energy,15),"recharge hysteresis")
	sys.advance(1.,false,false)
	check(sys.turbo and not sys.depleted,"restart")
	sys.control(1,true,20)
	sys.advance(30,false,false)
	check(not sys.turbo and sys.energy==100 and sys.temperature==20,"brake, max clamp")
	var run:=Game.Run.new()
	root.add_child(run)
	profile.issue(2)
	profile.fit(0,2)
	run.setup(profile)
	sys=run.systems
	run.threat_range=2
	run.field_tick(.1,run)
	run.damage(20)
	check(run.hp==135,"field reduces damage")
	check(run.use_ability(0,Vector3.ZERO) and sys.energy==65 and sys.temperature==26 and not sys.field,"Q charge and heat once")
	check(not run.use_ability(0,Vector3.ZERO) and sys.energy==65 and sys.temperature==26,"cooldown consumes nothing")
	run.field_tick(1,run)
	check(not sys.field and is_equal_approx(sys.energy,70.),"Q suppresses continuous field draw")
	check(run.use_ability(1,Vector3.ZERO) and is_equal_approx(sys.energy,45.) and is_equal_approx(sys.temperature,29.),"F charge and heat once")
	run.field_tick(3,run)
	check(sys.field and is_equal_approx(sys.energy,56.),"resume field only after Q ends")
	run.reloads=[0.,0.]
	sys.energy=24
	for i in 2:
		check(not run.use_ability(i,Vector3.ZERO) and run.reloads[i]==0 and sys.energy==24 and sys.temperature==20,"insufficient energy")
	sys.energy=0
	run.spawn(run)
	run.spawn_delay=1.
	var before:=run.bots[0].hp
	run.bots[0].position=Vector3(0,0,-12)
	run.bots[0].hp=100
	run.guns.look.y=-.065
	run.guns.trigger=1
	for i in 12: run.tick(.01,run)
	check(sys.depleted and run.bots[0].hp==100 and sys.speed_limit()>0,"unpowered PT stops, mobility retained")
	# Since 0.4.2 a mechanical manual gun is the empty-battery fallback.
	run.guns.trigger=0
	run.guns.configure({roof=19})
	run.guns.look.y=-.065
	for i in 12: run.tick(.01,run)
	sys.energy=0
	run.guns.trigger=1
	before=run.bots[0].hp
	run.tick(.01,run)
	check(run.bots[0].hp==before-21 and sys.depleted and sys.speed_limit()>0,"basic attack and mobility at empty")
	run.queue_free()

func integration() -> void:
	var game:=Game.new()
	var p:=game.profile
	p.path="user://engineering-%d.save"%Time.get_ticks_usec()
	var old:=FileAccess.open(p.path,FileAccess.WRITE)
	var original:=Game.Parts.BASE.merged({engine=4},true)
	for k in Game.Parts.GUNS+Game.Parts.CONTROLS: original.erase(k)
	old.store_var({v=2,credits=65,outings=3,owned=[true,true,false,true,true,true,false,false,false],
		blueprint=true,inventory=[0,1,3,4,5,7,9,10,11,12],hood=false,mounted=original})
	old.close()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	check(not p.blocked and p.credits==65 and p.owned[3] and p.blueprint and p.outings==3 and p.at(8)==4 and not p.owns(17),"nine-product v2 fixture")
	Act.use(game,6)
	game.change_page()
	game.change_page()
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_2
	event.pressed=true
	game._unhandled_input(event)
	check(p.credits==0 and p.owns(17) and game.objects.has(33),"buy on page three")
	game.resume(Game.Mode.SHOP)
	Act.use(game,7)
	Act.use(game,10)
	Act.store(game)
	check("Радиатор" in p.missing(),"required radiator")
	game.actor.position=Game.Parts.shelf(17)+Vector3(0,-1.185,1.8)
	game.camera.look_at(Game.Parts.shelf(17))
	game.focus()
	check(game.target==33,"physical shelf target")
	Act.use(game,33)
	check(game.held==17 and p.stats(p.mounted).mass==1590,"held cooler excluded")
	Act.use(game,10)
	Act.use(game,7)
	var saved:=Profile.new()
	saved.path=p.path
	check(saved.restore() and saved.owns(17) and saved.at(10)==17 and saved.credits==0 and saved.hull()==125,"new radiator persisted")
	game.board()
	game.launch()
	var sys:=game.run.systems
	sys.spend(0)
	event.physical_keycode=KEY_ESCAPE
	game._unhandled_input(event)
	game._physics_process(1.)
	check(game.mode==Game.Mode.PAUSE and sys.energy==65 and sys.temperature==26,"pause")
	game.unpause()
	game.run.gain(game.run.need)
	game.offer()
	game._physics_process(1.)
	check(game.mode==Game.Mode.CARDS and sys.energy==65 and sys.temperature==26,"cards")
	game.unlock_at=0
	game.pick(0,game.run.generation)
	sys.temperature=119
	sys.spend(1)
	check(sys.phase==Eng.Phase.EMERGENCY,"burst triggers emergency immediately")
	game.finish(false)
	game.board()
	game.launch()
	sys=game.run.systems
	check(sys.temperature==20 and sys.energy==100 and sys.phase==Eng.Phase.NORMAL and sys.spec.cooling==8 and game.run.level==1,"new sortie resets systems")
	await create_timer(.3).timeout
	game.queue_free()
	await create_timer(.3).timeout

func test() -> void:
	configuration()
	thermal()
	electrical()
	await integration()
	print("ENGINEERING checks=",checks," failed=",failed)
	quit(1 if failed else 0)
