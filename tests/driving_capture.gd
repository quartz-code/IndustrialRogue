extends "res://tests/arsenal_capture.gd"

func frame(label:String) -> void:
	game.drive(1./60,0,0,false)
	game.combat(1./60)
	await shot(label)

func capture() -> void:
	root.size=Vector2i(1280,720)
	var p:=game.profile
	p.path="user://driving.save"
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	p.credits=700
	p.set_style(1,game.Livery.preset(5))
	for id in [17,18,18,20]: p.buy(id)
	game.refresh()
	clear(40)
	for pair in [[19,40],[22,43],[20,41],[20,42]]:
		rack(pair[0])
		step(pair[1])
	game.board()
	game.launch()
	var r:=game.run
	r.spawn_delay=100.
	for j in 6:
		r.spawn(game.actor)
		r.bots.back().position=Vector3((j%3-1)*4.,0,4-4*int(j/3))
		r.bots.back()._animate(.016,5.)
	game.hud.fade=0
	for tween in get_processed_tweens(): tween.custom_step(.3)
	await frame("01_follow")
	for j in 45: game.drive(1./60,1,0,false)
	r.guns.look=Vector2(1.57,-.16)
	await frame("02_side")
	r.guns.look=Vector2(-2.51,-.22)
	await frame("03_armed")
	r.guns.look=Vector2(0,-.19)
	game.drive(.016,0,0,false)
	for i in 45: r.guns.step(.016,r,game.actor)
	r.guns.trigger=1
	r.guns.step(.016,r,game.actor)
	await frame("04_aim")
	game.weapon_key(KEY_V)
	await frame("05_cockpit")
	game.weapon_key(KEY_V)
	for i in r.bots.size():
		r.bots[i].position=game.actor.position+Vector3((i%3-1)*1.5,0,-1.9 if i<3 else 1.8)
	r.guns.look=Vector2(.86,-.76)
	await frame("06_contact")
	for j in 50: game.drive(1./60,1,.48,false)
	for j in 9: game.drive(1./60,0,1,true)
	r.guns.look=Vector2(-.76,-.28)
	await frame("08_slide")
	game.sound.garage()
	await create_timer(.6).timeout
	game.queue_free()
	await create_timer(.4).timeout
	print("CAPTURE OK")
	quit()
