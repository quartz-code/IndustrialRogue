extends SceneTree

const Yard=preload("res://models/scrapyard.gd")
const Run=preload("res://run.gd")
const Game=preload("res://main.gd")
const Driver=preload("res://net/driver.gd")
const Art=preload("res://art.gd")
var failures:=0

func _initialize() -> void:
	test.call_deferred()

func check(ok:bool,msg:String) -> void:
	if not ok:
		failures+=1
		push_error(msg)
	else: print("OK: ",msg)

func frame_capture(file:String) -> void:
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	check(img!=null and img.save_png(file)==OK,file)

func reachable(start:Vector2,radius:float) -> Dictionary:
	var pending:Array[Vector2]=[start]
	var reached:={start:true}
	while not pending.is_empty():
		var cell:Vector2=pending.pop_back()
		for step:Vector2 in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
			var next:=cell+step
			if reached.has(next): continue
			if maxf(absf(next.x),absf(next.y))<=Yard.EDGE and Yard.clear(next,radius):
				reached[next]=true
				pending.append(next)
	return reached

func check_access(game:Game) -> void:
	var start:=game.actor.position
	var reached:=reachable(Vector2(start.x,start.z).round(),game.profile.chassis.body_radius)
	var points:Array[Vector3]=[start]
	for portal:Vector2 in Yard.PORTALS:
		points.append(Yard.on_ground(Vector3(portal.x,0,portal.y)))
	for prize:Node3D in game.run.cases+[game.run.plan]:
		points.append(prize.position)
	for slot in Driver.Spec.BAYS.size():
		var driver:=Driver.new()
		driver.setup(game.world,slot+1,{slot=slot,nick="Тест",car=Driver.Spec.snapshot(game.profile)},false)
		points.append(driver.body.position)
		driver.body.free()
		driver.run.free()
	for route:Array in Yard.ROUTES:
		for i in range(1,route.size()):
			var a:Vector2=route[i-1]
			var b:Vector2=route[i]
			for block:Vector4 in Yard.BLOCKS:
				var r:=Yard.footprint(block,1.65)
				var box:=AABB(Vector3(r.position.x,-1,r.position.y),Vector3(r.size.x,2,r.size.y))
				if Yard.crossing(box,a,b)!=null:
					check(false,"road %s to %s too close to %s"%[a,b,block])
					return
			var steps:=maxi(1,ceili(a.distance_to(b)))
			for j in steps+1:
				var sample:=a.lerp(b,float(j)/steps)
				points.append(Yard.on_ground(Vector3(sample.x,0,sample.y)))
	var space:=game.world.get_world_3d().direct_space_state
	for p in points:
		if not reached.has(Vector2(p.x,p.z).round()) or game.actor.test_move(Transform3D(Basis.IDENTITY,p),Vector3.ZERO,null,.001,true):
			check(false,"vehicle cannot reach %s"%p)
			return
		var hit:=space.intersect_ray(PhysicsRayQueryParameters3D.create(p+Vector3.UP,p+Vector3.DOWN,4))
		if hit.is_empty() or absf(hit.position.y-p.y)>.035:
			check(false,"missing or displaced ground at %s"%p)
			return
	check(true,"vehicle reaches portals, rewards, co-op starts and roads on solid ground")

func check_rail_detour(game:Game) -> void:
	var crawler:=Run.Bot.new()
	game.world.add_child(crawler)
	crawler.yard=true
	crawler.setup(game.art,true,30,3)
	crawler.position=Yard.on_ground(Vector3(26,0,-52))
	crawler.rotation.y=-PI/2
	var target:=Yard.on_ground(Vector3(1,0,-52))
	for i in 800:
		crawler.advance(1./30.,target,Vector3.ZERO,.6)
		if crawler.position.distance_to(target)<4.2: break
	check(crawler.position.distance_to(target)<4.2,"crawler clears the turn between wagon and loader")
	crawler.free()

func test() -> void:
	var game:Game=load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.set_physics_process(false)
	game.board()
	game.launch()
	game.set_physics_process(false)
	await physics_frame
	check(game.run.yard and game.world.has_meta("scrapyard"),"solo route enters scrapyard")
	check(Yard.height(-23,-10)>3.4 and Yard.height(0,-2)<-.5,"ridge and basin")
	check(Yard.clear(Vector2(0,20),2.) and not Yard.clear(Vector2(-13,-3)),"entry clear, scrap blocks")
	for item:Vector2 in Yard.PORTALS:
		check(Yard.clear(item,1.3),"open robot entry %s"%item)
	check_access(game)
	check_rail_detour(game)
	var actor:=game.actor
	actor.position=Yard.on_ground(Vector3(21,0,31))
	actor.rotation=Vector3.ZERO
	game.handling.reset(actor)
	var min_y:=actor.position.y
	var max_y:=min_y
	for i in 95:
		game.drive(1./60.,1.,0.,false)
		min_y=minf(min_y,actor.position.y)
		max_y=maxf(max_y,actor.position.y)
	check(max_y-min_y>.65 and is_equal_approx(actor.position.y,Yard.height(actor.position.x,actor.position.z)),"vehicle follows a driveable rise")
	actor.position=Yard.on_ground(Vector3(-13,0,11))
	actor.rotation=Vector3.ZERO
	game.handling.reset(actor)
	for i in 105: game.drive(1./60.,1.,0.,false)
	check(actor.position.z>4. and actor.position.z<9.,"solid scrap stops vehicle")
	var ray:=PhysicsRayQueryParameters3D.create(Vector3(22,9,-14),Vector3(22,-4,-14),4)
	var hit:=game.world.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y-Yard.height(22,-14))<.035,"visible mesh, sight-lines and sampled height agree")
	game.run.spawn(actor)
	var spawned:Run.Bot=game.run.bots.back()
	check(Yard.clear(Vector2(spawned.position.x,spawned.position.z)) and is_equal_approx(spawned.position.y,Yard.height(spawned.position.x,spawned.position.z)),"bot appears on surface in a valid entry")
	var bot:=Run.Bot.new()
	game.run.add_child(bot)
	bot.yard=true
	bot.setup(game.art,true,30,3)
	bot.position=Yard.on_ground(Vector3(-13,0,11))
	bot.rotation.y=PI
	var target:=Yard.on_ground(Vector3(-13,0,-12))
	var min_gap:=INF
	for i in 1100:
		bot.advance(1./60.,target,Vector3.ZERO,.6)
		min_gap=minf(min_gap,bot.position.distance_to(target))
		if not Yard.clear(Vector2(bot.position.x,bot.position.z),.9):
			check(false,"bot entered scrap footprint")
			break
	check(min_gap<4.2,"crawler rounds a central obstruction")
	var replicas:=preload("res://net/replicas.gd")
	for sample:Vector3 in [Vector3(-59.127,0,58.991),Vector3(57.34,0,-59.27)]:
		check(replicas.unpack(replicas.point(sample)).distance_to(sample)<.009,"network coordinates beyond the old perimeter")
	check(Yard.height(48,-4)>5.4 and Yard.height(-47,0)<-2.1,"ridge and settling basin are distinct routes")
	actor.position=Yard.on_ground(Vector3(0,0,-26))
	actor.rotation=Vector3.ZERO
	game.handling.reset(actor)
	for i in 156: game.drive(1./60.,1.,0.,false)
	check(actor.position.z< -54. and actor.position.z> -62.,"drive through loader into the rail yard")
	bot.queue_free()
	if "--capture-yard" in OS.get_cmdline_user_args():
		var out:=OS.get_environment("IR_SHOTS")
		var cam:=Camera3D.new()
		game.world.add_child(cam)
		cam.current=true
		cam.fov=65.
		game.hud.hide()
		cam.position=Vector3(30,46,46)
		cam.look_at(Vector3(-1,0,-3))
		await frame_capture(out+"/01-overview.png")
		actor.position=Yard.on_ground(Vector3(1,0,12))
		cam.position=actor.position+Vector3(0,4.0,7)
		cam.look_at(actor.position+Vector3(0,.8,-5))
		await frame_capture(out+"/02-service-road.png")
		actor.position=Yard.on_ground(Vector3(22,0,-8))
		actor.rotation.y=2.24
		cam.position=actor.position+Vector3(5,3.8,-5)
		cam.look_at(actor.position+Vector3(-6,0,5))
		await frame_capture(out+"/03-ridge.png")
	game.sound.garage()
	await create_timer(.5).timeout
	game.queue_free()
	await create_timer(.25).timeout
	quit(1 if failures else 0)
