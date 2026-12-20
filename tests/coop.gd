extends SceneTree
const App=preload("res://launch.gd")
const Match=preload("res://net/sortie.gd")
const P=Match.Phase
var app:=App.new()
var net
var battle:Match
var rank:int
var count:int
var shared:String
var shots:=""
var failed:=false

func _initialize() -> void:
	run.call_deferred()

func check(ok:bool,title:String) -> void:
	if not ok:
		failed=true
		push_error("%d %s"%[rank,title])
		quit(1)
	else: print("OK ",rank," ",title)

func wait_for(predicate:Callable,title:String,limit:=30.) -> void:
	var deadline:=Time.get_ticks_msec()+int(limit*1000)
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await process_frame
	check(predicate.call(),title)

func flag(label:String) -> void:
	var file:=FileAccess.open(shared+"/"+label+str(rank),FileAccess.WRITE)
	file.store_string("1")
	file.close()

func marked(label:String,i:int) -> bool:
	return FileAccess.file_exists(shared+"/"+label+str(i))

func barrier(label:String) -> void:
	flag(label)
	await wait_for(func():
		for i in count:
			if not marked(label,i): return false
		return true,label,60.)

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	shared=args[0]
	rank=int(args[1])
	count=int(args[2])
	shots=args[5] if args.size()>5 else ""
	if not shared.begins_with(ProjectSettings.globalize_path("res://.local-test/enet.")) or not OS.get_environment("XDG_DATA_HOME").begins_with(shared.get_base_dir()+"/") or FileAccess.file_exists("user://profile.save"):
		check(false,"requires fresh isolated XDG")
		return
	if shots and rank<2:
		root.size=Vector2i(1920,1080) if rank==1 and count==4 else Vector2i(1280,720)
	root.add_child(app)
	app.port=int(args[3])
	if args[4]=="locked":
		app.begin(false)
		await wait_for(func(): return app.message==App.Session.ERRORS[7],"late join denied")
		await finish()
		return
	app.nickname=["Гром","Тайга","Маяк","Ток"][rank]
	app.capacity=count
	var p:=App.Game.Profile.new()
	p.credits=700+rank
	check(p.set_style(1,App.Game.Livery.preset([5,3,1,4][rank])),"paint")
	if rank%2:
		check(p.fit(0,0) and p.buy(3) and p.save(),"turbo and armor")
	if count==4 or shots: equip(p)
	else:
		check(p.buy(20),"PT controller")
		p.held=p.shelves()[22][0]
		check(p.commit_mount(43,p.held,false),"PT mount")
		p.automatic[p.at(40)]=true
		check(p.save(),"PT automation selected")
	var before:=p.credits
	app.begin(rank==0)
	await wait_for(func(): return app.game!=null,"joined")
	net=app.net
	battle=net.sortie
	flag("joined")
	await wait_for(func(): return net.members.size()==count,"crew")
	app.game.cooperative.ready_click()
	await wait_for(app.game.cooperative.all_ready,"ready")
	await barrier("ready")
	if shots:
		await visuals()
		return
	if count==4:
		if rank==1: app.game.mode=app.game.Mode.PAUSE
		await barrier("not_loading")
		if rank==0: battle.start()
		await wait_for(func(): return battle.phase==P.WORKSHOP and not net.members[net.local_id].ready,"load refused")
		if rank==1: app.game.mode=app.game.Mode.LOBBY
		await create_timer(.4).timeout
		await barrier("recovered")
		app.game.cooperative.ready_click()
		await wait_for(app.game.cooperative.all_ready,"ready again")
		await barrier("retry")
	if rank==0: battle.start()
	await wait_for(func(): return battle.phase==P.COUNTDOWN,"countdown")
	check(battle.own.run.seconds==0 and battle.crew.size()==count,"loaded")
	if count==4:
		for d:Match.Driver in battle.crew.values():
			check(d.run.guns.stations[0].code==[21,19,18,19][d.slot] and d.run.guns.stations[0].auto==(d.slot in [0,1]),"gun sync")
	if rank==0:
		for d:Match.Driver in battle.crew.values(): d.run.attack_delay=2.
	await wait_for(func(): return battle.phase==P.COMBAT,"combat")
	flag("combat")
	if rank==1:
		battle.key_pressed(KEY_V)
		check(not app.game.view.outside,"independent cockpit")
	battle.override_keys=1
	await create_timer(.8).timeout
	check(battle.own.distance>1,"moved")
	await barrier("drive")
	if rank==1:
		check(not app.game.camera.get_cull_mask_value(2),"cockpit layer")
		battle.key_pressed(KEY_V)
		check(app.game.view.outside,"chase restored")
	battle.override_keys=16 | (192 if count==4 else 0)
	battle.key_pressed(KEY_Q)
	battle.key_pressed(KEY_F)
	await wait_for(func(): return battle.own.run.reloads[1]>0 and battle.own.run.safe_drive>0,"abilities")
	await wait_for(func(): return battle.field.spawned>0 if rank==0 else battle.replicas.bots.size()>0,"enemy replicated")
	await barrier("bots")
	for d:Match.Driver in battle.crew.values():
		check(d.body.position.z<19 and d.run.systems.spec.hull==battle.crew[1].run.max_hp+(25 if d.slot%2 else 0),"remote pose and engineering")
		check(d.paint==App.Game.Livery.preset([5,3,1,4][d.slot]),"individual livery")
	check(rank==0 or battle.ack>0,"input ack")
	check(battle.own.run.seconds>0 and battle.own.run.seconds<11,"host clock")
	await barrier("drive_done")
	if count==4:
		if rank==1: battle.key_pressed(KEY_R)
		await wait_for(func(): return not driver(1).run.guns.stations[0].auto,"manual mode sync")
		await barrier("manual")
		if rank==1: battle.key_pressed(KEY_R)
		await wait_for(func(): return driver(1).run.guns.stations[0].auto,"auto mode sync")
		await barrier("auto")
	if rank==0:
		var sim:=battle.sim
		await wait_for(func(): return sim.kills>0 and sim.field.drops.size()>0,"kill and gear")
		var gear=sim.field.drops[0]
		gear.position=battle.own.body.position+Vector3.UP*.58
		var xp:=sim.field.xp
		sim.loot(.01,sim.active())
		check(sim.field.xp==xp+1 and not sim.field.drops.has(gear),"single pickup")
		sim.field.plan.position=battle.own.body.position
		sim.loot(.01,sim.active())
		check(sim.field.found,"scanner plan")
		battle.own.run.safe=25.
		sim.gain(sim.field.need-sim.field.xp)
	await wait_for(func(): return battle.own.picking>0 and battle.own.run.offers.size()==3,"private offer")
	var r:=battle.own.run
	check(r.level==2,"shared level")
	var token:=r.generation
	battle.request(0,token+1)
	await create_timer(.3).timeout
	check(r.generation==token and r.pending==1,"invalid card refused")
	battle.key_pressed(KEY_R)
	await wait_for(func(): return r.generation>token and r.rerolls==0,"reroll")
	await barrier("rerolls")
	var t:=r.seconds
	if rank!=count-1:
		var card:int=r.offers[rank%3]
		battle.request(rank%3,r.generation)
		await wait_for(func(): return r.ranks[card]==1,"personal choice")
	else:
		var pos:=battle.own.body.position
		var heat:=r.systems.temperature
		await create_timer(.8).timeout
		check(battle.drafting and t==r.seconds and r.pending==1 and pos==battle.own.body.position and heat==r.systems.temperature,"all frozen until last pick")
		battle.request(0,r.generation)
	await wait_for(func(): return not battle.drafting and r.pending==0,"team resumes")
	await barrier("upgrades")
	if rank==0: battle.key_pressed(KEY_F)
	if count==4 and rank==0:
		for d:Match.Driver in battle.crew.values():
			print("WEAPONS ",d.slot," shots=",d.run.guns.shots," damage=",d.run.guns.damage)
			check(d.run.guns.shots>0,"confirmed fire")
	var victim:=driver(count-1)
	if rank==0:
		for d:Match.Driver in battle.crew.values():
			d.body.position=Vector3(-2+4*(d.slot%2),0,18-5*int(d.slot/2))
			d.drive.reset(d.body)
		victim.body.position=Vector3(2,0,18)
		# Isolate the staged rescue assertions from a cluster left by the preceding wave.
		var rescue_site:=victim.body.position
		for bot in battle.field.bots.duplicate():
			if bot.position.distance_to(rescue_site)>14.: continue
			battle.field.bots.erase(bot)
			bot.queue_free()
		battle.field.spawn_delay=8.
		battle.sim.disable(victim)
	await wait_for(func(): return victim.down>0,"disabled")
	if rank==0:
		battle.override_keys=32
		await wait_for(func(): return victim.progress>.4,"rescuing")
		battle.override_keys=0
		await wait_for(func(): return victim.progress==0,"release cancels")
		battle.override_keys=32
	await wait_for(func(): return victim.active() and victim.run.safe>2,"revive")
	check(victim.run.hp==ceili(victim.run.max_hp*.35),"35 percent")
	battle.override_keys=16 | (192 if count==4 else 0)
	await barrier("rescued")
	if rank==0:
		check(battle.sim.rescues==1,"one rescue")
		battle.sim.disable(victim)
		victim.down=.55
	await wait_for(func(): return not victim.active() and victim.down<=0,"out")
	if rank==count-1:
		var old:=battle.watching
		battle.key_pressed(KEY_TAB)
		check(old!=0 and (count==2 or old!=battle.watching),"spectator")
	await barrier("spectate")
	if rank==0:
		battle.own.run.safe=0.
		if count==4: battle.field.seconds=179.
	if count==2:
		Engine.time_scale=4.
		Engine.physics_ticks_per_second=240
		Engine.max_physics_steps_per_frame=32
	# Drive the surviving car around the perimeter and choose repair or offensive upgrades.
	var limit:=Time.get_ticks_msec()+120000
	var reversing_until:=-1.
	var next_probe:=0.
	var previous:=battle.own.body.position
	var route:=[Vector3(0,0,-23),Vector3(25,0,-24),Vector3(25,0,25),Vector3(-24,0,25),Vector3(-25,0,-22)]
	var waypoint:=0
	while is_instance_valid(battle) and battle.phase==P.COMBAT and Time.get_ticks_msec()<limit:
		if rank==0 and r.seconds>181 and not battle.drafting:
			battle.key_pressed(KEY_ESCAPE)
			battle.evacuate()
			break
		if rank==0:
			var body:=battle.own.body
			# Follow the open lanes from smoke.gd with keyboard steering.
			if body.position.distance_to(route[waypoint])<11.:
				waypoint=(waypoint+1)%route.size()
			var local:=body.to_local(route[waypoint])
			var angle:=atan2(-local.x,-local.z)
			var command:=1|(4 if angle>.11 else (8 if angle<-.11 else 0))
			var imminent:=false
			for enemy in battle.field.bots:
				if enemy.phase not in [2,1] or (enemy.phase==1 and enemy.remaining>.2): continue
				var offset:=enemy.to_local(body.position)
				if absf(offset.x)<3.5 and offset.z>0 and offset.z<10.:
					imminent=true
					break
			# Recover from a blocked bumper. Steering alone cannot turn a stopped car.
			if r.seconds>=next_probe and r.offers.is_empty():
				if previous.distance_to(body.position)<1.5 and r.seconds>reversing_until+1.:
					reversing_until=r.seconds+.85
				previous=body.position
				next_probe=r.seconds+.65
			battle.override_keys=6 if r.seconds<reversing_until else command
			if imminent and r.reloads[0]<=0 and r.reloads[1]>0: battle.key_pressed(KEY_Q)
			if imminent and r.safe_drive<=0 and r.reloads[1]<=0: battle.key_pressed(KEY_F)
			if r.offers.size()==3:
				var chosen:=0
				for option in [6,0,1,3,7,5,4]:
					if r.offers.has(option):
						chosen=r.offers.find(option)
						break
				battle.request(chosen,r.generation)
		await process_frame
	Engine.time_scale=1.
	Engine.physics_ticks_per_second=60
	if not is_instance_valid(battle):
		check(false,"session lost during endurance test")
		await finish()
		return
	check(battle.phase==P.RESULTS and battle.summary.win,"evacuation")
	if count==2: check(battle.summary.time>181,"endless clock")
	var p1=app.game.profile
	var credits:int=p1.credits
	check(p1.outings==1 and p1.blueprint and credits>before and battle.saved,"rewards")
	battle.save_result()
	battle.result(battle.uid,battle.summary)
	check(p1.credits==credits and p1.outings==1,"exactly once")
	var enet=net.peer.host
	print("METRICS ",rank," players=",count," tx=",enet.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)," rx=",enet.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)," frames=",battle.snapshot_count," nodes=",get_node_count()," memory=",OS.get_static_memory_usage())
	if rank==0:
		print("EFFECTS peak=",app.game.fx.peak_effects," rocket peaks=",battle.crew.values().map(func(d): return d.run.guns.peak_rockets))
		print("HOST peak=",battle.sim.peak," payload=",battle.max_payload," units=",battle.replicas.peak_bytes," step_us=",battle.sim.clock_us/maxi(1,battle.sim.steps)," kills=",battle.sim.kills," earned=",credits-before)
	await barrier("result")
	if rank==0:
		await wait_for(battle.can_return,"receipts")
		battle.leave_results()
	await wait_for(func(): return battle.phase==P.WORKSHOP,"home")
	check(not app.game.run and battle.crew.is_empty() and not net.members[net.local_id].ready,"clean")
	await barrier("back")
	await again("second")
	var outer:=preload("res://models/scrapyard.gd").on_ground(Vector3(48.5,0,-51.5))
	if rank==0:
		battle.own.body.position=outer
		battle.own.drive.reset(battle.own.body)
	await wait_for(func(): return driver(0).body.position.distance_to(outer)<.5,"outer-sector pose sync")
	await barrier("outer synced")
	# The second sortie remains a defeat. Observe one complete host attack first.
	var origin:=driver(0).body.position
	var initial:=driver(0).run.hp
	if rank==0:
		battle.own.run.attack_delay=3.
		battle.field.spawn(battle.own.body)
		var attacker=battle.field.bots.back()
		attacker.position=preload("res://models/scrapyard.gd").on_ground(outer-Vector3.BACK*6.3)
	var phases:=0
	var deadline:=Time.get_ticks_msec()+4000
	while Time.get_ticks_msec()<deadline and phases!=14:
		for enemy in (battle.field.bots if rank==0 else battle.replicas.bots.values()):
			if enemy.position.distance_to(origin)<10. and enemy.phase!=0:
				phases|=1<<enemy.phase
				if enemy.phase==1 and enemy.basis.z.z<=.96: check(false,"windup bearing")
		await process_frame
	check(phases==14,"remote windup strike recovery")
	await wait_for(func(): return driver(0).run.hp<initial,"confirmed enemy hit")
	await barrier("attack replicated")
	if rank==0: battle.field.seconds=119.99
	await wait_for(func():
		for enemy in (battle.field.bots if rank==0 else battle.replicas.bots.values()):
			if enemy is App.Game.Run.Thistle and enemy.crew==count and enemy.hp>255: return true
		return false,"boss with scaled hull replicated")
	await barrier("boss replicated")
	if rank==0:
		for d:Match.Driver in battle.crew.values(): battle.sim.disable(d)
	await wait_for(func(): return battle.phase==P.RESULTS,"defeat")
	check(not battle.summary.win and p1.outings==2,"two runs")
	await barrier("loss")
	if rank==0:
		await wait_for(battle.can_return,"all saved")
		battle.leave_results()
	await wait_for(func(): return battle.phase==P.WORKSHOP,"home again")
	var restored:=App.Game.Profile.new()
	check(restored.restore() and restored.credits==p1.credits and restored.receipts.size()==2 and restored.outings==2,"restore")
	await barrier("restored")
	await again("third")
	if rank==count-1:
		await app.leave()
		check(app.page=="home","depart in combat")
	elif rank==0:
		await wait_for(func(): return net.members.size()==count-1 and battle.sim.connected==count-1,"rescale")
		check(battle.phase==P.COMBAT and driver(count-1).left,"continue")
		if count==4:
			flag("stop")
			await create_timer(30).timeout
			check(false,"expected host termination")
			return
		await app.leave()
	else:
		await wait_for(func(): return app.page=="home","host exit in combat")
		check(app.message==App.Session.ERRORS[4],"abrupt host lost")
	check(restored.restore() and restored.outings==2,"no partial result")
	await finish()

func again(label:String) -> void:
	app.game.cooperative.ready_click()
	await wait_for(app.game.cooperative.all_ready,label+" ready")
	await barrier(label)
	if rank==0: battle.start()
	await wait_for(func(): return battle.phase==P.COMBAT,label+" started")
	await barrier(label+" combat")

func driver(slot:int) -> Match.Driver:
	for d:Match.Driver in battle.crew.values():
		if d.slot==slot: return d
	return null

func finish() -> void:
	app.queue_free()
	await create_timer(.25).timeout
	print("NETWORK PASS ",rank)
	quit(1 if failed else 0)

func snap(label:String,who:=0) -> void:
	if rank==who:
		if is_instance_valid(battle.overlay): battle.overlay.queue_redraw()
		await process_frame
		await process_frame
		var began:=Time.get_ticks_msec()
		RenderingServer.force_draw()
		print("DRAW ms=",Time.get_ticks_msec()-began)
		var img:=root.get_texture().get_image()
		check(img.get_size()==root.size and img.save_png(shots.path_join(label+".png"))==OK,label)
		print("FRAME ",label," nodes=",get_node_count()," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	await barrier("snap"+label)

func camera(pos:Vector3,target:Vector3) -> void:
	var cam:Camera3D=app.game.camera
	cam.get_node("InstrumentBinnacle").hide()
	cam.set_cull_mask_value(2,true)
	cam.global_position=pos
	cam.look_at(target)

func visuals() -> void:
	var arsenal:=OS.get_environment("IR_ARSENAL")=="1"
	if count==2 and not arsenal: await snap("01_ready")
	if rank==0: battle.start()
	await wait_for(func(): return battle.phase==P.COUNTDOWN,"formation loaded")
	battle.set_physics_process(false)
	if count==2 and not arsenal:
		await snap("02_departure")
		await snap("03_countdown",1)
	battle.set_physics_process(true)
	if rank==0: battle.countdown=.25
	await wait_for(func(): return battle.phase==P.COMBAT,"live arena")
	await create_timer(.22).timeout
	if rank==0:
		battle.set_physics_process(false)
		for d:Match.Driver in battle.crew.values(): d.run.attack_delay=2.
		for i in 9: battle.field.spawn(battle.own.body)
		for i in battle.field.bots.size():
			var bot=battle.field.bots[i]
			bot.position=Vector3(-10+4*(i%5),0,1+6*int(i/5))
			bot._animate(.016,6.)
		battle.replicas.sync(battle)
		battle.broadcast()
	await barrier("formation")
	if arsenal:
		if OS.get_environment("IR_DRIVING")=="1":
			if rank==0:
				battle.own.run.guns.look=Vector2(-.37,-.2)
				app.game.view.update(.016,battle.own.body,app.game.camera,battle.own.run.guns)
			await snap("07_coop")
			if rank==0: await app.leave()
			else: await wait_for(func(): return app.page=="home","shoot closed")
			await finish()
			return
		if rank==0: camera(Vector3(-6,4,11) if count==2 else Vector3(-8,6,6),Vector3(0,1,18))
		await snap("23_pair" if count==2 else "24_four")
		if rank==1:
			battle.set_physics_process(false)
			camera(Vector3(6,4,9),Vector3(0,1,18))
		await snap("25_allies" if count==2 else "26_team_hd",1)
		if rank==0: await app.leave()
		else: await wait_for(func(): return app.page=="home","shoot closed")
		await finish()
		return
	if count==4:
		if rank==0: camera(Vector3(-8,8,27),Vector3(-1,0,15))
		await snap("05_four")
		if rank==1:
			battle.set_physics_process(false)
			camera(Vector3(7,4,8),Vector3(-1,1,18))
		await snap("06_liveries_hd",1)
		battle.set_physics_process(rank!=0)
		if rank==0: camera(Vector3(-2,4,25),Vector3(-1,1,6))
		await snap("07_wave")
	else:
		if rank==0: camera(Vector3(8,4,26),Vector3(-1,1,16))
		await snap("04_pair")
		if rank==0:
			var bot=battle.field.bots.back()
			bot.position=Vector3(0,0,12)
			bot.hp=20
			for d:Match.Driver in battle.crew.values(): d.run.strike(bot,d.body.position)
			battle.sim.kills+=1
			battle.sim.pool+=3./battle.sim.INTENSITY[count]
			battle.field.drops.back().set_meta("serial",1)
			battle.sim.drop_id=1
			battle.replicas.sync(battle)
			battle.visuals(.016)
			camera(Vector3(6,5,21),Vector3(0,1,14))
		await snap("08_strike")
		if rank==0:
			battle.act(1,3,0)
			battle.act(driver(1).id,4,0)
			battle.visuals(.06)
			camera(Vector3(4,5,24),Vector3(0,1,16))
		await snap("09_abilities")
		if rank==0:
			battle.own.run.hp=23
			battle.own.run.systems._thermal_step(88.)
			battle.sim.disable(driver(1))
			camera(Vector3(7,3,23),Vector3(-1,1,17))
			battle.sim.gain(battle.field.need)
			battle.broadcast()
		await create_timer(.35).timeout
		await snap("10_level")
		if rank==0:
			battle.sim.choose(battle.own,1,battle.own.run.generation)
			driver(1).body.position=Vector3(.4,0,16)
			battle.broadcast()
			battle.visuals(.016)
			camera(Vector3(7,3,23),Vector3(-1,1,17))
		await snap("12_damage")
		if rank==0:
			battle.own.command=32
			battle.own.stale=0.
			battle.sim.recover(2.2,[battle.own])
			battle.broadcast()
			battle.visuals(.016)
			camera(Vector3(5,3,23),Vector3(-1,1,17))
		await snap("13_rescue")
		if rank==0:
			battle.sim.recover(2.,[battle.own])
			battle.sim.gain(battle.field.need)
			battle.broadcast()
		await wait_for(func(): return battle.own.run.offers.size()==3,"private cards")
		await create_timer(.3).timeout
		await snap("11_cards",1)
		if rank==0:
			for d:Match.Driver in battle.crew.values(): battle.sim.choose(d,0,d.run.generation)
			battle.sim.disable(driver(1))
			driver(1).down=.01
			battle.sim.recover(.1,[battle.own])
			battle.broadcast()
		await wait_for(func(): return rank==0 or battle.watching!=0,"spectator")
		await snap("14_spectator",1)
	if rank==0:
		battle.set_physics_process(true)
		battle.finish(true)
	await wait_for(func(): return battle.phase==P.RESULTS,"won")
	if rank==0: await wait_for(battle.can_return,"all receipts")
	await barrier("show_summary")
	if count==4: await snap("17_results_hd",1)
	else: await snap("15_victory")
	if rank==0:
		await wait_for(battle.can_return,"all receipts")
		battle.leave_results()
	await wait_for(func(): return battle.phase==P.WORKSHOP,"returned")
	if count==2:
		app.game.cooperative.toggle()
		await snap("18_return")
		app.game.cooperative.toggle()
		await again("defeat")
		if rank==0:
			for d:Match.Driver in battle.crew.values(): battle.sim.disable(d)
		await wait_for(func(): return battle.phase==P.RESULTS,"lost")
		await snap("16_defeat",1)
	await barrier("close")
	if rank==0: await app.leave()
	else: await wait_for(func(): return app.page=="home","closed")
	await finish()

func equip(p) -> void:
	if rank==0 and count==2: return
	var build:Array=[[21,18,18],[19,20,20],[18,20,20],[19,18,18]][rank]
	if build[0]!=18:
		check(p.commit_mount(40,p.at(40),true),"remove PT")
		p.held=-1
	for i in 3:
		if p.at(40+i)>=0: continue
		var code:int=build[i]
		if not p.shelves().has(code): check(p.buy(code-2),"purchase")
		p.held=p.shelves()[code][0]
		check(p.commit_mount(40+i,p.held,false),"gun mounted")
	if rank in [0,1]:
		check(p.buy(20),"controller")
		p.held=p.shelves()[22][0]
		check(p.commit_mount(43,p.held,false),"controller mount")
		p.automatic[p.at(40)]=true
		check(p.save(),"default auto")
