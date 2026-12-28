extends SceneTree
const Regent = preload("res://director/regent.gd")
const DT := 1./60.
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

func spawn(at := Vector3.ZERO, copy := false) -> Regent:
	var boss := Regent.new()
	root.add_child(boss)
	boss.copy = copy
	boss.deploy(Regent.Art.new(),2,1)
	boss.position = at
	return boss

func simulate(boss: Regent, ticks: int) -> int:
	var hits := 0
	for i in ticks:
		if boss.advance(DT,car.position,Vector3.ZERO,0.,car): hits += 1
	return hits

func exercise() -> void:
	root.add_child(car)
	var boss := spawn()
	car.position = Vector3(0,0,22)
	simulate(boss,1)
	check(boss.shooting and boss.phase==boss.Phase.WINDUP and boss.lanes[1].visible and boss.sights[0].visible,"two guns prime")
	for i in 2:
		var tip := boss.rig.guns[i].to_global(boss.rig.TIP)
		check(tip.is_equal_approx(boss.to_global(boss.rig.muzzle(i))),"muzzle follows the rotating emitter")
		check((tip-car.position-Vector3.UP*tip.y).cross(boss.rig.line(i)).length()<.001,"lines cross at target")
	check(simulate(boss,90)==1,"one hit at the crossing")
	check(boss.rig.guns[0].position.z>boss.rig.sockets[0].z,"recoil")
	boss.hp = boss.hull/2
	simulate(boss,80)
	check(not boss.shooting and boss.warning.visible and boss.ram.speed>25.,"enraged follow-up")
	check(simulate(boss,100)==1 and boss.phase==boss.Phase.RECOVER,"one plough contact then rest")
	simulate(boss,115)
	check(boss.shooting and boss.phase==boss.Phase.WINDUP,"reverse far enough to alternate cannon and plough")
	boss.free()
	boss = spawn(Vector3.ZERO,true)
	check(boss.hull==260,"summon is lighter")
	car.position = Vector3(22,0,0)
	simulate(boss,1)
	car.position.z = 5.
	check(simulate(boss,101)==0,"dodge sideways after lock")
	check(boss.intersection(Vector3(8,4.4,0),Vector3(-8,4.4,0))!=Vector3.INF,"rotated crown")
	check(boss.intersection(Vector3(8,5.7,0),Vector3(-8,5.7,0))==Vector3.INF,"above the mask")
	boss.free()
	boss = spawn(Vector3(25,0,8))
	car.position = Vector3(25,0,17)
	simulate(boss,1)
	check(boss.lengths[0]<10. and boss.lengths[1]<10.,"both lines stop at cover")
	car.position.z = 38.
	check(simulate(boss,100)==0,"cover blocks damage")
	boss.free()
	boss = spawn()
	car.position = Vector3(0,0,22)
	simulate(boss,5)
	boss.push_away(car.position)
	check(simulate(boss,92)==0 and not boss.lanes[0].visible and not boss.sights[1].visible,"pulse cancels the telegraph")
	boss.free()
	car.free()
	print("REGENT checks=",checks," failed=",failures)
	quit(int(failures>0))
