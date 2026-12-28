extends SceneTree

const Boss = preload("res://director/burmalda.gd")
const DT := 1./60.
var boss := Boss.new()
var car := CharacterBody3D.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(message)

func wind(stage: int, start: Vector3, driver: Vector3) -> void:
	boss.change(stage,false)
	boss.position = start
	car.position = driver
	boss._prepare(driver,Vector3.ZERO)

func step(dt := DT) -> bool:
	return boss.advance(dt,car.position,car.velocity,1.,car)

func resolve() -> int:
	var hits := 0
	for tick in 270:
		if step(): hits += 1
		if boss.phase == Boss.Phase.RECOVER: break
	return hits

func lock_guns(at: Vector3, driver: Vector3) -> void:
	boss._rest(0.)
	boss.volley_due = true
	boss.position = at
	car.position = driver
	step()
	check(boss.shooting and boss.quartz.visible and boss.phase==Boss.Phase.WINDUP,"paired shot is announced")

func volleys() -> void:
	var start := Vector3(0,0,-28)
	var target := Vector3(0,0,9)
	lock_guns(start,target)
	var mark := boss.lock
	check(not step(1.) and not boss.overheated,"no early impact")
	for i in 2:
		var gun := boss.rig.emitters[i]
		var muzzle := boss.rig.muzzle(i)
		check((-gun.global_basis.z.normalized()).dot(muzzle.direction_to(mark))>.9999,"barrel faces locked point")
		check(boss.quartz.flares[i].global_position.is_equal_approx(muzzle),"beam starts at muzzle")
	car.position.x += Boss.Quartz.RADIUS+.1
	check(resolve()==0 and boss.lock==mark,"driver can evade both guns after lock")
	check(boss.overheated and not boss.quartz.visible and not boss.shooting,"clean recovery")
	step(1.5)
	check(boss.lane.visible and not boss.shooting,"alternate with ram")
	lock_guns(start,target)
	check(step(2.) and boss.tuning().damage==Boss.VOLLEY_DAMAGE,"large step resolves just one paired shot")
	check(resolve()==0,"no continuous damage in flash")
	lock_guns(start,target)
	boss.push_away(target)
	check(not boss.shooting and not boss.quartz.visible and not step(.5),"pulse cancels the telegraph")
	lock_guns(start,target)
	boss.change(2,true)
	check(not boss.shooting and not step(2.) and not boss.quartz.visible,"call interrupts volley")
	boss.change(2,false)
	lock_guns(Vector3.ZERO,Vector3(18,0,33))
	car.position = Vector3(23,0,33)
	check(resolve()==0,"turn behind cover inside blast radius")
	for x: float in [-25.,25.]:
		for z: float in [-45.,45.]:
			boss.position = Vector3(x,0,0)
			boss.volley_due = true
			check(not boss._lock_volley(Vector3(x,0,z)),"no lock across a bunker")
	boss.change(1,false)

func choreography() -> void:
	var start := Vector3(0,0,-28)
	var target := Vector3(0,0,9)
	boss.rotation.y = 0.
	wind(1,start,target)
	var lane := boss.lane.global_basis.z.normalized()
	check(boss.basis.z.dot(lane)<-.99,"no instant U-turn")
	step(.32)
	check(absf(boss.basis.z.dot(lane))<.8,"chassis passing through turn")
	step(.57)
	check(boss.basis.z.dot(lane)>.999 and boss.phase==Boss.Phase.WINDUP,"aligned with warning before launch")
	boss.push_away(target)
	wind(2,start,target)
	var chassis := boss.rig.get_node("Chassis") as Node3D
	for i in 58: step()
	var high := chassis.position.y
	for i in 19: step()
	check(chassis.position.y<high-.26,"pounce loads suspension")
	var foot := boss.rig.get_node("Paw0") as Node3D
	var planted := foot.position.y
	for i in 31: step()
	check(boss.airborne and foot.position.y>planted+2.,"paws tuck during flight")
	check(resolve()==1,"slam resolves once")
	wind(3,start,target)
	for i in 41: step()
	check(boss.rig.drive.jets[0].is_visible_in_tree() and boss.damage_multiplier()==.5,"boosters and dash armour")
	boss.push_away(target)
	check(boss.damage_multiplier()==1.,"interrupted sprint loses armour")
	boss.change(1,false)

func interception() -> void:
	boss.change(1,false)
	boss.position = Vector3(0,0,-18)
	car.position = Vector3(0,0,9)
	boss._prepare(car.position,Vector3.RIGHT*14.)
	var locked := boss.goal
	check(locked.x>6. and Boss.fits(locked),"cut across a predictable drive")
	car.position.x = -6.
	step(.4)
	check(boss.goal==locked,"no tracking after lane lock")
	boss.change(3,false)
	boss.combo = 1
	step(1.11)
	check(boss.feint and not boss.lane.visible and boss.phase==Boss.Phase.RECOVER,"second dash starts with a harmless feint")
	car.position.x = 2.
	car.velocity = Vector3.LEFT*13.
	check(not step(Boss.FEINT_TIME+.01) and boss.lane.visible and boss.goal.x<0.,"commit to a fresh intercept only after feint")
	locked = boss.goal
	car.velocity = Vector3.RIGHT*13.
	check(not step(.6) and boss.goal==locked,"full second warning survives direction change")
	boss.change(1,false)
	car.velocity = Vector3.ZERO

func press_interlock(art: Boss.Art) -> void:
	var press := preload("res://director/press.gd").new()
	root.add_child(press)
	press.build(art)
	for i in 12:
		press.advance(.6,Vector3.RIGHT*i*5.,true)
	check(not press.ring.visible,"moving car avoids lock")
	var stop := Vector3.RIGHT*20.
	for i in 180: press.advance(DT,stop,false)
	check(press.remaining==0.,"relay call suppresses new press orders")
	for i in 149: press.advance(DT,stop,true)
	var before := press.remaining
	check(press.ring.visible and before>1.7 and press.anchor==stop,"full warning before damage")
	press.advance(0.,Vector3.ZERO,true)
	check(press.remaining==before and press.anchor==stop,"frozen press does not chase")
	check(not press.advance(2.,Vector3.ZERO,true) and not press.ring.visible,"dodge outside the fixed disc")
	press.advance(1.,stop,true)
	press.advance(2.6,stop,true)
	check(press.advance(2.,stop,true) and not press.advance(.2,stop,true),"one impact even on long frames")
	press.free()

func exercise() -> void:
	var art := Boss.Art.new()
	var yard := Boss.Court.new()
	root.add_child(yard)
	yard.build(art)
	press_interlock(art)
	root.add_child(boss)
	boss.deploy(art)
	root.add_child(car)
	art.collider(car,Vector3(2.64,1.6,4.04)).position.y = .8
	await physics_frame
	interception()
	volleys()
	choreography()
	var north := Vector3(0,0,-28)
	var target := Vector3(0,0,4)
	wind(1,north,target)
	check(boss.lane.visible and boss.lane.scale.z >= boss.start.distance_to(boss.goal)+Boss.NOSE-.01,"full ram telegraph")
	check(resolve()==1 and boss.phase==Boss.Phase.RECOVER,"one impact stops ram")
	check(boss.position.distance_to(target) >= Boss.NOSE-.01 and target.distance_to(car.position)<.02,"brake before car")
	boss.hint = ""
	check(boss.damage_multiplier()==1.5,"heat independent of UI")
	car.position = boss.position
	step()
	check(boss.position.distance_to(car.position)>8.,"driver cannot park inside resting boss")
	wind(1,north,target)
	check(boss.damage_multiplier()==1.,"no bonus during windup")
	car.position.x = Boss.HALF_LANE+.5
	check(resolve()==0,"dodge outside locked lane")
	wind(3,north,target)
	step(1.)
	check(step(1.) and boss.position.distance_to(target)>=Boss.NOSE-.01,"large step cannot tunnel")
	check(boss.damage_multiplier()==1.,"between dashes")
	wind(1,north,target)
	boss.push_away(target)
	check(boss.phase==Boss.Phase.RECOVER and not boss.lane.visible and boss.damage_multiplier()==1.,"cancel before ram")
	wind(2,north,target)
	check(boss.landing.visible and boss.goal.distance_to(target)<Boss.SPLASH,"landing warning includes stationary car")
	check(resolve()==1 and boss.position.distance_to(car.position)>10.,"jump stops short of player")
	wind(2,north,target)
	car.position = boss.goal+Vector3.RIGHT*(Boss.SPLASH+.5)
	check(resolve()==0,"dodge outside landing circle")
	wind(2,north,target)
	car.position = boss.goal
	check(resolve()==1 and boss.position.distance_to(car.position)>8.,"clear driver at landing centre")
	# Interrupt above a bunker, then complete the arc without dealing damage.
	wind(2,Vector3(25,0,0),Vector3(25,0,58.25))
	step(1.31)
	step(.49)
	check(boss.position.y>7.9 and not Boss.fits(Vector3(25,0,boss.position.z)),"airborne over bunker")
	boss.change(3,false)
	check(boss.position.y>7.9 and not boss.landing.visible,"phase change does not drop boss")
	check(resolve()==0 and Boss.fits(boss.position) and boss.position.y==0.,"safe interrupted touchdown")
	for x: float in [-1,1]:
		for z: float in [-1,1]:
			var start := Vector3(25*x,0,0)
			var behind := Vector3(25*x,0,45*z)
			wind(1,start,behind)
			check(resolve()==0 and Boss.fits(boss.position) and absf(boss.position.z)<10.,"cover blocks ram")
			boss._prepare(behind,Vector3.ZERO)
			check(boss.start.distance_to(boss.goal)>5. and absf(boss.goal.x-boss.start.x)>4.,"turn away on next attack")
			wind(2,start,behind)
			var clear := true
			for i in 101:
				if not Boss.fits(Boss._arc(boss.start,boss.goal,i*.01)): clear = false
			check(clear and boss.goal.distance_to(boss.start)<=56.,"jump respects cover and range")
	boss.free()
	yard.free()
	car.free()
	print("DIRECTOR_MOTION checks=",checks," failed=",failures)
	quit(int(failures>0))
