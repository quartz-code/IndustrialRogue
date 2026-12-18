extends SceneTree

const Game=preload("res://main.gd")
const Parts=Game.Parts
const Action=preload("res://tests/action.gd")
var game:Game
var path:="user://lift-%d.save"%Time.get_ticks_usec()
var failures:=0
var checks:=0

func _initialize() -> void:
	call_deferred("test")

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func spawn() -> void:
	game=Game.new()
	game.profile.path=path
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame

func align_parts() -> void:
	var y:=game.car.position.y
	var hit:CollisionShape3D=game.car.get_child(0)
	check(is_equal_approx(hit.global_position.y,y+1.),"collision height")
	check(is_equal_approx(game.lift.pads.position.y,y),"saddle height")
	check(game.hood.global_position.is_equal_approx(Parts.HINGE+Vector3.UP*y),"hinge height")
	check(game.objects[8].global_position.is_equal_approx(Parts.MOUNTS[8].pos+Vector3.UP*y),"mount height")
	check(game.objects[0].global_position.is_equal_approx(Parts.shelf(0)),"stationary shelf")

func test() -> void:
	var existing:=Game.Profile.new()
	existing.path=path
	existing.credits=220
	# v0.3.1 fixture with no optional history.
	var f:=FileAccess.open(path,FileAccess.WRITE)
	for k in Parts.GUNS+Parts.CONTROLS: existing.mounted.erase(k)
	existing.stock.erase(18)
	f.store_var({"v":2,"mounted":existing.mounted,"inventory":existing.inventory(),"hood":false,
		"owned":existing.owned,"credits":existing.credits,"outings":4,"blueprint":false})
	f.close()
	await spawn()
	check(not game.profile.blocked and game.profile.outings==4 and game.profile.removed.is_empty(),"original v2 loads")
	check(is_zero_approx(game.car.position.y) and not game.lift.busy(),"full kit at rest")
	game.interact(12)
	game.assembly.animation.custom_step(.17)
	game.assembly.cancel(game)
	check(game.profile.at(12)==9 and not game.lift.raised,"cancel first removal")
	game.profile.blocked=true
	Action.use(game,12)
	check(not game.lift.raised and game.profile.at(12)==9,"failed write leaves car grounded")
	game.profile.blocked=false
	game.interact(12)
	game.assembly.animation.custom_step(.65)
	check(game.lift.busy() and game.lift.raised,"lift starts only after commit")
	game.lift.motion.custom_step(.24)
	check(game.car.position.y>0 and game.car.position.y<Game.Lift.RISE,"stroke is continuous")
	align_parts()
	game.lift.motion.custom_step(.72)
	Action.store(game)
	Action.use(game,13)
	check(game.profile.at(13)<0 and not game.lift.busy(),"no duplicate lift")
	game.queue_free()
	await process_frame
	await spawn()
	check(is_equal_approx(game.car.position.y,Game.Lift.RISE) and not game.lift.busy(),"load lifted without replay")
	align_parts()
	game.actor.position=Vector3(-2.39,0,-1.15)
	game.camera.look_at(game.car.to_global(Parts.MOUNTS[12].pos)+Vector3.UP*.37)
	game.focus()
	check(game.target==12,"ray uses raised socket")
	Action.use(game,7)
	game.actor.position=Vector3(0,0,-3.48)
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(game.car.to_global(Parts.MOUNTS[8].pos))
	game.focus()
	check(game.target==-1,"front sill hides motor on elevated car")
	game.actor.position.z=-2.62
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(game.car.to_global(Parts.MOUNTS[8].pos))
	game.focus()
	check(game.target==8,"look over sill from inspection height")
	Action.use(game,7)
	game.actor.position=Vector3(-2.39,0,-1.15)
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(game.car.to_global(Parts.MOUNTS[12].pos))
	Action.use(game,25)
	game.focus()
	check(game.objects[12].visible and not game.objects[13].visible,"only focused preview visible")
	game.put_back()
	game.focus()
	check(not game.objects[12].visible,"hide preview during return")
	game.assembly.cancel(game)
	game.focus()
	check(game.objects[12].visible,"preview recovers after cancel")
	Action.use(game,12)
	check(game.lift.raised,"three wheels stay supported")
	Action.use(game,26)
	game.interact(13)
	game.assembly.animation.custom_step(.16)
	game.assembly.cancel(game)
	check(game.assembly.carried.position.is_equal_approx(game.assembly.rest(game.camera)),"cancel restores local pose")
	check(game.held==10 and game.lift.raised and game.profile.at(13)==-1,"cancel last wheel")
	game.interact(13)
	game.assembly.animation.custom_step(.7)
	check(game.lift.busy() and not game.lift.raised,"last wheel starts descent")
	game.board()
	check(game.mode==Game.Mode.SHOP,"boarding waits for lift")
	game.lift.motion.custom_step(.7)
	check(is_zero_approx(game.car.position.y),"descent completes")
	align_parts()
	check(game.profile.buy(5) and game.profile.buy(7),"buy comparison parts")
	Action.use(game,7)
	Action.use(game,8)
	Action.store(game)
	game.queue_free()
	await process_frame
	await spawn()
	var ui:=game.hud.workshop
	ui.clear_detail()
	ui.describe(game.profile,4,8,false)
	check(ui.rows[0].before==16 and is_equal_approx(ui.rows[0].after,21*pow(1550./1630,.35)) and ui.rows[1].before==15 and is_equal_approx(ui.rows[1].after,21*1550./1630),"previous motor across restart")
	Action.use(game,20)
	check(game.assembly.carried.scale.x>.6 and game.assembly.carried.position.x>0,"motor carry scale")
	Action.use(game,8)
	ui.clear_detail()
	ui.describe(game.profile,4,8,true)
	check(ui.rows[0].before==16 and is_equal_approx(ui.rows[0].after,21*pow(1550./1630,.35)),"mounted replacement vs previous")
	Action.use(game,9)
	Action.store(game)
	ui.clear_detail()
	ui.describe(game.profile,6,9,false)
	check(ui.rows[0].before==17 and ui.rows[0].after==12.75 and ui.rows[0].change>0,"lower cooldown improves")
	Action.use(game,22)
	Action.use(game,9)
	Action.use(game,7)
	game.board()
	check(game.mode==Game.Mode.DRIVE,"departure after lift")
	print("LIFT checks=",checks," failed=",failures)
	await create_timer(.3).timeout
	game.queue_free()
	await create_timer(.2).timeout
	quit(1 if failures>0 else 0)
