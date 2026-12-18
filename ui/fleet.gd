extends Control

const Ink=preload("res://ui/ink.gd")
const Service=preload("res://models/service.gd")
const Chassis=preload("res://chassis.gd")
const Parts=preload("res://parts.gd")
const PER_PAGE:=5
var game
var p
var selected:int
var purchase:=false
var confirm:=false
var details:=false
var editing:=false
var message:=""
var title_input:LineEdit
var controls:Control
var viewport:SubViewport
var rig:Node3D
var car:Dictionary
var model:Dictionary
var stats:Dictionary
var first:=0
var editor:Control
var clipboard:=""

func open(host) -> void:
	game=host
	p=game.profile
	selected=p.active
	viewport=SubViewport.new()
	viewport.size=Vector2i(890,510)
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	var cam:=Camera3D.new()
	viewport.add_child(cam)
	cam.fov=36
	cam.name="Camera"
	cam.environment=Environment.new()
	cam.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color=Color("dfdfea")
	cam.environment.ambient_light_energy=.75
	var sun:=DirectionalLight3D.new()
	viewport.add_child(sun)
	sun.rotation_degrees=Vector3(-50,-32,0)
	sun.light_energy=.78
	var fill:=DirectionalLight3D.new()
	viewport.add_child(fill)
	fill.rotation_degrees=Vector3(-28,142,0)
	fill.light_color=Color("c4e1ff")
	fill.light_energy=.45
	var shadow:=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(4.5,5.7)
	shadow.mesh=plane
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/shaders/contact.gdshader")
	shadow.material_override=mat
	viewport.add_child(shadow)
	browse(selected)

func browse(id:int,shop:=false) -> void:
	selected=id
	first=floori(float(p.cars.keys().find(id))/PER_PAGE)*PER_PAGE
	purchase=shop
	confirm=false
	editing=false
	details=false
	message=""
	car=Chassis.create(0) if shop else p.cars[id]
	model=Chassis.TYPES[car.model]
	stats=p.stats(car.mounted,model)
	if is_instance_valid(rig): rig.free()
	rig=Node3D.new()
	viewport.add_child(rig)
	Service.preview(game.art,rig,p,car)
	angle(false)
	rebuild()

func angle(rear:bool) -> void:
	var cam:Camera3D=viewport.get_node("Camera")
	cam.position=model.preview*Vector3(1,1,-1 if rear else 1)
	cam.look_at(Vector3(0,.94,0))
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func button(label:String,x:int,y:int,width:int,callback:Callable,active:=true) -> Button:
	var btn:Button=game.hud.button(label,0,0,width,callback)
	btn.reparent(controls,false)
	btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	btn.position=Vector2(x,y)
	if not active:
		var frame:StyleBoxFlat=btn.get_theme_stylebox("normal").duplicate()
		frame.bg_color=Ink.GUN
		frame.border_color=Ink.STEEL
		btn.add_theme_stylebox_override("normal",frame)
		btn.add_theme_color_override("font_color",Ink.MILK)
	return btn

func rebuild() -> void:
	if controls:
		remove_child(controls)
		controls.queue_free()
	controls=Control.new()
	add_child(controls)
	queue_redraw()
	if editing:
		title_input=LineEdit.new()
		controls.add_child(title_input)
		title_input.position=Vector2(374,589)
		title_input.size=Vector2(444,46)
		title_input.max_length=24
		title_input.text=car.title
		title_input.add_theme_font_size_override("font_size",22)
		title_input.text_submitted.connect(rename)
		title_input.grab_focus()
		title_input.select_all()
		button("Сохранить",842,589,178,func(): rename(title_input.text))
		button("Отмена",1037,589,180,cancel,false)
		return
	if confirm:
		button("Подтвердить покупку",661,589,317,order)
		button("Отмена",1001,589,210,cancel,false)
		return
	button("Мои автомобили",368,39,243,browse.bind(selected),not purchase)
	button("Купить транспорт",635,39,243,browse.bind(selected,true),purchase)
	button("Esc   К деталям",62,618,255,game.terminal,false)
	if purchase:
		button("Купить за %d кр."%model.price,893,589,318,ask)
		return
	var ids:Array=p.cars.keys()
	for i in range(first,mini(first+PER_PAGE,ids.size())):
		var id:int=ids[i]
		var hit:=Button.new()
		controls.add_child(hit)
		hit.flat=true
		hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		hit.focus_mode=Control.FOCUS_NONE
		hit.position=Vector2(53,167+(i-first)*75)
		hit.size=Vector2(278,69)
		hit.pressed.connect(browse.bind(id))
		hit.mouse_entered.connect(queue_redraw)
		hit.mouse_exited.connect(queue_redraw)
	if first>0: button("Назад",60,548,117,browse.bind(ids[first-1]),false)
	if first+PER_PAGE<ids.size(): button("Далее",195,548,117,browse.bind(ids[first+PER_PAGE]),false)
	button("Сводка" if details else "Подробнее",370,589,193,toggle,false)
	button("Переименовать",583,589,230,edit,false)
	button("В мастерскую" if selected==p.active else "Выбрать машину",839,589,373,choose)
	button("Внешность",715,464,187,customize)
	button("Вид сзади",375,464,158,angle.bind(true),false)
	button("Спереди",549,464,150,angle.bind(false),false)

func customize() -> void:
	if purchase or editor or editing or confirm: return
	editor=preload("res://ui/customization.gd").new()
	controls.hide()
	add_child(editor)
	editor.open(self)
	queue_redraw()

func close_editor(saved:bool) -> void:
	remove_child(editor)
	editor.queue_free()
	editor=null
	viewport.size=Vector2i(890,510)
	viewport.get_node("Camera").fov=36
	angle(false)
	controls.show()
	message="Оформление сохранено" if saved else ""
	queue_redraw()

func toggle() -> void:
	details=not details
	rebuild()

func edit() -> void:
	editing=true
	message=""
	rebuild()

func rename(value:String) -> void:
	if not editing: return
	if Chassis.clean_title(value).is_empty():
		message="Введите название от 1 до 24 символов"
	elif not p.rename_car(selected,value):
		message="Не удалось записать профиль"
	else:
		editing=false
		message="Название сохранено"
		rebuild()
	queue_redraw()

func ask() -> void:
	if p.credits<model.price:
		message="Не хватает %d кр."%(model.price-p.credits)
	else:
		confirm=true
		message=""
	rebuild()

func order() -> void:
	if not confirm or not game.can_switch(): return
	confirm=false
	if p.buy_car(model.id):
		game.refresh()
		game.sound.cue("buy")
		browse(p.cars.keys().max())
		message="Автомобиль получен. Нажмите «Выбрать машину», чтобы доставить его в цех."
	else:
		message="Покупка отменена. Проверьте баланс и запись профиля."
		rebuild()

func choose() -> void:
	if not game.switch_car(selected):
		message="Смена недоступна. Проверьте запись профиля."
		queue_redraw()

func cancel() -> void:
	if editor:
		editor.back()
		return
	if editing or confirm:
		editing=false
		confirm=false
		message=""
		rebuild()
	else: game.terminal()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed: return
	if event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if not event.echo: cancel()

func _draw() -> void:
	if car.is_empty() or editor: return
	var g:=Ink.new(self)
	g.polygon([32,23,1251,23,1251,665,1220,695,32,695],g.INK,3,g.STEEL)
	g.polygon([33,24,346,24,317,98,33,98],g.GOLD)
	g.zenit(61,41,40,g.INK)
	g.text(125,77,"ГАРАЖ",39,g.INK,175,g.LEFT,g.slant)
	g.text(917,73,"%d КР."%p.credits,26,g.PAPER,288,g.RIGHT,g.heavy)
	g.stripes(929,49,5,21,g.RUST)
	g.line(347,113,347,674,g.STEEL,2)
	g.text(58,145,"КАТАЛОГ" if purchase else "МОЙ ПАРК   /   %02d"%p.cars.size(),18,g.PALE,261,g.LEFT,g.heavy)
	if purchase:
		g.box(53,167,277,84,g.GOLD)
		g.text(69,201,model.title,23,g.INK,224,g.LEFT,g.slant)
		g.text(69,232,"%d КР.   /   В СБОРЕ"%model.price,15,g.INK,237,g.LEFT,g.heavy)
		g.block(65,298,246,model.description,17,g.MILK)
		g.text(60,371,"ШТАТНАЯ ПОСТАВКА",16,g.CYAN,254,g.LEFT,g.heavy)
		var y:=406
		var kit:={}
		for code:int in model.kit.values():
			if code>=0:
				var name_line:String=Parts.spec(code).title
				kit[name_line]=kit.get(name_line,0)+1
		for label in kit:
			g.text(65,y,"%d × %s"%[kit[label],label],17,g.PAPER,242)
			y+=31
	else:
		var ids:Array=p.cars.keys()
		for i in range(first,mini(first+PER_PAGE,ids.size())):
			var item:Dictionary=p.cars[ids[i]]
			var chosen:bool=item.id==selected
			var y:=167+(i-first)*75
			var hover:=Rect2(53,y,278,69).has_point(get_local_mouse_position())
			var fg:=g.INK if chosen else g.MILK
			g.polygon([53,y,331,y,331,y+53,315,y+69,53,y+69],g.GOLD if chosen else (g.STEEL if hover else g.GUN))
			var scheme:=preload("res://livery.gd").resolved(item.style,Chassis.TYPES[item.model])
			g.box(264,y+11,48,20,g.INK)
			for j in 3:
				g.box(266+j*15,y+13,14,16,Color(scheme[preload("res://livery.gd").CHANNELS[j]]))
			g.text(66,y+28,item.title,20,fg,192,g.LEFT,g.heavy)
			var line:="В ЦЕХЕ" if item.id==p.active else "В ГАРАЖЕ"
			line+="   /   "+("ГОТОВ" if Chassis.missing(item).is_empty() else "НА СБОРКЕ")
			g.text(66,y+54,line,13,fg if chosen else g.CYAN,246,g.LEFT,g.heavy)
	g.text(373,136,model.maker.to_upper()+"    /    "+model.title.to_upper(),15,g.PALE,543,g.LEFT,g.heavy)
	g.text(371,179,model.title if purchase else car.title,34,g.PAPER,524,g.LEFT,g.slant)
	g.polygon([370,198,888,198,910,220,910,449,370,449],Color("c9b993"))
	g.dots(376,206,Color(g.INK,.20))
	g.stripes(730,421,11,20,g.RUST)
	draw_texture_rect(viewport.get_texture(),Rect2(370,168,540,310),false)
	var missing:=Chassis.missing(car)
	g.text(373,546,"ГОТОВ К ВЫЕЗДУ" if missing.is_empty() else "ПРОВЕРИТЬ   /   "+", ".join(missing),17,g.CYAN if missing.is_empty() else g.GOLD,536,g.LEFT,g.heavy)
	draw_specs(g)
	if confirm:
		g.text(374,620,"Списать %d кр.?"%model.price,23,g.PAPER,270,g.LEFT,g.heavy)
	g.text(374,669,message,16,g.GOLD,835,g.LEFT,g.heavy)

func draw_specs(g:Ink) -> void:
	g.box(937,118,282,443,g.GUN)
	g.box(937,118,282,4,g.GOLD)
	g.text(954,157,"ИСТОРИЯ" if details else "ПАРАМЕТРЫ",19,g.GOLD,254,g.LEFT,g.heavy)
	var h:Dictionary=car.history
	var rows:Dictionary
	if details:
		rows={"Вылазки":h.outings,"Победы":h.wins,"Поражения":h.losses,"Уничтожено":h.kills,
			"Рекорд":h.best_kills,"Время боя":"%.1f с"%h.seconds,"Выживание":"%.1f с"%h.best_time,
			"Заработок":"%d кр."%h.earned,"Пробег":"%.1f м"%h.meters}
	else:
		rows={"Масса":"%d кг"%stats.mass,"Мощность":"%d л. с."%stats.power,"Скорость":"%.2f м/с"%stats.speed,
			"Разгон":"%.2f м/с²"%stats.accel,"Прочность":stats.hull,"Энергия":stats.capacity,"Охлаждение":"%d °C/с"%stats.cooling}
	var y:=195
	for key in rows:
		g.text(954,y,key,16,g.PALE,124)
		g.text(1078,y,str(rows[key]).replace(".",","),17,g.MILK,125,g.RIGHT,g.heavy)
		g.line(954,y+10,1202,y+10,g.STEEL,1)
		y+=36
	if details: return
	var modules:=PackedStringArray()
	for site:Dictionary in model.mounts.values():
		var id:int=car.mounted[site.key]
		if site.kind=="aux" and id>=0: modules.append(Parts.title(p.catalog(id)))
	g.text(954,462,"МОДУЛИ",15,g.CYAN,250,g.LEFT,g.heavy)
	g.text(954,490,"Нет" if modules.is_empty() else " + ".join(modules),17,g.MILK,248)
	var guns:=PackedStringArray()
	var mass:=0
	for key in Parts.GUNS:
		var gun:int=car.mounted[key]
		if gun<0: continue
		var spec:=Parts.spec(p.catalog(gun))
		var chip:bool=car.mounted[key+"_ai"]>=0
		mass+=spec.mass+(15 if chip else 0)
		var mode:bool=spec.auto or p.automatic.get(gun,false)
		guns.append(spec.title.split(" ")[0]+("+" if chip else "")+("А" if mode else "Р"))
	g.text(954,517,"ОРУЖИЕ %d/3   %d кг    +СУО"%[guns.size(),mass],15,g.CYAN,250,g.LEFT,g.heavy)
	g.text(954,542," · ".join(guns),14,g.PAPER,250)
