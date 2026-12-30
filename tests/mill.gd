extends "res://tests/foundry.gd"
## Sweep the real chassis along the outside bends and the factory's routes.
## Hold the walker still while testing power transitions on the factory clock.

func perimeter() -> void:
	var car := game.actor
	for x: float in [-1.,1.]:
		for z: float in [-1.,1.]:
			var normal := Vector3(x,0,z).normalized()
			var middle := Vector3(30.*x,0,46.*z)
			place(middle-normal*9.)
			var hit := car.move_and_collide(normal*13.)
			if not check(hit!=null,"corner %s blocks chassis"%middle): continue
			var contact := hit.get_position()
			check(hit.get_normal().dot(-normal)>.99 and absf(absf(contact.x)+absf(contact.z)-76.)<.08,"diagonal face at %s"%middle)
			check(car.move_and_collide(-normal*8.)==null,"reverse away from %s"%middle)
	for i in 2:
		var forward: Vector3 = Vector3.RIGHT*Plant.SIGNS[i]
		var line := Vector3(0,0,Plant.LANES[i])
		place(line-forward*34.)
		var target := line+forward*(Plant.EDGE+4.)
		check(car.move_and_collide(target-car.position)==null and car.position.distance_to(target)<.01,"clear drive into vat %d"%i)
		var pad: Vector3 = Plant.PADS[i]
		for direction: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			place(pad)
			check(car.move_and_collide(direction*10.)==null,"service circle %d exit %s"%[i,direction])

func turbine() -> void:
	var f := game.battle
	var shell := game.hall.shell
	place(Vector3(0,0,22))
	f.boss.stun = 40.
	step(30)
	var cruise := shell.rpm
	var heat := shell.heat
	check(cruise>0. and shell.rotor.rotation.z!=0.,"extractor runs on powered lines")
	f.boss.crash.emit(Vector3(0,0,Plant.LANES[1]),3.)
	step(54)
	var surge := shell.rpm
	check(surge>cruise and shell.heat>heat,"belt surge raises draft and heat")
	tap(KEY_F3)
	step(60)
	check(not f.shop.power and shell.rpm>0. and shell.rpm<surge,"outage lets rotor coast")
	var speed := shell.rpm
	var angle := shell.rotor.rotation.z
	tap(KEY_ESCAPE)
	step(60)
	check(shell.rpm==speed and shell.rotor.rotation.z==angle,"pause freezes coast and angle")
	tap(KEY_ESCAPE)
	step(240)
	check(is_zero_approx(shell.rpm) and is_zero_approx(shell.heat),"blackout stops the impeller")
	angle = shell.rotor.rotation.z
	place(Plant.PADS[1])
	step(588)
	check(f.plant.working and not f.shop.power and shell.rotor.rotation.z==angle,"rotor stays parked until repair completes")
	step(42)
	check(f.plant.restored() and f.shop.power and shell.rotor.rotation.z!=angle and shell.rpm>0. and shell.rpm<cruise,"repair ramps up the extractor")
	tap(KEY_F4)
	step(95)
	check(not f.plant.night and is_equal_approx(shell.rpm,cruise),"normal draft restored for final charge")

func exercise() -> void:
	seed(812)
	change_scene_to_file("res://director/workshop13.tscn")
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	tap(KEY_SPACE)
	perimeter()
	turbine()
	game.score.stop()
	game.foley.stop()
	unload_current_scene()
	game = null
	await create_timer(.55).timeout
	print("MILL checks=",checks," failed=",failures)
	quit(int(failures>0))
