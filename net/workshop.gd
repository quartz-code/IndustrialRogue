extends Node
const Spec=preload("res://net/spec.gd")
const Depot=preload("res://models/depot.gd")
var session
var game
var slot:int
var bays:Array[Node3D]=[]
var cabin:=false
var panel:=false
var banner:Label
var next_check:=0
var inspect:=""
var before:=Transform3D.IDENTITY

func setup(host,network) -> void:
	game=host
	session=network
	slot=session.members[session.local_id].slot
	session.sent=session.members[session.local_id].car
	hangar()
	session.changed.connect(sync)
	banner=game.hud.label(game.hud,"",17,game.art.WHITE)
	banner.position=Vector2(385,18)
	banner.size=Vector2(510,42)
	banner.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var frame:=StyleBoxFlat.new()
	frame.bg_color=Color("151923e6")
	frame.border_width_bottom=3
	frame.border_color=Spec.COLORS[slot]
	banner.add_theme_stylebox_override("normal",frame)
	game.hud.workshop.bay=slot+1
	sync()

func hangar() -> void:
	var a=game.art
	var hall:Node3D=a.group(game.world,Vector3(7,0,7)-Spec.BAYS[slot])
	var floor_body:Node3D=a.solid(hall,Vector3(0,-.2,0),Vector3(28,.4,28),a.STEEL)
	a.surface(floor_body.get_child(0),Color("958775"),"concrete")
	a.box(hall,Vector3(0,6.6,0),Vector3(28,.3,28),a.INK)
	for s in [-1,1]:
		a.solid(hall,Vector3(14*s,3,0),Vector3(.4,7,28),a.STEEL)
		a.solid(hall,Vector3(0,3,14*s),Vector3(28,7,.4),a.INK)
		var sign_node:Label3D=a.sign3(hall,Vector3(0,3.8,13.55*s),"ЗЕНИТ   /   СБОРОЧНЫЙ ЦЕХ    04",a.WHITE,.012)
		if s==1: sign_node.rotation.y=PI
		for i in [-10,-5,0,5,10]:
			a.box(hall,Vector3(i,3,13.67*s),Vector3(.4,6,.29),a.STEEL)
			a.box(hall,Vector3(13.68*s,3,i),Vector3(.25,6,.38),a.INK)
			a.box(hall,Vector3(13.5*s,1.3,i),Vector3(.26,2.6,.48),a.GOLD)
		for i in [-7,7]:
			Depot.poster(hall,Vector3(i,3.4,13.58*s),PI if s==1 else 0.)
			a.box(hall,Vector3(i,2.2,13.72*s),Vector3(7,4.4,.09),a.STEEL)
	for i in 4:
		var b:=preload("res://net/bay.gd").new()
		bays.append(b)
		game.world.add_child(b)
		b.setup(a,i,slot)
		Depot.batch(a,b,&"station")
		var lamp:=OmniLight3D.new()
		b.add_child(lamp)
		lamp.position=Vector3(-1,4,2)
		lamp.omni_range=10
		lamp.light_energy=2.
		lamp.light_color=Color("ffe5c4")
		for z in [-5,0,5]:
			a.box(b,Vector3(0,6.13,z),Vector3(14,.46,.54),a.STEEL)
			a.box(b,Vector3(0,5.87,z),Vector3(8,.08,.28),a.MINT)
		a.solid(b,Vector3(-4.4,.51,0),Vector3(1.4,1.02,6),a.INK)
		a.solid(b,Vector3(-5.1,1.65,0),Vector3(.18,3.3,6),a.STEEL)
		a.sign3(b,Vector3(-4.88,2.85,0),"ОСНАСТКА  /  %02d"%(i+1),a.WHITE,.005).rotation.y=PI/2
		a.solid(b,Vector3(4.5,.9,1),Vector3(1.35,1.8,1.3),a.GOLD)
		a.box(b,Vector3(4.5,1.42,1),Vector3(1.45,.94,1.45),a.INK)
		a.sign3(b,Vector3(3.71,1.5,1),"СНАБЖЕНИЕ\n[ E ]" if slot==i else "ПОСТ  %02d"%(i+1),a.MINT,.003).rotation.y=-PI/2
		a.sign3(b,Vector3(4.5,1.5,1.78),"ЗН  /  %02d"%(i+1),a.MINT,.0036)
		if i!=slot:
			a.solid(b,Vector3(-4.3,.49,-5.64),Vector3(5.52,.98,1.06),a.INK)
			a.solid(b,Vector3(5.99,1.438,-3.641),Vector3(.126,2.87,5.44),a.INK)
			for y in [.082,1.432,2.781]: a.box(b,Vector3(5.52,y,-3.641),Vector3(.91,.102,5.44),a.STEEL)

func sync() -> void:
	var taken:=[]
	for m:Dictionary in session.members.values():
		taken.append(m.slot)
		bays[m.slot].sync(m)
	for i in 4:
		if i not in taken: bays[i].reset(i)
	banner.text="ПОСТ %02d    /    Tab   Комната    •    %d из %d"%[slot+1,taken.size(),session.capacity]
	if all_ready(): banner.text="Экипаж готов к выезду     /     Tab   Комната"
	if panel: show_panel()

func all_ready() -> bool:
	return session.members.size()>1 and session.members.values().all(func(m): return m.ready)

func commit() -> void:
	var state:=Spec.snapshot(game.profile,cabin)
	if state!=session.sent: session.submit(state)

func _process(_delta:float) -> void:
	if not game.actor or session.stopping: return
	var busy:bool=game.assembly.busy() or game.hood_busy or game.lift.busy()
	var walk:bool=game.mode==game.Mode.SHOP
	session.motion(game.actor.position,Vector2(game.actor.rotation.y,game.camera.rotation.x),game.actor.velocity if walk else Vector3.ZERO,busy)
	banner.visible=walk or (cabin and not panel)
	var now:=Time.get_ticks_msec()
	if now<next_check: return
	next_check=now+120
	commit()
	if not walk: return
	var text:=""
	for m:Dictionary in session.members.values():
		if m.slot==slot: continue
		var point:Vector3=bays[m.slot].position+Vector3.UP
		var vec:Vector3=point-game.camera.global_position
		if vec.length()<5.4 and vec.normalized().dot(-game.camera.global_basis.z)>.65:
			text="%s   /   %s   •   Только осмотр"%[m.nick,m.car.title]
	if text!=inspect:
		inspect=text
		if text!="": game.hud.note(text)
	if text!="" and game.hud.toast.text==text: game.hud.fade=1.

func seat() -> void:
	if panel: return
	cabin=not cabin
	if cabin:
		before=game.camera.transform
		game.car.hide()
		game.camera.global_transform=Transform3D(Basis.IDENTITY,game.profile.chassis.eye)
		game.art.cockpit(game.camera)
		Spec.Coat.apply(game.camera,game.profile.chassis,game.profile.current.style)
		game.resume(game.Mode.SEATED)
		game.hud.note("E   Выйти из кабины   /   Сетевой выезд в 0.4.1")
	else:
		game.camera.get_node("InstrumentBinnacle").free()
		game.camera.transform=before
		game.car.show()
		game.resume(game.Mode.SHOP)
	commit()

func toggle() -> void:
	if panel:
		panel=false
		game.resume(game.Mode.SEATED if cabin else game.Mode.SHOP)
	elif game.mode in [game.Mode.SHOP,game.Mode.SEATED] and not game.assembly.busy() and not game.hood_busy and not game.lift.busy():
		panel=true
		game.mode=game.Mode.LOBBY
		game.hud.workshop.hide()
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		show_panel()

func addresses() -> PackedStringArray:
	var list:=PackedStringArray()
	for ip in IP.get_local_addresses():
		if "." in ip and not ":" in ip and not ip.begins_with("127."): list.append(ip)
	list.append("127.0.0.1")
	return list

func ready_click() -> void:
	var local:Dictionary=session.members[session.local_id]
	if not Spec.available(local.car):
		game.hud.note("Проверьте сборку и освободите руки")
		return
	session.submit(Spec.snapshot(game.profile,cabin),not local.ready)

func show_panel() -> void:
	var h=game.hud
	var server:bool=session.local_id==1
	h.menu("")
	var display:=preload("res://ui/room.gd").new()
	h.place(display,-540,-318,1080,636)
	display.workshop=self
	if server: h.button("Копировать адрес",243,-225,254,copy_address)
	var local:Dictionary=session.members[session.local_id]
	var button:Button=h.button("Отменить готовность" if local.ready else "Готов",-495,204,290,ready_click)
	button.disabled=not Spec.available(local.car)
	h.button("Tab   В мастерскую",-166,204,302,toggle)
	h.button("Завершить сессию" if server else "Покинуть комнату",177,204,316,game.leave_session.emit)

func copy_address() -> void:
	DisplayServer.clipboard_set("%s:%d"%[addresses()[0],session.port])
	game.hud.note("Адрес скопирован")
