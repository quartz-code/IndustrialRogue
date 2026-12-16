extends SceneTree

const Game=preload("res://main.gd")
const Action=preload("res://tests/action.gd")
var game:=Game.new()
var count:=0

func _initialize() -> void:
	call_deferred("capture")

func look(x:float,z:float,slot:int) -> void:
	game.actor.position=Vector3(x,0,z)
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(Game.Parts.MOUNTS[slot].pos)
	game.focus()
	if game.target!=slot: push_error("Unexpected focus %d"%game.target)

func shot(label:String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var filename:=OS.get_cmdline_user_args()[0].path_join(label+".png")
	if root.get_texture().get_image().save_png(filename)!=OK: push_error(filename)
	count+=1
	print(label)

func capture() -> void:
	seed(42)
	game.profile.path="user://eng-shot-%d.save"%Time.get_ticks_usec()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	game.profile.credits=270
	Action.use(game,6)
	game.change_page()
	game.change_page()
	await process_frame
	await shot("05_store")
	game.purchase(9)
	game.resume(Game.Mode.SHOP)
	game.profile.buy(5)
	game.refresh()
	Action.use(game,7)
	Action.use(game,8)
	Action.store(game)
	Action.use(game,20)
	look(.15,-2.74,8)
	await shot("01_engine")
	Action.use(game,8)
	Action.use(game,10)
	Action.store(game)
	Action.use(game,33)
	Action.use(game,10)
	look(.43,-2.36,10)
	await shot("02_cooler")
	Action.use(game,7)
	Action.use(game,0)
	Action.use(game,3)
	game.board()
	game.launch()
	await physics_frame
	game.combat(1./60)
	await process_frame
	game.run.use_ability(1,game.actor.position)
	game.combat(.1)
	await shot("03_hud")
	# Reproduce sustained full-load operation without waiting for a random wave.
	game.run.systems.control(1.,false,game.run.systems.spec.speed)
	game.run.field_tick(15.7,game.actor)
	for i in 3: game.run.spawn(game.actor)
	game.combat(.05)
	if game.run.systems.phase!=Game.Run.Engineering.Phase.HOT: push_error("Not overheated")
	await shot("04_hot")
	game.queue_free()
	await create_timer(.4).timeout
	print("CAPTURE OK ",count)
	quit(0 if count==5 else 1)
