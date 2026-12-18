extends "res://tests/fleet_capture.gd"

func aim(pos:Vector3,target:Vector3) -> void:
	game.actor.position=pos
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(target)
	game.focus()

func capture() -> void:
	game.profile.path="user://paint-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	var p:=game.profile
	p.credits=600
	if not p.buy_car(): push_error("purchase")
	var ui=fleet()
	ui.customize()
	var edit=ui.editor
	await process_frame
	await shot("01_editor")
	for i in 8:
		edit.preset(i)
		await shot("%02d_preset_%d"%[i+2,i])
	edit.preset(5)
	edit.select(0)
	await shot("10_palette")
	edit.change_mode(true)
	await shot("11_hsv")
	edit.select(4)
	edit.view(4)
	await shot("12_pattern")
	edit.select(5)
	edit.plate(39)
	edit.view(3)
	await shot("13_side_number")
	edit.view(2)
	await shot("14_rear")
	edit.view(0)
	edit.select(0)
	root.size=Vector2i(1920,1080)
	await process_frame
	await shot("15_fullhd")
	root.size=Vector2i(1280,720)
	await process_frame
	edit.apply()
	ui.browse(2)
	ui.customize()
	ui.editor.preset(3)
	ui.editor.apply()
	await shot("16_second")
	ui.browse(1)
	await shot("17_first")
	ui.choose()
	aim(Vector3(-3.2,0,-4.2),Vector3(0,1.15,-.25))
	await shot("18_workshop")
	# QA only. Compare two real assemblies under the same workshop lights.
	var other:=Node3D.new()
	game.world.add_child(other)
	Game.Service.preview(game.art,other,p,p.cars[2])
	other.position.x=3.45
	aim(Vector3(1.72,0,-6.12),Vector3(1.72,1.1,0))
	await shot("22_pair")
	other.free()
	Action.use(game,7)
	aim(Vector3(1.71,0,-3.65),Vector3(0,1.49,-1.14))
	await shot("19_hood")
	Action.use(game,7)
	Action.use(game,12)
	Action.store(game)
	aim(Vector3(-3.75,0,-2.36),Vector3(0,1.04,-.48))
	await shot("20_lift")
	Action.use(game,Game.Parts.storage(p.catalog(p.removed.fl)))
	Action.use(game,12)
	await physics_frame
	game.board()
	for i in 120:
		if game.mode==Game.Mode.FIGHT: break
		game.drive(1./60,1,0,false)
	if game.mode!=Game.Mode.FIGHT: push_error("gate")
	for i in 90: game.combat(1./60)
	await process_frame
	await process_frame
	await shot("21_combat")
	game.queue_free()
	var end:=Time.get_ticks_msec()+500
	while Time.get_ticks_msec()<end: await process_frame
	print("CAPTURE OK ",count)
	quit(0 if count==22 else 1)
