extends SceneTree

const Game=preload("res://main.gd")
const Profile=Game.Profile
const Run=Game.Run
const Parts=Game.Parts
const Action=preload("res://tests/action.gd")
const Spec=preload("res://net/spec.gd")
var checks:=0
var failures:=0
var boom:=0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func write(path:String,data:Dictionary) -> String:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_var(data)
	f.close()
	return FileAccess.get_sha256(path)

func fleet() -> void:
	var p:=Profile.new()
	p.path="user://legacy-arsenal.save"
	check(not p.buy(16),"insufficient")
	p.credits=1800
	check(p.buy_car() and p.set_style(2,Game.Livery.preset(4)),"second car")
	var token:="edf92090edf92090edf92090edf92090"
	check(p.settle(token,true,17,60,180.,150.,true),"prior receipt")
	var old:Dictionary=FileAccess.open(p.path,FileAccess.READ).get_var()
	old.v=3
	old.erase("automatic")
	old.erase("controls")
	old.inventory=old.inventory.filter(func(pair): return pair[1]!=18)
	for c in old.cars:
		for key in Parts.GUNS+Parts.CONTROLS: c.mounted.erase(key)
	var sha:=write(p.path,old)
	check(p.restore() and FileAccess.get_sha256(p.path+".v3.bak")==sha,"exact backup")
	check(p.credits==1610 and p.cars[2].style==Game.Livery.preset(4) and p.receipts.has(token) and p.outings==1 and p.blueprint,"preservation")
	check(p.restore() and p.counts(18).total==2 and p.cars[2].mounted.roof!=p.at(40),"starter once per car")
	var path:=p.path
	p.path="user://missing/arsenal.save"
	check(not p.buy(17) and p.credits==1610 and p.counts(19).total==0,"purchase rollback")
	p.path=path
	for product in [16,17,18,19,20,18]: check(p.buy(product),"purchase %d"%product)
	check(p.shelves()[20].size()==2 and p.shelves()[20][0]!=p.shelves()[20][1],"serials")
	check(not p.compatible(41,19) and not p.compatible(42,21) and p.compatible(43,22) and not p.compatible(44,22),"constraints")
	p.held=22
	check(p.commit_mount(43,22,false) and p.restore() and p.fire_modes()==0 and Spec.valid(Spec.snapshot(p)),"manual PT with installed chip")
	check(p.commit_mount(43,22,true),"PT unlink")
	p.held=-1
	check(p.commit_mount(40,18,true) and not p.missing().is_empty(),"disarmed")
	p.held=19
	check(p.commit_mount(40,19,false) and p.missing().is_empty(),"cannon")
	p.held=22
	p.path="user://missing/arsenal.save"
	check(not p.commit_mount(43,22,false) and p.held==22 and p.controls.is_empty() and p.at(43)==-1,"chip rollback")
	p.path=path
	check(p.commit_mount(43,22,false) and p.stats(p.mounted).mass==1655 and p.speed()<16,"controller mass")
	p.automatic[19]=true
	var before:=Spec.snapshot(p)
	check(p.commit_mount(40,19,true) and p.at(43)==-1 and p.held==19,"linked removal")
	var after:=Spec.snapshot(p)
	check(Spec.valid(after) and Spec.transition(before,after,Vector3.ZERO),"network removal")
	check(p.select_car(2) and p.shelves().has(19) and not p.shelves().has(22),"assembly storage")
	check(p.commit_mount(40,p.at(40),true),"remove second")
	p.held=19
	before=Spec.snapshot(p)
	check(p.commit_mount(40,19,false) and p.at(43)==22 and p.cars[1].mounted.roof<0,"transfer")
	check(Spec.transition(before,Spec.snapshot(p),Vector3.ZERO) and p.restore() and p.fire_modes()==1,"mode reload")
	check(p.commit_mount(43,22,true) and p.controls.is_empty() and p.automatic.is_empty(),"unlink")
	check(p.commit_mount(43,22,false) and p.restore() and p.at(43)==22,"reuse")
	var invalid:Dictionary=FileAccess.open(p.path,FileAccess.READ).get_var()
	invalid.controls[19]=20
	sha=write(path,invalid)
	check(not p.restore() and not p.save() and FileAccess.get_sha256(path)==sha,"bad link protected")

func assembly() -> void:
	var game:=Game.new()
	var p:=game.profile
	p.path="user://armory.save"
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame
	p.credits=300
	check(p.buy(17) and p.buy(20),"equipment")
	game.refresh()
	for index in [40,35,40,38,43,40]:
		var aim:Vector3
		if index<40:
			aim=Parts.shelf(index-16)
			game.actor.position=Vector3(aim.x,0,4)
		else:
			aim=Parts.MOUNTS[index].pos+Vector3.UP*(.16 if index==40 else .03)
			game.actor.position=Vector3(-1.92,0,-.8)
		game.camera.look_at(aim)
		game.focus()
		check(game.target==index,"aim %d got %d"%[index,game.target])
		if game.target!=index: break
		Action.use(game,index)
		if p.held==18: Action.store(game)
	check(p.held==19 and p.controls.get(19)==22,"physical removal")
	game.free()
	await create_timer(.35).timeout

func battle() -> void:
	seed(18)
	var body:=CharacterBody3D.new()
	root.add_child(body)
	var r:=Run.new()
	root.add_child(r)
	r.setup(Profile.new())
	var a:=r.guns
	a.configure({})
	r.spawn_delay=10.
	r.tick(.016,body)
	check(a.damage==0 and a.shots==0,"empty arsenal")
	a.configure(Parts.BASE)
	for i in 4:
		r.spawn(body)
		r.bots.back().hp=500
		r.bots.back().position=Vector3(0,0,-10-i*2)
	a.look.y=-.08
	check(not a.toggle(0) and not a.toggle(1),"no arbitrary automation")
	check(not a.sector(1,Vector3.RIGHT) and not a.sector(2,Vector3.LEFT) and not a.sector(0,Vector3.UP),"angles")
	check(not a.clear_path(0,Vector3(0,-1,-1)) and not a.clear_path(1,Vector3.RIGHT),"body")
	for i in 12: a.step(.016,r,body)
	check(a.shots==0,"starter waits for input")
	a.configure({roof=18,roof_ai=22})
	check(not a.stations[0].auto and a.toggle(0),"PT automation requires R and chip")
	var wall:=r.art.solid(r,Vector3(0,2,-5),Vector3(7,4,.5),Color.WHITE)
	await physics_frame
	for i in 15: a.step(.016,r,body)
	check(a.shots==0,"obstruction")
	wall.free()
	await physics_frame
	for i in 4: a.step(.016,r,body)
	check(a.shots==1 and a.damage==4 and a.stations[0].target==r.bots[0],"auto nearest")
	check(r.systems.energy<100 and r.systems.temperature>20,"energy and heat")
	a.configure({roof=19})
	var before:=a.damage
	for i in 65: a.step(.016,r,body)
	check(a.damage==before and not a.toggle(0),"no legacy or implicit attack")
	r.systems.energy=0
	a.trigger=1
	a.step(.016,r,body)
	check(a.damage-before==21+17+14 and r.bots[3].hp==500,"mechanical penetration")
	a.configure({roof=19,roof_ai=22})
	check(a.toggle(0) and a.stations[0].auto,"automation")
	a.step(.016,r,body)
	check(a.stations[0].status==3 and a.toggle(0),"power cut")
	r.systems.energy=100
	r.systems._update_modules()
	a.configure({roof=21})
	a.explosion.connect(func(_p): boom+=1)
	for i in 12: a.step(.016,r,body)
	check(a.rockets.size()==1,"moving rocket")
	before=a.damage
	for i in 50: a.step(.016,r,body)
	check(boom==1 and a.rockets.is_empty() and a.damage-before>62,"single blast and falloff")
	a.configure({roof=20,port=20,starboard=20})
	a.trigger=3
	before=a.shots
	var volley_start:=a.damage
	for i in 20: a.step(.016,r,body)
	check(a.shots==before+3,"simultaneous volley")
	# At ten metres all three guns point at a single line of targets. Only some pellets should land.
	check(a.damage-volley_start>0 and a.damage-volley_start<24*4,"independent spread and falloff")
	check(a.stations.all(func(g): return g.cycle==1),"both flanks and roof")
	a.configure({roof=19})
	r.cooldown=.32
	r.power=20
	r.reach=25
	before=a.damage
	for i in 8: a.step(.016,r,body)
	check(a.damage-before>=2*(42+34+28) and a.stations[0].delay<.28,"card scaling")
	a.configure({roof=19})
	a.stations[0].yaw=.24
	before=a.shots
	a.trigger=1
	a.step(.016,r,body)
	check(a.shots==before and a.stations[0].status==2,"no shot before alignment")
	a.trigger=0
	for i in 30: a.step(.016,r,body)
	check(a.shots==before+1,"tap survives short manual traverse once")
	a.stations[0].yaw=1.
	a.trigger=1
	a.step(.016,r,body)
	a.trigger=0
	for i in 30: a.step(.016,r,body)
	check(a.shots==before+1,"expired tap cannot fire later")
	r.cooldown=.64
	r.power=10
	a.look=Vector2(1.2,0)
	for code in [18,19,20,21]:
		a.configure({roof=code})
		a.trigger=0
		var idle:=a.shots
		for i in 40: a.step(.016,r,body)
		check(a.shots==idle and not a.stations[0].auto,"manual default %d"%code)
		r.systems.energy=100
		r.systems.temperature=20.
		a.trigger=1
		before=a.shots
		var times:=[]
		for frame in 150:
			var prior:=a.shots
			a.step(1./60.,r,body)
			if a.shots>prior: times.append(frame)
		check(a.shots-before>=[30,10,4,3][code-18],"held fire %d"%code)
		if code==19 and times.size()>=4:
			check(times[2]-times[1]<times[3]-times[2],"three-shot cadence")
		a.trigger=0
		before=a.shots
		for i in 70: a.step(1./60.,r,body)
		check(a.shots==before,"release %d"%code)
	r.seconds=26.
	r.spawn_delay=0.
	check(not r.waves(.25,body) and r.spawn_delay==0.,"breather")
	r.seconds=179.99
	check(r.waves(.02,body) and r.wave_number()==7,"seventh wave")
	r.seconds=36000.
	r.spawn(body,1.45)
	check(r.bots.back().hp==255,"packed health bounded")
	r.free()
	body.free()

# Run with the existing arsenal scenario. No input emulation or external saves.
func combined_modules() -> void:
	const Sight=preload("res://targeting.gd")
	for code:int in Parts.MODULES:
		var p:=Profile.new()
		p.path="user://module-%d-%d.save"%[code,Time.get_ticks_usec()]
		p.credits=500
		check(p.buy(Parts.spec(code).buy) and p.buy(20),"module and controller purchase")
		check(p.commit_mount(40,18,true),"free the roof")
		p.held=code
		check(not p.can_fit(41,code) and not p.can_fit(42,code),"roof only")
		check(p.commit_mount(40,code,false),"mount")
		p.held=22
		check(p.commit_mount(43,22,false) and p.restore() and p.at(40)==code and Spec.valid(Spec.snapshot(p)),"restore linked module")
		var body:=CharacterBody3D.new()
		root.add_child(body)
		var r:=Run.new()
		root.add_child(r)
		r.setup(p)
		r.spawn(body)
		var bot:Node3D=r.bots[0]
		bot.position=Vector3(0,0,-18)
		r.bots[0].hp=1000
		var guns:=r.guns
		var roof:=guns.stations[0]
		var spec:=Parts.spec(code)
		guns.look.y=-.044
		guns.trigger=2
		for i in 8: guns.step(1./60.,r,body)
		check(roof.ammo==spec.magazine and roof.secondary_ammo==spec.secondary.magazine-1,"independent secondary")
		guns.trigger=1
		guns.step(1./60.,r,body)
		check(roof.ammo==spec.magazine-1 and roof.secondary_delay>0.,"primary during secondary cooldown")
		guns.trigger=0
		guns.atgm_command(false)
		guns.atgm_command(false)
		for i in 70: guns.step(1./60.,r,body)
		check(roof.lock_state==Sight.State.READY and roof.missiles==Parts.ATGM.rounds,"early tap ignored")
		guns.atgm_command(true)
		check(roof.lock_state==Sight.State.IDLE and roof.lock_id==0,"cancel")
		# Use a distant moving target off the launch axis to exercise both phases.
		bot.position=Vector3(0,0,-55)
		guns.look=Vector2(.075,.025)
		guns.atgm_command(false)
		for i in 70: guns.step(1./60.,r,body)
		var origin:Vector3=Parts.MOUNTS[40].pos+Game.Turret.optic(code,roof.yaw)
		var optic:=Basis.from_euler(Vector3(roof.optic_pitch,roof.optic_yaw,0))*Vector3.FORWARD
		var launch:=Basis.from_euler(Vector3(roof.pitch if code==23 else 0.,roof.yaw,0))*Vector3.FORWARD
		check(roof.lock_state==Sight.State.READY and optic.angle_to(origin.direction_to(guns.center(bot)))<.001 and optic.angle_to(launch)>.05,"sight tracks independently")
		guns.atgm_command(false)
		guns.step(1./60.,r,body)
		check(roof.missiles==Parts.ATGM.rounds-1 and roof.lock_state==Sight.State.RELOAD,"confirmed launch")
		if guns.rockets.size()!=1:
			check(false,"expected a single guided round")
			r.free()
			body.free()
			continue
		var missile:=guns.rockets[0]
		var start:Vector3=missile.pos
		guns.atgm_command(true)
		guns.look.x=1.
		var hp:int=r.bots[0].hp
		var straight:=true
		var elapsed:=0.
		while elapsed<Parts.ATGM.straight_time-1.e-8:
			var dt:=minf(1./60.,Parts.ATGM.straight_time-elapsed)
			elapsed+=dt
			bot.position.x+=1.5*dt
			guns.step(dt,r,body)
			var expected:Vector3=start+launch*Parts.ATGM.velocity*elapsed
			straight=straight and missile.dir.is_equal_approx(launch) and missile.pos.distance_to(expected)<.001
		check(straight and guns.rockets.size()==1,"configured straight flight on launch axis at full speed")
		var smooth:=true
		for i in ceili(missile.left*60./Parts.ATGM.velocity)+1:
			if guns.rockets.is_empty(): break
			bot.position.x+=.025
			var previous:Vector3=missile.dir
			guns.step(1./60.,r,body)
			var turn:=previous.angle_to(missile.dir)
			if i==0: check(turn>0. and missile.dir.angle_to(missile.pos.direction_to(guns.center(bot)))>.01,"first turn is partial")
			smooth=smooth and turn<=guns.ATGM_TURN_RATE/60.+.00001 and missile.dir.is_normalized()
		check(smooth and r.bots[0].hp<hp and guns.rockets.is_empty(),"smooth pursuit of moving target after changing aim")
		# Let the clock expire through the normal update path. Neither an early
		# tap nor cancelling a lock should skip the delay or queue a new lock.
		guns.look.x=0.
		if roof.missile_delay>0.:
			guns.atgm_command(false)
			guns.atgm_command(true)
			var wait_left:float=roof.missile_delay
			guns.step(wait_left*.5,r,body)
			check(roof.lock_state==Sight.State.RELOAD and is_equal_approx(roof.missile_delay,wait_left*.5),"cooldown survives commands")
			guns.atgm_command(false)
			guns.step(wait_left*.5+.001,r,body)
		check(roof.lock_state==Sight.State.IDLE and roof.missile_delay==0. and roof.missiles==Parts.ATGM.rounds-1,"cooldown completion without extra shot")
		guns.atgm_command(false)
		for i in 70: guns.step(1./60.,r,body)
		check(roof.lock_state==Sight.State.READY,"reacquire")
		guns.atgm_command(false)
		r.bots.clear()
		bot.free()
		guns.step(1./60.,r,body)
		check(roof.lock_state==Sight.State.LOST and roof.missiles==Parts.ATGM.rounds-1,"vanished target cannot consume a round")
		r.free()
		body.free()

func exercise() -> void:
	fleet()
	await assembly()
	await battle()
	combined_modules()
	print("ARSENAL checks=",checks," failed=",failures)
	quit(int(failures>0))
