extends SceneTree
var game:=preload("res://main.gd").new()
var count:=0

func _initialize() -> void:
	call_deferred("capture")

func step(index:int) -> void:
	preload("res://tests/action.gd").use(game,index)

func aim(at:Vector3,point:Vector3) -> void:
	game.actor.position=at
	game.camera.position=Vector3.UP*(game.service_height() if game.held==18 else game.inspection_height())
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

const Act=preload("res://tests/action.gd")
func view(eye:Vector3,target:Vector3,label:String) -> void:
	game.hud.fade=0
	game.hud.toast.modulate.a=0
	game.camera.global_position=eye
	game.camera.look_at(target)
	await shot(label)

func rack(id:int) -> void:
	step(game.Parts.storage(id))

func clear(index:int) -> void:
	step(index)
	Act.store(game)

func capture() -> void:
	root.size=Vector2i(1280,720)
	var p:=game.profile
	p.path="user://arsenal.save"
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	p.credits=1300
	for id in [16,17,18,18,19,20]: p.buy(id)
	game.refresh()
	game.page=5
	game.terminal()
	await shot("02_shop")
	game.page=7
	game.terminal()
	await shot("03_controls")
	game.resume(game.Mode.SHOP)
	game.hud.workshop.hide()
	await view(Vector3(0,1.98,3.05),Vector3(0,1.4,5.58),"01_rack")
	await view(Vector3(-1.1,2.9,-1.59),Vector3(0,2.35,-.42),"04_hornet")
	clear(40)
	await view(Vector3(3.43,3.88,-4.25),Vector3(0,1.36,-.18),"05_empty")
	rack(18)
	game.hud.workshop.show()
	aim(Vector3(-2.2,0,-1.13),Vector3(0,2.52,-.33))
	await shot("06_preview")
	step(40)
	game.focus()
	await shot("07_mount")
	clear(40)
	rack(19)
	aim(Vector3(-1.9,0,1.6),Vector3(0,1.8,-.4))
	await shot("08_carry")
	step(40)
	game.hud.workshop.hide()
	await view(Vector3(3.2,3.1,-4.53),Vector3(0,1.3,-.24),"09_cannon")
	await view(Vector3(-1.21,2.93,-1.65),Vector3(0,2.4,-.64),"10_hammer")
	await view(Vector3(-2.39,1.34,5.16),Vector3(-2.08,1.14,5.58),"11_chip")
	rack(22)
	step(43)
	await view(Vector3(.69,2.98,.41),Vector3(0,2.55,-.24),"12_installed")
	for i in [41,42]:
		rack(20)
		step(i)
	await view(Vector3(0,2.48,-4.58),Vector3(0,1.41,-.14),"13_sides")
	await view(Vector3(-2.51,1.99,-1.1),Vector3(-1.39,1.5,-.17),"14_blizzard")
	clear(40)
	rack(21)
	step(40)
	await view(Vector3(-1.12,3.04,-1.53),Vector3(0,2.5,-.38),"15_hail")
	await view(Vector3(-3.3,3.38,-4.4),Vector3(0,1.35,-.21),"16_three")
	step(6)
	game.open_fleet()
	await shot("17_garage")
	game.resume(game.Mode.SHOP)
	game.camera.position=Vector3.UP*1.65
	game.actor.rotation=Vector3.ZERO
	game.board()
	game.launch()
	var r:=game.run
	r.spawn_delay=100.
	for j in 6:
		r.spawn(game.actor)
		r.bots.back().position=Vector3((j%3-1)*3.,0,8-3*int(j/3))
		r.bots.back()._animate(.016,5.)
	game.camera.rotation=Vector3.ZERO
	game.hud.fade=0
	r.guns.look=Vector2(0,-.06)
	game.view.outside=false
	game.view.update(.016,game.actor,game.camera,r.guns)
	for j in 30: r.guns.step(.016,r,game.actor)
	game.hud.battle(r,game.actor)
	await shot("18_aim")
	r.guns.trigger=2
	r.guns.step(.016,r,game.actor)
	r.guns.trigger=0
	game.fx.tick(.016,game.actor,0)
	game.hud.battle(r,game.actor)
	await shot("19_shotgun")
	r.guns.trigger=1
	r.guns.step(.016,r,game.actor)
	r.guns.trigger=0
	for j in 9:
		r.guns.step(.016,r,game.actor)
		game.fx.tick(.016,game.actor,0)
	game.hud.battle(r,game.actor)
	await shot("20_rocket")
	for j in 22:
		r.guns.step(.016,r,game.actor)
		game.fx.tick(.016,game.actor,0)
	game.hud.battle(r,game.actor)
	await shot("21_explosion")
	root.size=Vector2i(1920,1080)
	game.hud.battle(r,game.actor)
	await shot("22_hud_hd")
	game.finish(false)
	await physics_frame
	clear(40)
	rack(19)
	step(40)
	game.board()
	game.launch()
	r=game.run
	r.spawn(game.actor)
	r.bots[0].position=Vector3(0,0,8)
	r.bots[0]._animate(.016,5.)
	r.guns.look.y=-.065
	game.camera.rotation=Vector3.ZERO
	game.view.outside=false
	game.view.update(.016,game.actor,game.camera,r.guns)
	for j in 30: r.guns.step(.016,r,game.actor)
	r.guns.trigger=1
	r.guns.step(.016,r,game.actor)
	game.fx.tick(.016,game.actor,0)
	game.hud.battle(r,game.actor)
	await shot("27_cannon_hd")
	r.guns.trigger=0
	r.guns.toggle(0)
	r.spawn(game.actor)
	r.bots.back().position=Vector3(1,0,11)
	r.bots.back()._animate(.016,5.)
	for j in 60:
		r.guns.step(.016,r,game.actor)
		game.fx.tick(.016,game.actor,0)
		if r.guns.shots>=2: break
	game.hud.battle(r,game.actor)
	await shot("28_automatic_hd")
	# At fixed FPS a game timer can expire before the mixer releases the last voices.
	await process_frame
	game.queue_free()
	await process_frame
	var end:=Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<end: await process_frame
	print("CAPTURE OK")
	quit()
