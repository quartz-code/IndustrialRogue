extends SceneTree

const Game=preload("res://main.gd")
const Profile=preload("res://profile.gd")
const Parts=preload("res://parts.gd")
const Action=preload("res://tests/action.gd")
var game:Game
var path:="user://garage-%d.save"%Time.get_ticks_usec()
var failures:=0
var checks:=0

func _initialize() -> void:
	call_deferred("test")

func check(ok:bool,label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(label)

func load_game() -> void:
	game=Game.new()
	game.profile.path=path
	root.add_child(game)
	game.set_physics_process(false)
	await physics_frame

func press(key:Key,advance:=true) -> void:
	var event:=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	game._unhandled_input(event)
	if advance: Action.complete(game)

func aim(point:Vector3,position:Vector3,expected:int) -> void:
	game.actor.position=position
	game.camera.position.y=game.inspection_height()
	game.camera.look_at(point)
	game.focus()
	check(game.target==expected,"target %d, got %d from %s to %s"%[expected,game.target,position,point])

func hit(index:int,advance:=true) -> void:
	var front:=Vector3(0,0,-2.62)
	if index==7:
		aim(Vector3(0,1.76,-1.47) if game.profile.hood_open else Vector3(0,1.44,-1.91),front,7)
	elif index==5:
		aim(Vector3(.92,1.65,-.31),Vector3(2.74,0,-.31),5)
	elif index==6:
		aim(Vector3(4.5,1.44,1),Vector3(2.54,0,1),6)
	elif Parts.MOUNTS.has(index):
		var site:Dictionary=Parts.MOUNTS[index]
		var at:Vector3=site.pos
		if site.side=="wheel":
			front=Vector3(signf(at.x)*2.65,0,at.z)
		if site.side=="back":
			front=Vector3(at.x,0,3.18)
		aim(at,front,index)
	else:
		var id:=index if index<3 else index-16
		var point:=Parts.shelf(id)
		var pos:=Vector3(point.x,0,-3.85)
		if id<3: pos=Vector3(-2.54,0,point.z)
		if Parts.spec(id).kind=="wheel": pos=Vector3(3.79,0,point.z)
		aim(point,pos,index)
	press(KEY_E,advance)

func write(data:Dictionary) -> void:
	var f:=FileAccess.open(path,FileAccess.WRITE)
	f.store_var(data)
	f.close()

func migration() -> void:
	var original:={"v":1,"credits":275,"outings":12,"slots":[2,1],"owned":[true,true,true,true,true],"blueprint":true}
	write(original)
	var p:=Profile.new()
	p.path=path
	check(p.restore() and p.credits==275 and p.outings==12 and p.blueprint,"migrate progress")
	check(p.missing().is_empty() and p.slots==[2,1] and p.hull()==175 and p.owned[4],"migrate old kit")
	check(p.save(),"write upgraded profile")
	var data:Dictionary=FileAccess.open(path,FileAccess.READ).get_var()
	data.cars[0].mounted.fl=data.cars[0].mounted.rr
	write(data)
	check(not p.restore() and not p.save(),"reject duplicate serial without overwrite")
	path+=".new"

func test() -> void:
	migration()
	await load_game()
	var p:=game.profile
	check(p.missing().is_empty() and p.mounted==Parts.BASE and p.inventory().size()==10,"fresh standard kit")
	aim(Vector3(0,1.39,-1.75),Vector3(0,0,-6),-1)
	aim(Vector3(-4.3,1.41,2),Vector3(-6,0,2),-1)
	game.interact(8)
	check(not game.assembly.busy() and p.at(8)==3,"closed hood")
	hit(7)
	check(p.hood_open and game.hood.rotation.x>1.3,"open hood")
	hit(5)
	check(game.mode==Game.Mode.SHOP and "капот" in game.hud.toast.text,"blocked by hood")
	aim(Parts.MOUNTS[8].pos,Vector3(0,0,-2.61),8)
	press(KEY_E,false)
	game.assembly.animation.custom_step(.15)
	check(p.at(8)==3 and game.assembly.busy(),"no early commit")
	press(KEY_ESCAPE)
	check(p.at(8)==3 and game.held<0 and not game.assembly.busy(),"cancel demount")
	p.blocked=true
	hit(8)
	check(p.at(8)==3 and game.held<0 and game.objects.has(8),"rollback failed save")
	p.blocked=false
	hit(8)
	check(p.at(8)<0 and game.held==3,"remove motor")
	hit(9)
	check(p.at(9)==5 and game.held==3,"incompatible mount")
	game.queue_free()
	await process_frame
	await load_game()
	p=game.profile
	check(p.hood_open and game.held<0 and p.at(8)<0 and game.objects.has(19),"restart holding motor")
	hit(7)
	hit(5)
	check(game.mode==Game.Mode.SHOP and "Двигатель" in game.hud.toast.text,"missing motor")
	p.credits=500
	hit(6)
	press(KEY_TAB)
	press(KEY_2) # МК-II
	press(KEY_3) # Бронепанель
	press(KEY_TAB) # Радиаторы
	press(KEY_TAB) # Аккумуляторы
	press(KEY_2)
	press(KEY_TAB) # Колёса
	press(KEY_2)
	press(KEY_2) # Same frame, no second debit.
	press(KEY_ESCAPE)
	check(p.credits==281 and p.inventory().size()==17,"four purchases and no double debit")
	for id in [4,6,8,13,14,15,16]:
		check(game.objects.has(Parts.storage(id)),"physical delivery %d"%id)
	hit(20)
	hit(7)
	aim(Parts.MOUNTS[8].pos,Vector3(0,0,-2.61),8)
	press(KEY_E,false)
	game.assembly.animation.custom_step(.18)
	press(KEY_ESCAPE)
	check(game.held==4 and p.at(8)==-1 and game.assembly.carried.is_inside_tree(),"cancel installation")
	hit(8)
	check(is_equal_approx(p.speed(),21*pow(1550./1630,.35)) and is_equal_approx(p.stats(p.mounted).accel,21*1550./1630),"MK-II")
	for mount in [9,10]:
		hit(mount)
		press(KEY_Q)
		check(game.held<0 and p.at(mount)<0 and p.missing().size()==2,"remove internal part")
		hit(22 if mount==9 else 23)
		hit(mount)
	hit(7)
	for i in 4:
		hit(12+i)
		check(game.held==9+i and p.at(12+i)==-1 and not game.objects.has(9+i+16),"unique wheel removal")
		press(KEY_Q)
		hit(5)
		check(game.mode==Game.Mode.SHOP and Parts.MOUNTS[12+i].title in game.hud.toast.text,"missing wheel %d"%i)
		hit(25+i)
		hit(12+i,false)
		game.assembly.animation.custom_step(.40)
		var hub:Transform3D=game.assembly.finish
		var pose:Transform3D=game.assembly.moving.transform
		var gap:=pose.origin-hub.origin
		check(gap.x*hub.origin.x>0 and absf(gap.y)+absf(gap.z)<.001 and pose.basis.is_equal_approx(hub.basis),"wheel aligned outside hub %d"%i)
		check(p.at(12+i)<0 and game.held==9+i,"no early wheel commit %d"%i)
		Action.complete(game)
		check(p.at(12+i)==9+i,"reinstall wheel %d"%i)
		hit(12+i)
		press(KEY_Q)
		hit(29+i)
		hit(12+i)
	check(p.stats(p.mounted).grip==132,"sand handling")
	hit(24)
	hit(11)
	check(p.hull()==135,"armor")
	hit(11)
	press(KEY_Q)
	check(p.hull()==100,"remove armor")
	hit(24)
	hit(11)
	hit(0)
	hit(3)
	var k:=1550./1952
	check(is_equal_approx(p.speed(),27*pow(k,.35)) and p.missing().is_empty(),"old module plus MK-II")
	var loaded:=Profile.new()
	loaded.path=path
	check(loaded.restore() and loaded.mounted==p.mounted and p.inventory()==loaded.inventory() and loaded.credits==281,"reload upgraded car")
	hit(5)
	check(game.mode==Game.Mode.DRIVE,"ready to depart")
	if game.mode==Game.Mode.DRIVE:
		game.launch()
		game.drive(.25,1,1,false)
		check(is_equal_approx(game.speed,6.*k) and is_equal_approx(game.actor.rotation.y,.25*6.*k*tan(.52)/2.25*sqrt(1.32*k)),"motor and sand steering in motion")
		press(KEY_Q)
		press(KEY_F)
		check(game.run.reloads==[12.75,9.] and game.run.hp==135 and is_equal_approx(game.run.cooldown,.64),"battery, armor and radiator")
		game.finish(false)
		check(game.profile.mounted==loaded.mounted,"equipment after return")
	print("ASSEMBLY checks=",checks," failed=",failures)
	await create_timer(.3).timeout
	game.queue_free()
	await create_timer(.25).timeout
	quit(1 if failures>0 else 0)
