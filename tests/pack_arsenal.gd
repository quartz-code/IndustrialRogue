extends SceneTree
# Loaded by the Standard editor with --main-pack, never included in the export.
const Game=preload("res://main.gd")
var failed:=false

func _initialize() -> void:
	exercise.call_deferred()

func check(ok:bool,label:String) -> void:
	if not ok:
		failed=true
		push_error(label)

func use(game:Game,idx:int) -> void:
	game.interact(idx)
	if game.assembly.busy(): game.assembly.animation.custom_step(.8)

func exercise() -> void:
	if OS.get_environment("IR_PACK_TEST")!="1" or FileAccess.file_exists("user://profile.save"):
		quit(1)
		return
	check(ProjectSettings.get_setting("application/config/version")=="0.4.2.4","version")
	for model in ["hornet","hammer","blizzard","hail","mk1","ring","dock"]:
		check(load("res://assets/models/"+model+".res") is ArrayMesh,model)
	for path in ["surface","sky","assets/shaders/fit","assets/shaders/cabin","assets/shaders/ink"]:
		check(load("res://"+path+".gdshader") is Shader,path)
	var game:=Game.new()
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	for id in game.sound.CUES: check(game.sound.clips[id] is AudioStreamWAV,id)
	var p:=game.profile
	p.credits=500
	check(p.buy(17) and p.buy(20) and p.buy(18),"orders")
	game.refresh()
	use(game,40)
	game.put_back()
	game.assembly.animation.custom_step(.8)
	for idx in [35,40,38,43,36,41]: use(game,idx)
	check(p.at(40)==19 and p.at(41)==20 and p.at(43)==22,"mounted")
	game.board()
	game.launch()
	game.drive(.016,0,0,false)
	check(game.camera.get_cull_mask_value(2),"chase")
	game.weapon_key(KEY_V)
	game.drive(.016,0,0,false)
	check(not game.camera.get_cull_mask_value(2),"cockpit")
	game.weapon_key(KEY_V)
	var r:=game.run
	game.weapon_key(KEY_R)
	for tick in 240:
		game.combat(1./60)
		if tick%60==0: await physics_frame
	check(r.kills>0 and r.guns.shots>0,"solo auto")
	game.finish(false)
	check(p.restore() and p.outings==1 and p.fire_modes()==1 and p.at(43)==22,"saved")
	game.queue_free()
	await create_timer(.5).timeout
	if not failed: print("PACK ARSENAL PASS")
	quit(int(failed))
