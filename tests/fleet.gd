extends SceneTree

const Sheet=preload("res://ui/sheet.gd")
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

func key(code:Key) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=code
	event.keycode=code
	event.pressed=true
	root.push_input(event,true)

func press_at(where:Vector2) -> void:
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.button_index=MOUSE_BUTTON_LEFT
		click.position=where
		click.pressed=down
		root.push_input(click,true)

func navigation() -> void:
	var p:=game.profile
	var start:int=p.active
	var price:int=p.credits
	key(KEY_G)
	check(game.mode==Game.Mode.FLEET,"G from workshop")
	var menu=game.hud.panel.get_child(-1)
	var at:Vector2=menu.global_position
	check(menu.section==menu.Page.OVERVIEW and not menu.inspected,"compact overview by default")
	press_at(at+Vector2(765,551))
	check(menu.rear_view and not menu.dragging,"view control independent of drag")
	press_at(at+Vector2(765,551))
	check(not menu.rear_view,"restore front view")
	press_at(at+Vector2(1020,428))
	check(menu.section==menu.Page.STATS,"full specs on demand")
	key(KEY_ESCAPE)
	check(menu.section==menu.Page.OVERVIEW and game.mode==Game.Mode.FLEET,"close stats only")
	press_at(at+Vector2(1010,493))
	check(menu.section==menu.Page.BUILD,"equipment overview")
	var cam:Camera3D=menu.viewport.get_node("Camera")
	var original:=cam.transform
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	click.position=menu.global_position+Vector2(525,285)
	click.pressed=true
	root.push_input(click,true)
	var drag:=InputEventMouseMotion.new()
	drag.position=click.position+Vector2(50,10)
	drag.relative=Vector2(50,10)
	drag.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag,true)
	click.pressed=false
	root.push_input(click,true)
	check(not menu.dragging and cam.transform!=original,"preview drag")
	var initial:Dictionary=p.current.duplicate(true)
	var part_click:=InputEventMouseButton.new()
	part_click.button_index=MOUSE_BUTTON_LEFT
	part_click.position=menu.global_position+Vector2(1110,167)
	part_click.pressed=true
	root.push_input(part_click,true)
	part_click.pressed=false
	root.push_input(part_click,true)
	check(menu.socket=="engine" and menu.inspected and not menu.rig.visible,"engine by mouse")
	for key in ["battery","radiator","fl","fr","rl","rr","roof"]:
		menu.inspect_part(key)
		check(menu.socket==key and menu.inspected.visible,"inspect "+key)
	menu.inspect_part("panel")
	check(menu.socket=="roof","empty socket cannot replace preview")
	menu.inspect_part("roof")
	check(menu.socket.is_empty() and not menu.inspected and menu.rig.visible,"same row returns to car")
	menu.inspect_part("fl")
	key(KEY_ESCAPE)
	check(not menu.inspected and menu.section==menu.Page.BUILD,"escape closes inspection only")
	key(KEY_ESCAPE)
	check(menu.section==menu.Page.OVERVIEW,"escape closes build only")
	check(menu.rig.visible and not menu.inspected and p.current==initial,"inspection leaves car intact")
	press_at(at+Vector2(1209,135))
	check(menu.editing,"pencil opens rename")
	key(KEY_ESCAPE)
	check(game.mode==Game.Mode.FLEET and not menu.editing,"Esc cancels rename only")
	key(KEY_ESCAPE)
	check(game.mode==Game.Mode.SHOP and not game.hud.panel.visible,"direct Esc returns to workshop")
	game.actor.position=Vector3(-2.54,0,2.)
	game.camera.look_at(Parts.shelf(0))
	game.focus()
	var hint=game.hud.workshop
	check(game.target==0 and not hint.expanded and not hint.rows.is_empty(),"compact focus with comparison available")
	key(KEY_F)
	check(hint.expanded,"show part comparison")
	key(KEY_ESCAPE)
	check(not hint.expanded and game.mode==Game.Mode.SHOP,"escape closes comparison, no pause")
	key(KEY_F)
	game.camera.look_at(Parts.shelf(1))
	game.focus()
	check(not hint.expanded and game.target!=0,"comparison resets on next part")
	Act.use(game,0)
	game.camera.look_at(Parts.shelf(0))
	game.focus()
	check(hint.message==hint.placement and not hint.message.is_empty(),"where to fit after pickup")
	key(KEY_G)
	check(game.mode==Game.Mode.SHOP and game.held==0,"shortcut protects carried part")
	Act.store(game)
	Act.use(game,2)
	check(game.mode==Game.Mode.STORE and game.page==Parts.shop_page(2) and p.credits==price,"empty shelf opens shop without debit")
	var products:={}
	for i in Parts.SHOP.size():
		check(game.page==i,"section sequence %d"%i)
		var store=game.hud.panel.get_child(-1)
		var cards:Array=store.get_children().filter(func(child): return child is Sheet)
		check(cards.size()==Parts.SHOP[i].size(),"all products visible")
		check(not store.detailed,"concise product cards by default")
		key(KEY_F)
		check(store.detailed and cards.all(func(c): return c.detailed),"show full product info")
		key(KEY_ESCAPE)
		check(not store.detailed and game.mode==Game.Mode.STORE,"escape collapses details only")
		for j in cards.size():
			var id:int=Parts.SHOP[i][j]
			check(cards[j].key_id==j+1 and cards[j].name_line==Parts.NAMES[id],"product and keyboard agree %d"%id)
			check(not products.has(id) and Parts.shop_page(id)==i,"unique page %d"%id)
			var code:int=Parts.PRODUCTS[id]
			check(Parts.department(i)==(Parts.station(code) if code>=0 else Parts.STATIONS.size()),"section matches physical stand")
			products[id]=true
		key(KEY_TAB)
	check(game.page==0 and products.size()==Parts.PRICE.size()-2,"wrap and full stock")
	for id in Parts.INSTANCES.size():
		check(Parts.INSTANCES[Parts.PRODUCTS[Parts.shelf_product(id)]]==Parts.INSTANCES[id],"correct spare for shelf %d"%id)
	var store=game.hud.panel.get_child(-1)
	var pos:Vector2=store.global_position
	press_at(pos+Vector2(108,274))
	check(game.page==1,"parts via side menu")
	press_at(pos+Vector2(627,128))
	check(game.page==2,"coolers subcategory")
	press_at(pos+Vector2(1111,652))
	check(game.hud.panel.get_child(-1).detailed,"read product by mouse")
	key(KEY_ESCAPE)
	press_at(pos+Vector2(119,404))
	check(game.page==5,"weapon stand via side menu")
	key(KEY_G)
	key(KEY_ESCAPE)
	check(game.mode==Game.Mode.STORE and game.page==5,"Esc returns to same department")
	key(KEY_ESCAPE)
	check(game.mode==Game.Mode.SHOP and p.active==start and p.credits==price,"navigation preserves selection and balance")
	await process_frame

func purchase_controls() -> void:
	var p:=game.profile
	p.credits=1200
	for i in 4: check(p.buy_car(),"add car for pagination")
	key(KEY_G)
	var menu=game.hud.panel.get_child(-1)
	var pos:Vector2=menu.global_position
	var active:int=p.active
	press_at(pos+Vector2(368,45))
	check(menu.section==menu.Page.CARS,"open car list")
	press_at(pos+Vector2(1130,562))
	check(menu.first==5 and menu.selected==active and p.active==active,"page without selection")
	press_at(pos+Vector2(1030,184))
	check(menu.selected==6 and p.active==active and menu.section==menu.Page.OVERVIEW,"preview car on next page")
	key(KEY_ESCAPE)
	Act.use(game,6)
	var store=game.hud.panel.get_child(-1)
	var card=store.cards[0]
	var before:int=p.credits
	press_at(card.global_position+Vector2(144,100))
	check(p.credits==before,"no debit on artwork")
	press_at(card.purchase_button.global_position+Vector2(105,20))
	check(p.credits==before-Parts.PRICE[2] and "01" in game.hud.panel.get_child(-1).receipt,"only purchase button charges and names stand")
	key(KEY_ESCAPE)

func first_trip() -> void:
	game=Game.new()
	var p:=game.profile
	p.path=path+".trip"
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var hint:=game.hud.workshop
	game.focus()
	check(hint.pin!=Vector2.ZERO and hint.input=="WASD","first trip points to cabin")
	key(KEY_G)
	var menu=game.hud.panel.get_child(-1)
	var origin:Vector2=menu.global_position
	check(menu.can_board(),"ready active solo car can board")
	menu.select_section(menu.Page.BUILD)
	check(menu.build_rows.size()==5 and menu.matching_wheels(),"stock car uses five rows")
	key(KEY_ENTER)
	check(game.mode==Game.Mode.FLEET,"Enter in assembly stays in garage")
	press_at(origin+Vector2(1032,565))
	check(menu.all_slots and menu.build_rows.size()==14,"all sockets on demand")
	press_at(origin+Vector2(1032,565))
	check(not menu.all_slots and menu.build_rows.size()==5,"collapse sockets")
	key(KEY_ESCAPE)
	menu.edit()
	menu.title_input.text="Смена"
	key(KEY_ENTER)
	check(p.current.title=="Смена" and game.mode==Game.Mode.FLEET,"Enter only saves the new name")
	press_at(origin+Vector2(875,44))
	check(game.mode==Game.Mode.STORE,"garage to shop")
	var store=game.hud.panel.get_child(-1)
	var turbine=store.cards[1]
	check(turbine.preview!=null and store.cards[0].preview==turbine.preview,"one render for department")
	check(turbine.locate_button.visible and not store.cards[0].locate_button,"only free stock has a link")
	key(KEY_F)
	check(not turbine.locate_button.visible,"details do not overlap link")
	key(KEY_F)
	press_at(turbine.locate_button.get_global_rect().get_center())
	check(game.mode==Game.Mode.SHOP and hint.destination==0 and p.credits==0,"find a free part with zero credits")
	key(KEY_Q)
	check(hint.destination<0 and game.held<0,"hide marker without taking")
	p.credits=320
	Act.use(game,6)
	game.change_page(1)
	key(KEY_2)
	check(p.credits==248 and hint.destination==4,"purchase marks the correct motor")
	key(KEY_ESCAPE)
	game.focus()
	check(hint.pin!=Vector2.ZERO and hint.metres>3 and "МК-II" in hint.message,"distance to purchased item")
	Act.use(game,20)
	game.focus()
	check(game.held==4 and hint.pin==Vector2.ZERO and hint.destination<0,"pickup clears marker")
	Act.store(game)
	Act.use(game,7)
	Act.use(game,8)
	Act.store(game)
	key(KEY_G)
	menu=game.hud.panel.get_child(-1)
	key(KEY_ENTER)
	check(game.mode==Game.Mode.FLEET and not menu.can_board(),"no boarding with missing motor")
	menu.select_section(menu.Page.BUILD)
	press_at(origin+Vector2(1100,183))
	check(game.mode==Game.Mode.SHOP and hint.destination==3 and p.credits==248,"locate original motor before upgrade")
	Act.use(game,19)
	Act.use(game,8)
	Act.use(game,7)
	key(KEY_G)
	menu=game.hud.panel.get_child(-1)
	menu.browse(1,true)
	check(not menu.can_board(),"cannot board preview for sale")
	menu.cancel()
	var saved:=FileAccess.get_sha256(p.path)
	press_at(origin+Vector2(1031,656))
	check(game.mode==Game.Mode.DRIVE and not game.hud.panel.visible,"board by mouse")
	check(FileAccess.get_sha256(p.path)==saved,"boarding changes no save data")
	for i in 150:
		if game.mode!=Game.Mode.DRIVE: break
		game.drive(1./60,1,0,false)
	check(game.mode==Game.Mode.FIGHT,"first drive crosses the gate")
	# Let the final door and engine cues finish before releasing the audio player.
	await create_timer(.5).timeout
	game.queue_free()
	await create_timer(.2).timeout

func test() -> void:
	migration()
	layout()
	game.profile.path=path
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	await navigation()
	order_test()
	await transfers()
	purchase_controls()
	await create_timer(.3).timeout
	game.queue_free()
	await create_timer(.2).timeout
	await first_trip()
	print("FLEET checks=",checks," failed=",failures)
	quit(1 if failures else 0)
