extends "res://tests/arsenal.gd"

func exercise() -> void:
	var body:=CharacterBody3D.new()
	root.add_child(body)
	var h:=Game.Handling.new()
	var angles:=[]
	for hz in [30,60,120]:
		body.transform=Transform3D.IDENTITY
		h.reset(body)
		var dt:float=1./hz
		h.step(dt,body,0,1,false,16)
		check(h.steer>0 and h.steer<.3 and body.rotation.y==0,"parked")
		for i in hz: h.step(dt,body,1,.6,false,16)
		angles.append(body.rotation.y)
		check(body.rotation.y>0 and h.speed>14,"forward")
		var v:=h.speed
		h.step(dt,body,0,0,false,16)
		check(h.speed<v and h.speed>13,"coast")
		while h.speed>0: h.step(dt,body,-1,0,false,16)
		check(h.speed==0,"brake before reverse")
		var yaw:=body.rotation.y
		for i in hz/2: h.step(dt,body,-1,.6,false,16)
		check(h.speed<0 and body.rotation.y<yaw,"reverse yaw")
		h.step(dt,body,0,1,true,16)
		check(h.slide>0 and absf(h.speed)<5.2,"slide")
		for i in hz: h.step(dt,body,0,0,false,16)
		check(h.slide==0 and h.steer==0,"recover")
	check(angles.max()-angles.min()<.07,"frequency")
	var arc:=[]
	for factors in [[15.,1.],[12.,1.],[15.,1.32]]:
		body.transform=Transform3D.IDENTITY
		h.reset(body)
		for i in 45: h.step(.016,body,1,.45,false,16,factors[0],factors[1])
		arc.append(body.rotation.y)
	check(arc[1]<arc[0] and arc[0]<arc[2],"load and tyre response")
	var bot:=Run.Bot.new()
	root.add_child(bot)
	for i in 8:
		body.rotation.y=i*PI/4
		bot.position=body.to_global(Vector3(.5,0,-1.95))
		check(bot.separate(body) and body.to_local(bot.position).z< -2.6,"bumper")
	bot.free()
	body.free()
	var g:=Game.new()
	g.profile.path="user://driving.save"
	root.add_child(g)
	g.set_physics_process(false)
	await physics_frame
	g.board()
	g.launch()
	var count:=g.actor.get_child_count()
	g.view.distance=9.
	g.view.boom=9.
	for i in 8:
		g.drive(.016,0,0,false)
		var guns:=g.run.guns
		check((guns.boom>0)==g.view.outside and g.camera.get_node("InstrumentBinnacle").visible!=g.view.outside,"camera")
		var ray:=g.camera.project_ray_normal(root.get_visible_rect().get_center())
		var intended:Vector3=g.actor.basis*Basis.from_euler(Vector3(guns.look.y,guns.look.x,0))*Vector3.FORWARD
		check(ray.dot(intended)>.999 and g.actor.get_child_count()==count,"aim and unique body")
		g.weapon_key(KEY_V)
		var saved:=preload("res://driving_view.gd").new()
		check(saved.outside==g.view.outside and saved.distance==9.,"local preferences")
	g.actor.position.z=61.
	g.drive(.016,0,0,false)
	check(g.camera.global_position.z<62.,"camera wall")
	g.sound.garage()
	g.queue_free()
	await create_timer(.4).timeout
	print("DRIVING checks=",checks," failed=",failures)
	quit(int(failures>0))
