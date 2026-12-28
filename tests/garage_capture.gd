extends SceneTree
var game:=preload("res://main.gd").new()
var count:=0

func _initialize() -> void:
	call_deferred("capture")

func step(index:int) -> void:
	preload("res://tests/action.gd").use(game,index)

func aim(at:Vector3,point:Vector3) -> void:
	game.actor.position=at
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(point)
	game.focus()

func shot(label:String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var filename:=OS.get_cmdline_user_args()[0].path_join(label+".png")
	if root.get_texture().get_image().save_png(filename)!=OK:
		push_error(filename)
	count+=1
	print(label," focus ",game.target)

func capture() -> void:
	game.profile.path="user://parts-shot-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	aim(Vector3(3.2,0,-4.2),Vector3(-.25,1.3,-.25))
	await shot("01_shop")
	aim(Vector3(-1.22,0,-4.29),Vector3(0,1.27,-1.22))
	await shot("07_standard")
	step(7)
	aim(Vector3(0,0,-2.75),Vector3(0,1.3,-1.68))
	await shot("02_hood")
	aim(Vector3(.15,0,-2.36),Vector3(0,1.29,-1.685))
	await shot("12_engine")
	aim(Vector3(0,0,-2.75),Vector3(0,1.3,-1.68))
	step(8)
	game.focus()
	await shot("04_carry")
	game.put_back()
	game.assembly.animation.custom_step(.72)
	game.focus()
	await shot("03_empty")
	game.profile.credits=500
	for id in range(5,9):
		game.profile.buy(id)
	game.refresh()
	aim(Vector3(-4.51,0,-3.2),Vector3(-4.62,1.19,-5.58))
	await shot("09_bench")
	step(20)
	aim(Vector3(.18,0,-2.73),Vector3(0,1.25,-1.67))
	await shot("06_preview")
	game.hud.workshop.toggle_comparison()
	await shot("15_comparison")
	game.hud.workshop.toggle_comparison()
	step(8)
	step(9)
	preload("res://tests/action.gd").store(game)
	step(22)
	step(9)
	aim(Vector3(-.12,0,-2.39),Vector3(0,1.29,-1.685))
	await shot("13_mk2")
	step(7)
	aim(Vector3(-2.95,0,-1.42),Vector3(-1.12,.62,-1.15))
	step(12)
	game.put_back()
	game.assembly.animation.custom_step(.72)
	aim(Vector3(-2.87,0,-1.42),Vector3(-1.12,.91,-1.15))
	await shot("05_hub")
	aim(Vector3(-4.22,0,-3.19),Vector3(0,1.15,-.35))
	await shot("14_lift")
	aim(Vector3(2.18,0,-3.81),Vector3(5.5,1.68,-3.7))
	await shot("10_tyres")
	for i in 4:
		if i>0:
			step(12+i)
			game.put_back()
			game.assembly.animation.custom_step(.72)
		step(29+i)
		step(12+i)
	step(24)
	step(11)
	step(0)
	step(3)
	step(1)
	step(4)
	aim(Vector3(-2.89,0,3.8),Vector3(0,1.04,.59))
	await shot("08_upgraded")
	game.interact(6)
	game.change_page()
	await process_frame
	await shot("11_store")
	await process_frame
	await process_frame
	game.queue_free()
	await process_frame
	# Fixed-step capture can run faster than the mixer after the last draw.
	var end:=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end:
		await process_frame
	print("CAPTURE OK ",count)
	quit(0 if count==15 else 1)
