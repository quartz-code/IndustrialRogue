extends SceneTree

const Game=preload("res://main.gd")
const Action=preload("res://tests/action.gd")
var game:=Game.new()
var count:=0

func _initialize() -> void:
	call_deferred("capture")

func shot(label:String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var filename:=OS.get_cmdline_user_args()[0].path_join(label+".png")
	var img:=root.get_texture().get_image()
	if img.get_size()!=root.size or img.save_png(filename)!=OK: push_error(filename)
	count+=1
	print(label," ",img.get_size())

func fleet():
	Action.use(game,6)
	game.open_fleet()
	return game.hud.panel.get_child(-1)

func capture() -> void:
	game.profile.path="user://fleet-shot-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var p:=game.profile
	p.credits=800
	for id in [5,5,6,7,9,2]: p.buy(id)
	game.refresh()
	Action.use(game,7)
	for pair in [[8,20],[9,22],[10,33],[12,29],[13,30],[14,31],[15,32]]:
		Action.use(game,pair[0])
		Action.store(game)
		Action.use(game,pair[1])
		Action.use(game,pair[0])
	Action.use(game,7)
	for id in [0,3,2,4]: Action.use(game,id)
	var ui=fleet()
	await shot("01_garage")
	ui.select_section(ui.Page.STATS)
	await shot("19_specs")
	ui.select_section(1)
	ui.inspect_part("engine")
	await shot("14_engine")
	ui.inspect_part("fl")
	await shot("15_wheel")
	ui.inspect_part("aux_l")
	await shot("16_turbine")
	ui.inspect_part("roof")
	await shot("17_roof")
	ui.toggle()
	await shot("02_card")
	ui.browse(1,true)
	ui.ask()
	await shot("03_purchase")
	ui.order()
	await shot("04_list")
	ui.browse(1)
	ui.angle(true)
	await shot("05_upgraded")
	ui.browse(2)
	ui.choose()
	ui=fleet()
	await shot("06_standard")
	ui.cancel()
	game.change_page()
	await process_frame
	await shot("08_store")
	var shop=game.hud.panel.get_child(-1)
	shop.toggle_details()
	await shot("20_details")
	game.resume(Game.Mode.SHOP)
	Action.use(game,7)
	Action.use(game,8)
	Action.store(game)
	Action.use(game,12)
	Action.store(game)
	game.switch_car(1)
	game.switch_car(2)
	game.actor.position=Vector3(-3.61,0,-3.3)
	game.camera.look_at(Vector3(0,1.14,-.34))
	game.focus()
	await process_frame
	await shot("07_lift")
	game.open_fleet()
	ui=game.hud.panel.get_child(-1)
	ui.select_section(1)
	await shot("11_diagnostics")
	ui.select_section(0)
	ui.cancel()
	root.size=Vector2i(1920,1080)
	await process_frame
	ui=fleet()
	await shot("09_fullhd")
	ui.cancel()
	game.change_page()
	await process_frame
	await shot("10_store_hd")
	game.resume(Game.Mode.SHOP)
	root.size=Vector2i(1280,720)
	p.credits=12345678
	for i in 4: p.buy_car()
	p.rename_car(6,"Ш".repeat(24))
	game.open_fleet()
	ui=game.hud.panel.get_child(-1)
	ui.browse(6)
	await shot("12_long_name")
	ui.select_section(ui.Page.CARS)
	await shot("21_cars")
	ui.browse(1)
	await shot("13_direct")
	ui.cancel()
	Action.use(game,6)
	game.change_page(Game.Parts.shop_page(9))
	game.purchase(9)
	await shot("18_receipt")
	game.change_page(0)
	await shot("22_modules")
	p.credits=0
	game.terminal()
	await shot("23_no_credits")
	game.change_page(8)
	await shot("24_upgrades")
	game.queue_free()
	var end:=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end: await process_frame
	print("CAPTURE OK ",count)
	quit(0 if count==24 else 1)
