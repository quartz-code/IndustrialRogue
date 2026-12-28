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

func exercise() -> void:
	var art := Boss.Art.new()
	var yard := Boss.Court.new()
	root.add_child(yard)
	yard.build(art)
	root.add_child(boss)
	boss.deploy(art)
	root.add_child(car)
	art.collider(car,Vector3(2.64,1.6,4.04)).position.y = .8
	await physics_frame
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
