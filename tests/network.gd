extends SceneTree
# Only timing barriers are shared on disk. All gameplay state travels via ENet.
const App=preload("res://launch.gd")
const Spec=preload("res://net/spec.gd")
const Game=preload("res://main.gd")
const NAMES:=["Север","Искра","Тайга","Кварц"]
const PAINT:=[5,3,7,4]
var app:=App.new()
var rank:int
var count:int
var shared:String
var shots:String
var scenario:String
var failed:=false
var started:=0
var game
var w
var n

func _initialize() -> void:
	call_deferred("run")

func check(ok:bool,label:String) -> void:
	if not ok:
		failed=true
		push_error("%d: %s"%[rank,label])
		quit(1)
	else: print("OK ",rank," ",label)

func wait_for(predicate:Callable,label:String,seconds:=30) -> void:
	if shots: seconds=180
	var deadline:=Time.get_ticks_msec()+seconds*1000
	while not predicate.call() and Time.get_ticks_msec()<deadline and not failed:
		await process_frame
	check(predicate.call(),label)

func flag(label:String) -> void:
	var f:=FileAccess.open(shared.path_join(label+str(rank)),FileAccess.WRITE)
	f.close()

func marked(label:String,i:int) -> bool:
	return FileAccess.file_exists(shared.path_join(label+str(i)))

func barrier(label:String) -> void:
	flag(label)
	await wait_for(func():
		for i in count:
			if not marked(label,i): return false
		return true,label,180 if shots else 35)

func each(rule:Callable) -> bool:
	return n.members.size()==count and n.members.values().all(rule)

func use(index:int) -> void:
	game.interact(index)
	if game.assembly.busy(): game.assembly.animation.custom_step(.8)
	if game.hood_busy: game.hood_motion.custom_step(.8)
	if game.lift.busy(): game.lift.motion.custom_step(.8)

func snap(label:String) -> void:
	await process_frame
	RenderingServer.force_draw()
	await process_frame
	RenderingServer.force_draw()
	if label=="10_four_host" and OS.has_environment("IR_BENCH"):
		preload("res://tests/frame_cost.gd").measure(self,label)
	var img:=root.get_texture().get_image()
	check(img.get_size()==root.size and img.save_png(shots.path_join(label+".png"))==OK,label)
	print("FRAME ",label," nodes=",get_node_count()," calls=",RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))

func aim(pos:Vector3,target:Vector3) -> void:
	game.actor.position=pos
	game.camera.look_at(target)
	game.focus()

func run() -> void:
	var args:=OS.get_cmdline_user_args()
	shared=args[0]
	rank=int(args[1])
	count=int(args[2])
	scenario=args[4]
	shots=args[5] if args.size()>5 else ""
	if shots and rank<2: root.size=Vector2i(1280,720)
	app.name="Launch"
	root.add_child(app)
	app.port=int(args[3])
	app.nickname=NAMES[rank%4]
	app.capacity=count
	if shots: app.timeout_ms=100000
	app.address="localhost" if rank==1 else "127.0.0.1"
	if scenario in ["invalid","abrupt"]:
		app.begin(false)
		await wait_for(func(): return app.game!=null,"probe joined")
		if scenario=="invalid":
			var forged:Dictionary=app.net.sent.duplicate(true)
			forged.owner=1
			app.net.submit(forged)
			await wait_for(func(): return app.message==App.Session.ERRORS[6],"reject owner field")
			await finish()
		else:
			flag("abrupt")
			await create_timer(30).timeout
			check(false,"abrupt client must be stopped")
		return
	if scenario!="play":
		if scenario=="wrong": app.protocol=399
		if scenario=="absent": app.timeout_ms=850
		app.begin(scenario=="busy")
		var error:int={"wrong":2,"full":1,"busy":3,"absent":0}[scenario]
		await wait_for(func(): return app.message==App.Session.ERRORS[error],scenario)
		await finish()
		return
	var p:=Game.Profile.new()
	check(not FileAccess.file_exists(p.path),"fresh isolated profile")
	p.credits=700+rank
	check(p.set_style(1,Game.Livery.preset(PAINT[rank])),"seed local style")
	if shots and count==2 and rank==0:
		await snap("01_main")
		app.show_page("network")
		await snap("02_network")
		app.show_page("create")
		await snap("03_create")
	if shots and count==2 and rank==1:
		app.show_page("join")
		await snap("04_join")
	app.begin(rank==0)
	await wait_for(func(): return app.game!=null,"joined",40)
	game=app.game
	n=app.net
	n.ended.connect(func(msg): print("SESSION ",msg))
	w=game.cooperative
	w.toggle()
	check(w.slot==rank and game.profile.credits==700+rank,"bay and private credits")
	if rank==0: use(7)
	flag("joined")
	if rank==0 and count==2 and not shots:
		await wait_for(func(): return n.rejected==1,"foreign request refused")
		await wait_for(func(): return marked("abrupt",4),"temporary client")
		await wait_for(func(): return n.members.size()==1,"abrupt client removed")
		check(game.profile.credits==700 and game.profile.current.style==Game.Livery.preset(5),"host profile intact")
		flag("clear")
	started=Time.get_ticks_msec()
	if rank==0:
		n.peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)
		n.peer.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)
	await wait_for(func(): return n.members.size()==count,"complete roster",100)
	await wait_for(func(): return n.members[1].car.hood,"late join open hood")
	for m in n.members.values():
		check(m.car.id==1 and m.car.style==Game.Livery.preset(PAINT[m.slot]),"same local IDs / independent schemes")
		if m.slot!=rank:
			var b=w.bays[m.slot]
			check(b.body!=null and b.config.style==m.car.style and b.config.mounted==m.car.mounted,"remote meshes")
			check(b.internals.size()==3 and b.internals[0].visible==m.car.hood,"engine bay visibility")
	await barrier("all")
	if rank==0: use(7)
	await wait_for(func(): return not n.members[1].car.hood,"close hood")
	if shots:
		await visuals()
		return
	await exercise()

func log_rtt(stage:String) -> void:
	for id in n.members:
		if id!=n.local_id and (id==1 or rank==0):
			var remote:ENetPacketPeer=n.peer.get_peer(id)
			if remote: print("RTT ",stage," peer=",id," ms=",remote.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))

func service_paths() -> void:
	var shape:CharacterBody3D=game.actor
	var route:=[Vector3(2.44,0,4.35),Vector3(2.6,0,-3.82),Vector3(-2.6,0,-3.82),
		Vector3(-2.6,0,3.8),Vector3(2.44,0,4.35)]
	for j in route.size()-1:
		var from:=Transform3D(Basis.IDENTITY,route[j])
		check(not shape.test_move(from,route[j+1]-route[j]),"walk around bay "+str(j))
	for x in [-2.6,2.6]:
		var origin:=Transform3D(Basis.IDENTITY,Vector3(x,0,-3.87))
		check(not shape.test_move(origin,Vector3(-3.98 if x<0 else 1.16,0,0)),"access shelf")
	for end in [Vector3(0,0,-2.62),Vector3(2.75,0,1),Vector3(-2.54,0,2)]:
		var target:=Vector3(0,1.44,-1.91) if end.x==0 else (Spec.Parts.shelf(0) if end.x<0 else Vector3(4.5,1.44,1))
		aim(end,target)
		check(game.target==(7 if end.x==0 else (0 if end.x<0 else 6)),"interactable "+str(target))
	if rank==0:
		var options:=preload("res://net/endpoints.gd").list([
			{name="lo",addresses=["127.0.0.1","::1"]},
			{friendly="Ethernet",addresses=["192.168.10.1","fe80::a"]},
			{name="Wi-Fi",addresses=["192.168.20.2"]},
			{name="VPN",addresses=["10.0.0.4","192.168.10.1"]}])
		check(options.size()==4 and options[0].label=="Ethernet" and options[1].label=="Wi-Fi" and options[2].ip=="10.0.0.4" and options.back().ip=="127.0.0.1","interface selection")

func exercise() -> void:
	service_paths()
	await barrier("aisles")
	for i in 2:
		use(0)
		check(game.held==0,"pickup")
		preload("res://tests/action.gd").store(game)
		check(game.held<0,"return")
	await wait_for(func(): return each(func(m): return m.car.held<0 and m.rev>=4),"rapid returns replicated")
	await barrier("returned")
	for i in 12:
		game.actor.position.x=2.44+i*.075
		await create_timer(.036).timeout
	await wait_for(func(): return each(func(m): return m.pos.x>3.2),"movement")
	await create_timer(.4).timeout
	for m in n.members.values():
		if m.slot!=rank:
			check(w.bays[m.slot].avatar.position.distance_to(m.pos)<.15,"interpolated marker")
	check(not Spec.transition(n.members[1].car,n.members[1].car.merged({hood=true},true),Vector3(14,0,0)),"foreign bay rejected")
	var bad:Dictionary=n.members[1].car.duplicate(true)
	bad.mounted.fl=3
	check(not Spec.valid(bad) and not Spec.pose_ok(Vector3(INF,0,0),Vector2.ZERO,Vector3.ZERO,0),"invalid payload rejected")
	await barrier("moved")
	game.actor.position=Vector3(-2.3,0,-1.15)
	use(12)
	await wait_for(func(): return each(func(m): return m.car.held==9 and m.car.mounted.fl==-1),"simultaneous detach")
	await create_timer(.7).timeout
	for m in n.members.values():
		if m.slot!=rank:
			var bay=w.bays[m.slot]
			check(bay.avatar.carried==9 and bay.lift.raised and bay.body.position.y>.34,"lift and carried wheel")
			check(not bay.internals[0].visible,"closed remote hood")
	await barrier("up")
	use(12)
	await wait_for(func(): return each(func(m): return m.car.held==-1 and m.car.mounted.fl==9),"all wheels installed")
	await barrier("down")
	use(6)
	game.purchase(2)
	check(game.profile.credits==676+rank and game.profile.buy_car(),"local store")
	game.open_fleet()
	var fleet=game.hud.panel.get_child(-1)
	fleet.browse(2)
	fleet.edit()
	fleet.rename("Борт "+str(rank))
	fleet.customize()
	fleet.editor.preset(rank+1)
	check(n.members[n.local_id].car.id==1,"draft private")
	fleet.editor.apply()
	fleet.choose()
	await wait_for(func(): return each(func(m): return m.car.id==2 and m.car.title=="Борт "+str(m.slot) and m.car.style==Game.Livery.preset(m.slot+1)),"switch / rename / paint")
	await barrier("switched")
	check(game.profile.buy(17) and game.profile.buy(20),"weapons order")
	game.refresh()
	use(40)
	preload("res://tests/action.gd").store(game)
	use(35)
	use(40)
	use(38)
	use(43)
	await wait_for(func(): return each(func(m): return m.car.mounted.roof==19 and m.car.mounted.roof_ai==22),"FCS installed")
	await barrier("linked")
	use(40)
	await wait_for(func(): return each(func(m): return m.car.held==19 and m.car.linked and m.car.mounted.roof_ai==-1),"moving linked weapon")
	await barrier("carry linked")
	use(40)
	await wait_for(func(): return each(func(m): return m.car.mounted.roof_ai==22),"linked remount")
	await barrier("restored chip")
	game.board()
	await wait_for(func(): return each(func(m): return m.car.cabin),"seat")
	await barrier("seat")
	w.seat()
	await wait_for(func(): return each(func(m): return not m.car.cabin),"exit seat")
	await barrier("stand")
	w.ready_click()
	var first_request:int=n.sequence
	for j in 30: w.ready_click()
	check(first_request==n.sequence,"ready burst")
	await wait_for(w.all_ready,"crew ready")
	await barrier("ready")
	log_rtt("play")
	game.interact(12)
	game.assembly.animation.pause()
	await wait_for(func(): return each(func(m): return not m.ready),"ready cleared during service")
	game.assembly.cancel(game)
	await barrier("cancelled")
	await wait_for(func(): return Time.get_ticks_msec()>=w.next_ready and n.members[n.local_id].rev==n.sequence,"ready debounce completed")
	if rank==0:
		# Cancel and click before the workshop's next frame sends the idle pose.
		var look:=Vector2(game.actor.rotation.y,game.camera.rotation.x)
		n.motion(game.actor.position,look,Vector3.ZERO,true)
		w.ready_click()
		check(not n.members[1].ready and n.members[1].rev<n.sequence,"no readiness during service")
		n.submit(Spec.snapshot(game.profile,w.cabin),false)
		n.motion(game.actor.position,look,Vector3.ZERO,false)
		check(not n.members[1].ready and n.members[1].rev==n.sequence,"new edit cancels queued ready")
		await wait_for(func(): return Time.get_ticks_msec()>=w.next_ready,"ready after edit debounce")
		n.motion(game.actor.position,look,Vector3.ZERO,true)
		check(n.members[1].busy,"last pose still servicing")
	w.ready_click()
	await wait_for(func(): return is_instance_valid(w) and w.all_ready(),"ready after cancellation")
	if failed: return
	await barrier("again")
	use(7)
	await wait_for(func(): return each(func(m): return m.car.hood and not m.ready),"readiness reset")
	await barrier("reset")
	if rank==count-1:
		use(12)
		check(game.held>=0,"leave while carrying")
		await app.leave()
		await wait_for(func(): return marked("free",0),"slot released")
		app.begin(false)
		await wait_for(func(): return app.game!=null,"reconnect")
		game=app.game
		n=app.net
		w=game.cooperative
		check(game.held<0 and game.profile.at(12)<0 and w.slot==rank,"inventory on reconnect")
	else:
		await wait_for(func(): return n.members.size()==count-1,"client left")
		check(not is_instance_valid(w.bays[count-1].avatar),"no stale marker")
		await barrier_without_last()
	await wait_for(func(): return each(func(m): return m.car.hood and (m.slot!=count-1 or m.car.mounted.fl<0)),"late lift and hood")
	if rank==0:
		print("TRAFFIC players=",count," ms=",Time.get_ticks_msec()-started," tx=",n.peer.host.pop_statistic(ENetConnection.HOST_TOTAL_SENT_DATA)," rx=",n.peer.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_DATA)," poses=",n.pose_packets)
	await barrier("shutdown")
	if rank==0:
		if count==2:
			flag("kill")
			await create_timer(20).timeout
			check(false,"expected process termination")
			return
		# A final movement packet may arrive while the host waits for goodbyes.
		var before_close:int=n.pose_packets
		n.stopping=true
		n.relay(1,game.actor.position,Vector2.ZERO,Vector3.ZERO,false)
		check(n.pose_packets==before_close,"no pose relay during shutdown")
		await app.leave()
		await create_timer(.4).timeout
		app.begin(true)
		await wait_for(func(): return app.game!=null and app.net.members.size()==1,"recreate room")
		await app.leave()
	else:
		await wait_for(func(): return app.page=="home" and app.message==App.Session.ERRORS[4 if count==2 else 5],"host exit",25)
	app.start_game()
	check(app.game.profile.credits==426-135-75+rank and app.game.profile.at(43)==22 and app.game.profile.active==2 and app.game.profile.current.style==Game.Livery.preset(rank+1) and not app.game.session,"offline profile")
	await finish()

func barrier_without_last() -> void:
	flag("removed")
	if rank==0:
		await wait_for(func():
			for i in count-1:
				if not marked("removed",i): return false
			return true,"all observers released")
		flag("free")

func finish() -> void:
	app.queue_free()
	await create_timer(.4).timeout
	print("NETWORK PASS ",rank)
	quit(1 if failed else 0)

func visuals() -> void:
	if rank==0:
		aim(Vector3(2.44,0,4.35),Vector3(0,1.3,0))
	elif rank==1:
		aim(Vector3(-2.51,0,-1.15),Vector3(0,1.3,-1.1))
	await barrier("position")
	if count==2:
		if rank==0:
			aim(Vector3(7,0,6.6),Vector3(7,1,0))
			game.camera.fov=103
			await snap("05_two_host")
			game.camera.fov=81
			aim(Vector3(2.44,0,4.35),Vector3(-.2,1.52,0))
			await snap("14_station")
			aim(Vector3(2.36,0,1.34),Vector3(4.5,1.32,1.13))
			await snap("15_tools")
			aim(Vector3(2.65,0,2.65),Vector3(4.5,1.28,2.65))
			await snap("22_cart")
			aim(Vector3(2.3,0,-2.61),Vector3(6,4.75,7.15))
			await snap("16_roof")
			aim(Vector3(.8,0,.4),Vector3(2.2,2.52,-6.8))
			await snap("17_gate")
			game.set_physics_process(false)
			aim(Vector3(6.7,0,-2.14),Vector3(7,3.44,-6.9))
			game.camera.position.y=4.14
			game.camera.look_at(Vector3(6.53,3.27,-6.9))
			await snap("18_identity")
			game.camera.global_position=Vector3(1.7,2.38,4.23)
			game.camera.look_at(Vector3(4.8,4.38,7))
			await snap("24_crane")
			game.camera.position=Vector3(0,1.64,0)
			game.set_physics_process(true)
			aim(Vector3(-2.39,0,-.16),Vector3(-4.45,1.62,0))
			await snap("19_rack")
			game.camera.fov=68
			aim(Vector3(10.61,0,-3.65),Vector3(13.45,1.21,-.25))
		await barrier("two")
		if rank==1:
			use(7)
			use(12)
		await wait_for(func(): return each(func(m): return m.slot!=1 or (m.car.hood and m.car.held==9)),"remote service")
		await create_timer(.8).timeout
		if rank==0:
			await snap("06_service_host")
			aim(Vector3(10.2,0,1.72),Vector3(12.42,1,-1.1))
			await snap("07_carry_host")
			aim(Vector3(12.52,0,-4.73),Vector3(14,1.14,-1.15))
			await snap("08_lift_host")
		await barrier("lift")
		if rank==1:
			use(12)
			use(7)
			aim(Vector3(-10.51,0,-4.14),Vector3(-14,1.24,0))
			await snap("09_paint_client")
	else:
		if rank==0:
			# Elevated inspection camera only. All four assemblies are live peers.
			game.set_physics_process(false)
			game.camera.global_position=Vector3(7,5.24,20.58)
			game.camera.look_at(Vector3(7,.5,9))
			game.camera.fov=98
			await snap("10_four_host")
			game.camera.global_position=Vector3(7,3.87,20.44)
			game.camera.look_at(Vector3(7,1.93,6))
			game.camera.fov=101
			await snap("21_overview")
			game.camera.global_position=Vector3(2.2,2.4,6.82)
			game.camera.look_at(Vector3(7,3.98,7))
			game.camera.fov=81
			await snap("23_hoist")
			w.toggle()
			await snap("11_members_host")
			if w.endpoints.size()>1:
				w.cycle_address()
				await snap("20_adapter")
				w.copy_address()
				check(DisplayServer.clipboard_get()==w.endpoint(),"selected endpoint copied")
		await barrier("panel")
		if not is_instance_valid(w): check(false,"session lost during capture"); return
		w.ready_click()
		await wait_for(w.all_ready,"crew ready")
		if rank==1:
			root.size=Vector2i(1920,1080)
			w.toggle()
			await snap("12_ready_client_hd")
			log_rtt("capture")
	await barrier("done")
	if rank==0: await app.leave()
	else:
		await wait_for(func(): return app.page=="home","disconnect",40)
		if rank==1 and count==2: await snap("13_disconnect_client")
	await finish()
