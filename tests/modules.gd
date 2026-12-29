extends "res://tests/director_run.gd"
## Real shots from the seat for the first panel. Controlled rays then isolate
## the eight volumes, reaction to lost hardpoints, and shot continuation.
const Modules = preload("res://director/modules.gd")
const Regent = Lab.Field.Regent
const Boss = Lab.Field.Machine
var lab: Lab
var cam := Camera3D.new()
var heard: Array[String] = []

func capture(label: String, eye: Vector3, focus: Vector3) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	cam.make_current()
	cam.position = eye
	cam.look_at(focus)
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var filename := OS.get_cmdline_user_args()[0].path_join(label+".png")
	check(root.get_texture().get_image().save_png(filename)==OK,filename)

func centre(part: Modules.Part) -> Vector3:
	return part.mount.to_global(part.bounds.get_center())

func shoot(bot: Node3D, part: Modules.Part, direction: Vector3, amount: int) -> void:
	var target := centre(part)
	var f := lab.battle
	var pairs := f.guns.contacts(f.bots,target+direction*15.,target)
	if not check(not pairs.is_empty() and pairs[0][1]==bot,part.label+" contact"): return
	f.guns.hit(f,bot,amount,pairs[0][2])

func frames(n: int) -> void:
	for i in n: lab._physics_process(DT)

func guard_round(guard: Regent) -> void:
	var f := lab.battle
	var panel := guard.modules.parts[2]
	var eye := Vector3(-5.,3.2,32.)
	var focus := Vector3(0,2.1,22.4)
	var left := guard.special.exposed[0]
	lab.view.outside = false
	key(lab,KEY_F4)
	frames(52)
	check(guard.special.shield>.75 and heard.has("shield"),"artillery deploys armour")
	var initial := guard.hp
	for i in 30:
		var aim := lab.actor.to_local(centre(panel))-Chassis.ZENIT.eye
		f.guns.look = Vector2(atan2(-aim.x,-aim.z),asin(aim.normalized().y))
		f.guns.taps = 1
		frames(1)
		if panel.hp<panel.capacity: break
	check(panel.hp>0 and panel.hp<panel.capacity and lab.titles.part_hp==panel.hp,"PT-7 hits deployed plate")
	check(f.guns.damage==initial-guard.hp,"report hull transfer only")
	await capture("01-armour",eye,focus)
	shoot(guard,panel,guard.basis.z,32)
	check(not panel.active() and left.visible and guard.special.intact[1],"only breached side opens")
	check(guard.deflect(guard.to_global(Vector3(1.,1.,4.)),100)==35,"other side keeps shield")
	frames(10)
	await capture("02-breach",eye,focus)
	var debris := lab.exhaust.debris
	if check(debris.pieces.size()==1,"detached panel"):
		var position := debris.pieces[0].position
		key(lab,KEY_ESCAPE)
		frames(15)
		check(lab.foley.paused and debris.pieces[0].position==position,"pause freezes debris and sound")
		key(lab,KEY_ESCAPE)
		frames(1)
		check(not lab.foley.paused and debris.pieces[0].position!=position,"resume")
	var hit := guard.intersection(left.global_position+Vector3.BACK*14.,left.global_position)
	check(guard.special.open_core(hit),"exposed port wins over frontal hull")
	initial = guard.hp
	f.guns.hit(f,guard,20,hit)
	check(initial-guard.hp==33,"weak point multiplier")
	frames(17)
	await capture("03-engine",eye,focus)
	# Drop a launcher during a barrage. No ghost launches, but a projectile
	# already above the yard must finish its flight.
	for i in 60:
		if guard.special.shells[0].visible: break
		frames(1)
	check(guard.special.shells[0].visible,"first artillery shell airborne")
	for i in 2:
		var part := guard.modules.parts[i]
		shoot(guard,part,-part.mount.global_basis.z.normalized(),40)
		check(not part.active() and guard.cannon.damage==13*(1-i),"disable Regent gun %d"%i)
	frames(7)
	check(guard.special.shells[0].visible and not guard.special.markers[2].visible,"in-flight shell only")
	frames(112)
	check(heard.count("howitzer")==1 and guard.special.shield==0.,"no phantom artillery")
	guard.drill(0)
	guard._choose_attack(21.)
	check(not guard.shooting and guard.requested<0,"disarmed Regent keeps driving")

func director_round(boss: Boss) -> void:
	var f := lab.battle
	boss.position = Vector3(0,0,-12)
	var parts := boss.modules.parts
	var eye := Vector3(11,10,14)
	var focus := Vector3(0,9,-10)
	check(not parts[2].active(),"stowed boosters have no hit volume")
	boss.volley_due = true
	frames(52)
	check(boss.shooting,"quartz attack primed")
	shoot(boss,parts[0],Vector3.BACK,35)
	frames(4)
	await capture("04-quartz",eye,focus)
	shoot(boss,parts[0],Vector3.BACK,40)
	frames(14)
	check(boss.tuning().damage==9 and not parts[0].active() and parts[1].active(),"half volley")
	await capture("05-recoil",eye,focus)
	shoot(boss,parts[1],Vector3.BACK,72)
	check(not boss.shooting and not boss.quartz.visible and boss.modules.gun_count()==0,"interrupt charge")
	boss.drill(0)
	check(boss.requested==Boss.Special.Move.NONE,"no claw drill on a disarmed rig")
	boss.change(3,false)
	for i in 61:
		boss.advance(DT,lab.actor.position,Vector3.ZERO,0.,lab.actor)
		lab.exhaust.update_machine(DT,boss)
	boss._prepare(lab.actor.position,Vector3.ZERO)
	var promised := boss.goal
	check(parts[2].active() and boss._dash_limit()==37.,"overdrive unfolds")
	var rear := Vector3(16,16,-35)
	var aim := Vector3(0,10,-10)
	lab.titles.display(f.seconds,.29,3,boss.hint)
	await capture("06-turbines",rear,aim)
	for i in 2:
		var part := parts[i+2]
		shoot(boss,part,part.mount.global_basis.z.normalized(),48)
		check(not part.active() and boss._dash_limit()==28.-9.*i,"shorter next dash")
		check(boss.goal==promised,"promised dash unchanged")
		if i==0:
			for j in 17:
				boss.advance(DT,lab.actor.position,Vector3.ZERO,0.,lab.actor)
				lab.exhaust.update_machine(DT,boss)
			lab.titles.display(f.seconds+.3,.29,3,boss.hint)
			await capture("07-booster",rear,aim)
	boss._prepare(lab.actor.position,Vector3.ZERO)
	check(boss.goal.distance_to(boss.start)<=19.01,"depleted drive range")
	for i in 245: lab.exhaust.tick(DT,boss,0.)
	check(lab.exhaust.debris.pieces.is_empty(),"debris expires")

func exercise() -> void:
	seed(812)
	lab = Lab.new()
	lab.trial = Lab.Field.Trial.SUCCESSION
	root.add_child(lab)
	lab.world.add_child(cam)
	cam.fov = 53.
	lab.set_physics_process(false)
	await physics_frame
	lab.battle.cue.connect(func(id: String,_p: Vector3,_db: float): heard.append(id))
	key(lab,KEY_SPACE)
	var f := lab.battle
	await guard_round(f.opponent)
	f.strike(f.opponent,Vector3.ZERO,9999)
	frames(1)
	key(lab,KEY_SPACE)
	await director_round(f.director)
	check(lab.foley.voices.size()==lab.foley.LIMIT,"bounded voices")
	for voice in lab.foley.voices: check(voice.bus=="SFX","uses effects bus")
	lab.score.stop()
	lab.foley.stop()
	lab.queue_free()
	await create_timer(.35).timeout
	print("MODULES checks=",checks," failed=",failures)
	quit(int(failures>0))
