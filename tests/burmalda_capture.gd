extends SceneTree

const Yard = preload("res://models/scrapyard.gd")
const Boss = preload("res://models/burmalda/burmalda.tscn")
var app := preload("res://main.gd").new()
var boss: Node3D = Boss.instantiate()
var folder: String

func _initialize() -> void:
	capture.call_deferred()

func shoot(label: String, eye: Vector3, center: Vector3, fov: float) -> void:
	app.camera.global_position = boss.to_global(eye)
	app.camera.look_at(boss.to_global(center))
	app.camera.fov = fov
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(folder.path_join(label+".png")) != OK:
		push_error(label)
		quit(1)
	print(label, " calls=", Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func capture() -> void:
	folder = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920,1080)
	root.add_child(app)
	app.set_physics_process(false)
	await physics_frame
	app.board()
	app.launch()
	app.hud.hide()
	app.actor.hide()
	app.world.add_child(boss)
	boss.position = Yard.on_ground(Vector3(0,0,25))
	boss.rotation.y = PI * .78
	await physics_frame
	await shoot("01_front", Vector3(0,3.55,-15.1), Vector3(0,2.32,0), 31)
	boss.pose(-.24,-.18,-.21)
	await shoot("02_regent", Vector3(1.6,4.52,-4.75), Vector3(0,4.05,.26), 38)
	await shoot("03_charge", Vector3(8.4,4.35,-12.9), Vector3(0,2.20,-.61), 31)
	await shoot("04_rear", Vector3(10.25,8.0,10.6), Vector3(0,2.20,.18), 35)
	app.sound.garage()
	app.queue_free()
	await create_timer(.5).timeout
	print("CAPTURE OK")
	quit()
