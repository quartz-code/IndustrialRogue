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
	if not OS.get_environment("XDG_DATA_HOME").begins_with(shared.get_base_dir()+"/") or FileAccess.file_exists("user://profile.save"):
		check(false,"requires fresh isolated XDG")
		return
	root.add_child(app)
	app.port=int(args[3])
	app.nickname=["Гром","Тайга","Маяк","Ток"][rank]
	app.capacity=count
	var p:=App.Game.Profile.new()
	p.credits=700+rank
	check(p.set_style(1,App.Game.Livery.preset([5,3,1,4][rank])),"paint")
	if rank%2:
		check(p.fit(0,0) and p.buy(3) and p.save(),"turbo and armor")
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
	if rank==0: battle.start()
	await wait_for(func(): return battle.phase==P.COUNTDOWN,"countdown")
	check(battle.own.run.seconds==180 and battle.crew.size()==count,"loaded")
	await wait_for(func(): return battle.phase==P.COMBAT,"combat")
	battle.override_keys=1
	await create_timer(.8).timeout
	check(battle.own.distance>1,"moved")
	await barrier("drive")
	battle.override_keys=16
	battle.key_pressed(KEY_Q)
	battle.key_pressed(KEY_F)
	await wait_for(func(): return battle.own.run.reloads[1]>0 and battle.own.run.safe_drive>0,"abilities")
	await wait_for(func(): return battle.field.spawned>0 if rank==0 else battle.replicas.bots.size()>0,"enemy replicated")
	await barrier("bots")
	for d:Match.Driver in battle.crew.values():
		check(d.body.position.z<19 and d.run.systems.spec.hull==battle.crew[1].run.max_hp+(25 if d.slot%2 else 0),"remote pose and engineering")
		check(d.paint==App.Game.Livery.preset([5,3,1,4][d.slot]),"individual livery")
	check(rank==0 or battle.ack>0,"input ack")
	check(battle.own.run.seconds<180 and battle.own.run.seconds>169,"host clock")
	await barrier("drive_done")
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
		await wait_for(func(): return r.pending==0,"automatic choice")
		check(t-r.seconds>7 and r.ranks.max()==1,"combat continues")
	await barrier("upgrades")
	var victim:=driver(count-1)
	if rank==0:
		for d:Match.Driver in battle.crew.values():
			d.body.position=Vector3(-2+4*(d.slot%2),0,18-5*int(d.slot/2))
			d.drive.reset(d.body)
		victim.body.position=Vector3(2,0,18)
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
	battle.override_keys=16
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
	if rank==0 and count==4: battle.field.seconds=2.
	if count==2:
		Engine.time_scale=4.
		Engine.physics_ticks_per_second=240
		Engine.max_physics_steps_per_frame=32
	# Drive the surviving car around the perimeter and choose offensive upgrades.
	var next_corner:=0
	var corners:=[Vector3(-30,0,-30),Vector3(30,0,-30),Vector3(30,0,30),Vector3(-30,0,30)]
	var limit:=Time.get_ticks_msec()+120000
	while battle.phase==P.COMBAT and Time.get_ticks_msec()<limit:
		if rank==0:
			var body:=battle.own.body
			var v:Vector3=corners[next_corner]-body.position
			if v.length()<7: next_corner=(next_corner+1)%4
			var a:=angle_difference(body.rotation.y,atan2(-v.x,-v.z))
			battle.override_keys=(1 if absf(a)<.75 else 16)|(4 if a>.08 else (8 if a<-.08 else 0))
			if r.hp<50 and r.reloads[0]<=0: battle.key_pressed(KEY_Q)
			if r.threat_range<4 and r.reloads[1]<=0: battle.key_pressed(KEY_F)
			if r.offers.size()==3:
				var chosen:=0
				for option in [0,1,4,3]:
					if r.offers.has(option):
						chosen=r.offers.find(option)
						break
				battle.request(chosen,r.generation)
		await process_frame
	Engine.time_scale=1.
	Engine.physics_ticks_per_second=60
	check(battle.phase==P.RESULTS and battle.summary.win,"victory")
	if count==2: check(battle.summary.time>=179.99,"180 seconds")
	var p1=app.game.profile
	var credits:int=p1.credits
	check(p1.outings==1 and p1.blueprint and credits>before and battle.saved,"rewards")
	battle.save_result()
	battle.result(battle.uid,battle.summary)
	check(p1.credits==credits and p1.outings==1,"exactly once")
	var enet=net.peer.host
	print("METRICS ",rank," players=",count," tx=",enet.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)," rx=",enet.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)," frames=",battle.snapshot_count," nodes=",get_node_count()," memory=",OS.get_static_memory_usage())
	if rank==0:
		print("HOST peak=",battle.sim.peak," payload=",battle.max_payload," units=",battle.replicas.peak_bytes," step_us=",battle.sim.clock_us/maxi(1,battle.sim.steps)," kills=",battle.sim.kills," earned=",credits-before)
	await barrier("result")
	if rank==0:
		await wait_for(battle.can_return,"receipts")
		battle.leave_results()
	await wait_for(func(): return battle.phase==P.WORKSHOP,"home")
	check(not app.game.run and battle.crew.is_empty() and not net.members[net.local_id].ready,"clean")
	await barrier("back")
	await again("second")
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
		await app.leave()
	else: await wait_for(func(): return app.page=="home","host exit in combat")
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
