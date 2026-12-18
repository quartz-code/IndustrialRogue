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
	root.add_child(app)
	app.port=int(args[3])
	app.nickname=["Гром","Тайга","Маяк","Ток"][rank]
	app.capacity=count
	var p:=App.Game.Profile.new()
	p.credits=700+rank
	check(p.set_style(1,App.Game.Livery.preset([5,3,1,4][rank])),"paint")
	if rank%2:
		check(p.fit(0,0) and p.buy(3) and p.save(),"turbo and armor")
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
	check(rank==0 or battle.ack>0,"input ack")
	if rank==0: battle.return_home(true)
	await wait_for(func(): return battle.phase==P.WORKSHOP,"home")
	await barrier("back")
	if rank==0: await app.leave()
	else: await wait_for(func(): return app.page=="home","closed")
	app.queue_free()
	await create_timer(.25).timeout
	print("NETWORK PASS ",rank)
	quit(1 if failed else 0)
