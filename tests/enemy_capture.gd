extends SceneTree

const Game=preload("res://main.gd")
const Yard=preload("res://models/scrapyard.gd")
const DT:=1./60.
var app:=Game.new()
var output:String
var frame_index:=0

func _initialize() -> void:
	exercise.call_deferred()

func exercise() -> void:
	output=OS.get_cmdline_user_args()[0]
	root.size=Vector2i(1280,720)
	root.add_child(app)
	app.set_physics_process(false)
	await physics_frame
	app.board()
	app.launch()
	app.hud.fade=0
	var r:=app.run
	r.spawn_delay=90.
	r.attack_delay=90.
	for i in 16: await process_frame
	for take in 3:
		if take<2: app.weapon_key(KEY_V)
		if take>0: r.guns.look=Vector2(.44,-.45)
		if take==2:
			r.guns.look=Vector2(2.24,-.39)
			app.view.distance=11.
		r.spawned=0 if take==0 else 3
		r.spawn(app.actor)
		var b:Game.Run.Bot=r.bots.back()
		b.position=Yard.on_ground(app.actor.position+[Vector3(0,0,-6.45),Vector3(-7.3,0,-1.7),Vector3(-8.8,0,0)][take])
		var before:=r.hp
		for i in (84 if take==0 else 114):
			await physics_frame
			app.drive(DT,1. if take==2 and i>=8 else 0.,0.,false)
			app.combat(DT)
			if i%3: continue
			await process_frame
			RenderingServer.force_draw()
			var img:=root.get_texture().get_image()
			var labels:Array=[{21:"01_drone",33:"02_dash",42:"03_impact"},{39:"04_charge",63:"05_ram",75:"06_hit"},{72:"07_evade",99:"08_miss"}]
			if labels[take].has(i):
				var tag:String=labels[take][i]
				print(tag," phase=",b.phase," hp=",r.hp)
				if img.save_png(output.path_join(tag+".png"))!=OK: quit(1);return
			if img.save_jpg(output.path_join("clip%03d.jpg"%frame_index),.94)!=OK: quit(1);return
			frame_index+=1
		if before-r.hp!=[10,18,0][take]:
			push_error("unexpected damage %d"%(before-r.hp))
			quit(1)
			return
		r.bots.clear()
		b.free()
	app.sound.garage()
	app.queue_free()
	await create_timer(.5).timeout
	print("CAPTURE OK")
	quit()
