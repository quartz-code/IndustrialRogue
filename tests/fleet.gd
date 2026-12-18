extends SceneTree

const Game=preload("res://main.gd")
const Profile=Game.Profile
const Act=preload("res://tests/action.gd")
const Chassis=Profile.Chassis
const Parts=Game.Parts
var game:=Game.new()
var checks:=0
var failures:=0
var path:="user://fleet-%d.save"%Time.get_ticks_usec()

func _initialize() -> void:
	call_deferred("test")

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func write(file:String,data:Dictionary) -> void:
	var f:=FileAccess.open(file,FileAccess.WRITE)
	f.store_var(data)
	f.close()

func migration() -> void:
	var p:=Profile.new()
	p.path=path+".old"
	var config:=Parts.BASE.merged({engine=4,aux_l=0,aux_r=2,rl=-1},true)
	for code in [2,4,17]: p.issue(code)
	var old:={v=2,owned=p.owned,inventory=p.inventory(),mounted=config,removed={rl=11},hood=true,
		credits=127,blueprint=true,outings=7}
	old.mounted=config.duplicate()
	for k in Parts.GUNS+Parts.CONTROLS: old.mounted.erase(k)
	old.inventory.erase(18)
	old.owned[3]=true
	write(p.path,old)
	var sha:=FileAccess.get_sha256(p.path)
	check(p.restore() and p.mounted==config and p.current.history.outings==7 and p.removed.rl==11,"migrate config and history")
	check(p.credits==127 and p.blueprint and p.owned[3] and p.owns(17) and p.hood_open,"preserve purchases")
	check(FileAccess.get_sha256(p.path+".v2.bak")==sha,"exact backup")
	check(p.restore() and p.inventory()==old.inventory+[18] and p.cars.size()==1,"v3 reload idempotent")
	write(p.path,old)
	check(p.restore() and p.inventory()==old.inventory+[18],"repeat migration")
	var raw:Dictionary=FileAccess.open(p.path,FileAccess.READ).get_var()
	check(raw.v==4,"migrated on disk")
	raw.active=999
	write(p.path,raw)
	check(p.restore() and p.active==1,"missing active fallback")
	for fault in ["model","missing","serial","wrong","double","id","bad_stats","no_stock"]:
		var corrupt:=raw.duplicate(true)
		var car:Dictionary=corrupt.cars[0]
		match fault:
			"model": car.model="unknown"
			"missing": car.mounted.engine=555
			"serial": corrupt.inventory.append(corrupt.inventory[0])
			"wrong": car.mounted.engine=7
			"double":
				var other:Dictionary=car.duplicate(true)
				other.id=2
				corrupt.cars.append(other)
			"id": corrupt.cars.append(car)
			"bad_stats": car.history.meters=-5.
			"no_stock": corrupt.inventory=[]
		write(p.path,corrupt)
		sha=FileAccess.get_sha256(p.path)
		check(not p.restore() and not p.save() and sha==FileAccess.get_sha256(p.path),"invalid profile protected "+fault)

func layout() -> void:
	var layout:=Chassis.ZENIT.duplicate(true)
	layout.mass=1800.
	layout.kit.roof=-1
	layout.reference_mass=2200.
	layout.handling=.82
	layout.mounts[50]=layout.mounts[14].merged({key="mid_l",pos=Vector3(-1, .6, 0)},true)
	layout.mounts[51]=layout.mounts[15].merged({key="mid_r",pos=Vector3(1,.6,0)},true)
	layout.mounts[52]=layout.mounts[3].merged({key="top",allowed=[1]},true)
	layout.kit.merge({mid_l=9,mid_r=10,top=-1})
	var s:=game.profile.stats(layout.kit,layout)
	check(Chassis.sockets(layout,"wheel").size()==6 and Chassis.sockets(layout,"aux").size()==3,"layout")
	check(s.mass==2200 and s.grip==150 and s.speed==16 and is_equal_approx(s.handling,.82),"six wheels")
	check(not Chassis.accepts(layout.mounts[52],2) and Chassis.accepts(layout.mounts[52],1),"category allowlist")
	check(Chassis.TYPES.size()==1 and Chassis.ZENIT.mounts.size()==16,"fixture private")

func order_test() -> void:
	var p:=game.profile
	check(p.cars.size()==1 and p.inventory().size()==10 and p.current.title=="Зенит №1","new")
	p.credits=249
	check(not p.buy_car() and p.credits==249 and p.stock.size()==10,"insufficient funds")
	p.credits=1500
	var first:=p.mounted.duplicate()
	var real_path:=p.path
	p.path=real_path+"/missing/profile"
	check(not p.buy_car() and p.credits==1500 and p.cars.size()==1 and p.stock.size()==10,"rollback car")
	check(not p.buy(5) and p.credits==1500 and not p.owns(4),"rollback sale")
	p.path=real_path
	Act.use(game,6)
	game.open_fleet()
	var ui=game.hud.panel.get_child(-1)
	var live:MeshInstance3D=game.car.get_node("Suspension").get_child(0)
	var preview:MeshInstance3D=ui.rig.get_node("Suspension").get_child(0)
	check(live.mesh==preview.mesh and live.material_override!=preview.material_override,"shared mesh, separate material")
	ui.browse(1,true)
	ui.ask()
	check(ui.confirm and p.cars.size()==1,"confirmation required")
	ui.cancel()
	check(not ui.confirm and p.credits==1500,"cancel")
	ui.ask()
	ui.order()
	ui.order()
	check(p.credits==1250 and p.cars.size()==2 and p.active==1 and p.mounted==first,"one debit")
	check(p.stock.size()==18 and p.cars[2].title=="Зенит №2" and Chassis.missing(p.cars[2]).is_empty(),"base kit only")
	for key in first:
		var other:int=p.cars[2].mounted[key]
		check((first[key]<0 and other<0) or (other!=first[key] and p.catalog(other)==first[key]),"new serial "+key)
	p.cars[2].style.decals.append("unit")
	check(p.current.style.decals.is_empty(),"style isolation")
	ui.edit()
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_2
	event.pressed=true
	game._unhandled_input(event)
	check(p.credits==1250 and game.mode==Game.Mode.FLEET,"typing input isolated")
	ui.rename("  ")
	check(ui.editing and p.cars[2].title=="Зенит №2","reject blank")
	ui.rename("  Карьер\n X-2  ")
	check(p.cars[2].title=="Карьер X-2" and not ui.editing,"cyrillic and controls")
	check(Chassis.clean_title("Ю".repeat(26)).length()==24,"name limit")
	ui.choose()
	check(p.active==2 and game.mode==Game.Mode.SHOP,"selected")
	check(p.buy(3) and not p.buy(3),"global purchase once")
	for product in [2,5,6,7,8,9,10,11,12,13,14,15]:
		check(p.buy(product) and p.buy(product),"repeat product %d"%product)
	check(p.counts(13).total==8 and p.counts(9).total==16,"wheel kits")
	check(p.counts(4).free==2 and p.counts(1).free==3,"counts")
	game.refresh()

func transfers() -> void:
	var p:=game.profile
	p.buying=true
	check(not game.switch_car(1) and not p.buy_car(),"transaction lock")
	p.buying=false
	game.interact(7)
	check(not game.switch_car(1),"hood in motion")
	Act.complete(game)
	Act.use(game,8)
	Act.store(game)
	Act.use(game,20)
	Act.use(game,8)
	var motor:=p.at(8)
	check(p.catalog(motor)==4 and p.counts(4).free==1 and p.speed()>20,"upgraded second")
	check(game.switch_car(1) and p.speed()==16,"independent mass and speed")
	Act.use(game,7)
	Act.use(game,8)
	Act.store(game)
	check(not p.can_fit(8,motor) and p.owner_of(motor)==2,"cross-car exclusion")
	Act.use(game,20)
	Act.use(game,8)
	check(p.at(8)!=motor and p.catalog(p.at(8))==4 and not game.objects.has(20),"two distinct MK-II")
	Act.use(game,8)
	check(game.switch_car(2) and p.held<0 and p.counts(4).free==1,"automatic return")
	Act.use(game,8)
	Act.store(game)
	check(game.switch_car(1) and not game.objects.has(8),"empty bay restored")
	Act.use(game,20)
	Act.use(game,8)
	check(p.at(8)==motor and p.owner_of(motor)==1,"transfer motor")
	game.interact(12)
	check(not game.switch_car(2),"assembly lock")
	game.assembly.animation.custom_step(.8)
	check(game.lift.busy() and not game.switch_car(2),"lift lock")
	Act.complete(game)
	check(game.switch_car(2) and not game.lift.raised,"different lift")
	Act.use(game,12)
	Act.store(game)
	Act.use(game,25)
	Act.use(game,12)
	check(p.at(12)==9 and p.owner_of(9)==2,"wheel transfer")
	check(game.switch_car(1) and game.lift.raised and not game.objects.has(12),"stored disassembly")
	var base_count:=p.stock.size()
	await process_frame
	await process_frame
	var nodes:=get_node_count()
	for i in 12:
		check(game.switch_car(2-i%2),"switch")
		await process_frame
	await create_timer(.4).timeout
	check(p.stock.size()==base_count and get_node_count()<=nodes and game.car.get_parent()==game.world,"bounded scene")
	var reload:=Profile.new()
	reload.path=path
	check(reload.restore() and reload.active==1 and reload.cars==p.cars and reload.stock==p.stock,"complete reload")
	check(reload.cars[2].title=="Карьер X-2" and reload.cars[2].removed.engine==motor,"history and name")
	p.blocked=true
	check(not game.switch_car(2) and p.active==1 and not p.rename_car(1,"Нет") and p.current.title=="Зенит №1","rollback selection")
	p.blocked=false

func test() -> void:
	migration()
	layout()
	game.profile.path=path
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	order_test()
	await transfers()
	await create_timer(.3).timeout
	game.queue_free()
	await create_timer(.2).timeout
	print("FLEET checks=",checks," failed=",failures)
	quit(1 if failures else 0)
