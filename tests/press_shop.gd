extends "res://tests/foundry.gd"
const Shop = preload("res://director/press_shop.gd")

func look(label: String, eye: Vector3, focus: Vector3, angle := 56.) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	game.shot.make_current()
	game.shot.fov = angle
	game.shot.position = eye
	game.shot.look_at(focus)
	game.titles.canvas.hide()
	game.hud.hide()
	await capture(label)
	game.camera.make_current()
	game.hud.show()
	game.titles.canvas.show()

func sensors() -> void:
	var shop := Shop.new()
	var centre := Vector3(0,0,Plant.LANES[0])
	var off := centre+Vector3.BACK*(Shop.SENSOR+.3)
	var alerts: Array[int] = []
	var hits: Array[int] = []
	shop.warning.connect(func(i: int,_p: Vector3): alerts.append(i))
	shop.hit.connect(func(i: int,_p: Vector3,car: bool,bot: bool):
		if car and not bot: hits.append(i))
	# Stand at the gate and then skirt the sensor during an entire traverse.
	for i in 420:
		var car := centre+Vector3.RIGHT*Shop.HOME if i<60 else off
		shop.advance(DT,car,off+Vector3.UP*6.,true)
	check(alerts.is_empty() and shop.x>25.,"no drop at loading gate or on glancing passes")
	shop.reset(true)
	for i in 240:
		shop.advance(DT,centre,Shop.CENTRES[0],true)
		if shop.timer[Shop.CRANE]>0.: break
	var x := shop.x
	check(alerts==[Shop.CRANE] and absf(x)<=Shop.SENSOR and shop.danger==Shop.CRANE,"driver alone trips sensor, walker alone cannot trip bed")
	for i in 98: shop.advance(DT,centre,Shop.CENTRES[0],true)
	check(hits.is_empty() and shop.x==x and not shop.loaded,"warning precedes contact and carriage stays braked")
	for i in 90: shop.advance(DT,centre,Shop.CENTRES[0],true)
	check(hits==[Shop.CRANE] and alerts.size()==1,"one contact per load")
	# A walker crossing diagonally should be detected just as it reaches the lane.
	shop.reset(true)
	alerts.clear()
	for i in 240:
		var body := centre+Vector3(0,6.35,4.5*(i*DT-3.34))
		shop.advance(DT,off,body,true)
		if shop.timer[Shop.CRANE]>0.: break
	check(alerts==[Shop.CRANE] and absf(shop.x)<=Shop.SENSOR,"walker can trigger a moving trolley on approach")

func cutoff() -> void:
	# The motor brake holds steel before release, never after. The camera
	# and the slide of the car have no bearing on the locked impact point.
	for rate in [30,60,120]:
		var shop := Shop.new()
		var dt := 1./float(rate)
		var marks: Array[Vector3] = []
		var caught: Array[bool] = []
		shop.hit.connect(func(_i: int,p: Vector3,car: bool,bot: bool):
			marks.append(p)
			caught.append(car or bot))
		var driver := Vector3(12,0,23)
		var body := Vector3(0,6.35,7)
		for j in 2:
			shop.reset(true)
			for i in 4*rate:
				shop.advance(dt,driver,body,true)
				if shop.timer[Shop.CRANE]>0.: break
			check(shop.timer[Shop.CRANE]==Shop.RELEASE and absf(shop.x)<=Shop.SENSOR,"crane locks on walker at %d Hz"%rate)
			var mark := shop.point(Shop.CRANE)
			for i in rate*(j+1)/2: shop.advance(dt,driver,body,true)
			for i in rate*2: shop.advance(dt,driver,Vector3(0,6.35,20),false)
			if j==0:
				check(shop.loaded and marks.is_empty() and is_equal_approx(shop.x,mark.x),"power cut cancels uncommitted drop")
				shop.advance(dt,driver,Vector3(0,6.35,20),true)
				check(shop.x>mark.x and shop.timer[Shop.CRANE]==0.,"restored trolley can resume without a stale lock")
			else:
				check(not shop.loaded and marks==[mark] and caught==[false] and shop.shatter>1.,"released load respects gravity and misses a moving target")

func exercise() -> void:
	sensors()
	cutoff()
	seed(812)
	change_scene_to_file("res://director/workshop13.tscn")
	await scene_changed
	game = current_scene as Trial
	game.set_physics_process(false)
	await physics_frame
	var f := game.battle
	var k := f.boss
	var shop := f.shop
	var hits: Array[int] = []
	shop.hit.connect(func(i: int,_p: Vector3,_car: bool,_bot: bool): hits.append(i))
	step(10)
	check(shop.timer.max()==0. and shop.ride==0.,"opening safe")
	tap(KEY_SPACE)
	step(15)
	tap(KEY_G)
	check(shop.timer.max()==0. and shop.covers(0,k.position),"G and standing walker cannot activate equipment")
	# Touch the first bed, then leave the walker inside its footprint.
	place(Shop.CENTRES[0]+Vector3.RIGHT*4.)
	step(1)
	check(shop.timer[0]==Shop.AUTO and shop.zones[0].w>0.,"entering bed arms a timed stroke")
	place(Vector3(0,0,22))
	step(52)
	var lock := shop.timer[0]
	tap(KEY_ESCAPE)
	var frozen := shop.x
	step(60)
	check(shop.timer[0]==lock and shop.x==frozen,"pause freezes moving and armed equipment")
	tap(KEY_ESCAPE)
	step(49)
	check(k.winding_up and k.rig.opening>.2,"volley winds up under descending press")
	await capture("01-counter")
	await look("02-ram",Vector3(19,5.4,18),Vector3(-1,7.,-4.))
	step(19)
	check(hits==[0] and k.hp==k.hull-Shop.DAMAGE[0],"press contacts exactly once")
	check(k.stagger>2. and not k.winding_up and k.cycle==0. and k.rig.hit_reaction>.85,"press interrupts volley and compresses struts")
	check(not k.dots[0].visible and k.damage_at(k.position,20)==31,"warning clears and exposed core takes bonus damage")
	await look("03-contact",Vector3(19,5.4,18),Vector3(-1,7.,-4.))
	await look("04-pilot",k.rig.pod.global_position+Vector3(2.,.84,10.6),k.rig.pod.global_position,43.)
	step(62)
	check(k.rig.hit_reaction==0. and shop.height(0)==15. and f.hp==f.max_hp,"rebound without phantom fire")
	k.crash.emit(Shop.CENTRES[0],3.)
	check(shop.timer[0]==0. and shop.cooldown[0]>9.,"impact cannot bypass press cooldown")
	# Let the moving bridge meet the walker. A fixed target remains behind
	# while the tractor and loose parts continue to move.
	place(Vector3(12,0,31))
	step(119)
	tap(KEY_F1)
	for i in 240:
		step(1)
		if shop.timer[Shop.CRANE]>0.: break
	check(shop.timer[Shop.CRANE]==Shop.RELEASE and absf(shop.x)<Shop.SENSOR,"walker trips loaded crane during a real approach")
	await look("05-bridge",Vector3(21.,10.,28.),Vector3(-1.,10.,5.),56.)
	var aim := shop.x
	step(63)
	check(not shop.loaded and shop.x==aim and shop.cargo.y<Shop.TRAVEL,"magnet releases above fixed point")
	await look("06-drop",Vector3(14.,9.,25.),Vector3(0.,9.,5.))
	step(39)
	check(hits==[0,2] and k.hp==k.hull-Shop.DAMAGE[2] and f.plant.halted[0]>2.8,"bundle hits walker and trips feed")
	check(game.presses.scrap[0].visible and shop.contact[Shop.CRANE]>k.FLOOR,"loaded beams break above the chassis")
	step(12)
	await look("07-impact",Vector3(14.,9.,25.),Vector3(0.,9.,5.))
	k.stun = 40.
	var before := f.hp
	place(Shop.CENTRES[1])
	step(61)
	check(shop.danger==1 and shop.timer[1]>.8,"second bed responds to vehicle")
	await capture("08-warning")
	place(Vector3(-12,0,32))
	step(61)
	check(hits==[0,2,1] and f.hp==before,"clear the painted edge to evade")
	await look("09-stamp",Vector3(14.,6.,45.),Vector3(0,6.,32.))
	step(267)
	check(shop.loaded and shop.cargo.y<Shop.TRAVEL and is_equal_approx(shop.x,Shop.HOME),"trolley reloads at feed gate")
	step(285)
	check(shop.ready(Shop.CRANE) and shop.loaded and shop.x>Shop.HOME,"carriage back in service")
	tap(KEY_F1)
	place(Shop.CENTRES[1])
	step(120)
	check(f.hp==f.max_hp-Shop.DRIVER[1],"remaining under shoe takes one hit")
	tap(KEY_F1)
	tap(KEY_Q)
	step(120)
	check(f.hp==f.max_hp and hits.count(1)==3,"shield blocks contact without stopping the ram")
	tap(KEY_F3)
	step(162)
	check(not shop.power and shop.zones[1].w< -1. and shop.ride==0. and hits.size()==5,"cut power disables sensors and drive")
	place(Plant.PADS[0])
	step(608)
	check(f.plant.restored() and shop.power and shop.ride>0.,"grid repair restores crane during the hunt")
	tap(KEY_F1)
	game.battle.boss.crash.emit(Shop.CENTRES[1],3.)
	check(shop.timer[1]>1.9,"a missed salvo can trip the bed")
	step(127)
	check(hits.count(1)==4 and shop.cooldown[1]>0.,"shell trips a single stroke")
	# The final blow must use the same escape and reward guard as a weapon.
	k.position = Shop.CENTRES[1]+Vector3.UP*k.FLOOR
	k.stun = 0.
	place(Vector3(12,0,14))
	tap(KEY_F4)
	k.hp = 80
	place(Shop.CENTRES[1]+Vector3.LEFT*4.)
	step(1)
	check(k.stage==4 and shop.timer[1]==Shop.AUTO,"fourth phase plate armed by car")
	place(Vector3(0,0,47))
	step(123)
	check(f.completed and f.kills==1 and game.finale>0. and not game.presses.visible,"machine finisher starts winch once")
	step(185)
	check(game.ended and not FileAccess.file_exists(game.profile.path),"reserve equipment grants no outing rewards")
	unload_current_scene()
	game = null
	await create_timer(.55).timeout
	print("PRESS_SHOP checks=",checks," failed=",failures)
	quit(int(failures>0))
