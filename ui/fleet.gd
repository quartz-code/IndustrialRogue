extends "res://ui/service_menu.gd"
const Service=preload("res://models/service.gd")
const Chassis=preload("res://chassis.gd")
const Coat=preload("res://livery.gd")
const PREVIEW:=Rect2(44,112,820,474)
const RENDER_SIZE:=Vector2i(1230,711)
enum Page { OVERVIEW, BUILD, HISTORY, STATS, CARS }
const TITLES:=["","Сборка","История","Характеристики","Мои машины"]
const PER_PAGE:=5
const BUILD_ROWS:=[
	["Двигатель","engine"],["АКБ","battery"],["Радиатор","radiator"],["Броня","panel"],
	["Гнездо слева","aux_l"],["Гнездо справа","aux_r"],["Крыша","roof"],["Левый борт","port"],["Правый борт","starboard"],
	["Спереди слева","fl"],["Спереди справа","fr"],["Сзади слева","rl"],["Сзади справа","rr"]]
var half_size:=Vector3.ZERO
var inspected:MeshInstance3D
var stand_root:=Node3D.new()
var socket:=""
var shadow:MeshInstance3D
var direct:=false
var dragging:=false
var rear_view:=false
var yaw:=0.
var pitch:=0.
var section:=Page.OVERVIEW
var baseline:Dictionary
var selected:int
var purchase:=false
var confirm:=false
var editing:=false
var message:=""
var title_input:LineEdit
var viewport:SubViewport
var rig:Node3D
var car:Dictionary
var model:Dictionary
var stats:Dictionary
var first:=0
var editor:Control
var clipboard:=""

func open(host,from_shop:=false) -> void:
	direct=from_shop
	game=host
	p=game.profile
	selected=p.active
	viewport=SubViewport.new()
	viewport.size=RENDER_SIZE
	viewport.own_world_3d=true
	viewport.transparent_bg=true
	viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(viewport)
	viewport.add_child(stand_root)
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
	shadow=MeshInstance3D.new()
	var plane:=PlaneMesh.new()
	plane.size=Vector2(4.5,5.7)
	shadow.mesh=plane
	var mat:=ShaderMaterial.new()
	mat.shader=preload("res://assets/shaders/contact.gdshader")
	shadow.material_override=mat
	viewport.add_child(shadow)
	browse(selected)

func browse(id:int,shop:=false) -> void:
	clear_inspection()
	selected=id
	purchase=shop
	confirm=false
	editing=false
	section=Page.OVERVIEW
	message=""
	car=Chassis.create(0) if shop else p.cars[id]
	model=Chassis.TYPES[car.model]
	stats=p.stats(car.mounted,model)
	baseline=p.stats(p.mounted)
	if is_instance_valid(rig): rig.free()
	rig=Node3D.new()
	viewport.add_child(rig)
	Service.preview(game.art,rig,p,car)
	angle(false)
	rebuild()

func angle(rear:bool) -> void:
	rear_view=rear
	var eye:Vector3=model.preview
	yaw=atan2(eye.x,eye.z*(-1 if rear else 1))
	pitch=atan2(eye.y-1.16,Vector2(eye.x,eye.z).length())
	orbit()

func orbit() -> void:
	var cam:Camera3D=viewport.get_node("Camera")
	var center:=Vector3.UP*1.16
	var dir:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
	var distance:=6.08+1.04*absf(sin(yaw*2.))+.95*sin(pitch)
	if inspected:
		# Fit the widest view at this elevation, so turning the part never changes zoom.
		var radius:=Vector2(half_size.x,half_size.z).length()
		var high:=radius*sin(pitch)+half_size.y*cos(pitch)
		var deep:=radius*cos(pitch)+half_size.y*sin(pitch)
		var limit:=maxf(high,radius*viewport.size.y/viewport.size.x)
		distance=maxf(3.,deep+limit/(.88*tan(deg_to_rad(cam.fov*.5))))
	cam.position=center+dir*distance
	cam.look_at(center)
	viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func rebuild() -> void:
	reset_controls()
	dragging=false
	if editing:
		title_input=LineEdit.new()
		controls.add_child(title_input)
		title_input.position=Vector2(318,642)
		title_input.size=Vector2(490,45)
		title_input.max_length=24
		title_input.text=car.title
		title_input.add_theme_font_size_override("font_size",21)
		title_input.text_submitted.connect(rename)
		title_input.grab_focus()
		title_input.select_all()
		button("Esc   Отмена",825,642,160,cancel)
		button("Сохранить",1000,642,236,func(): rename(title_input.text),true)
		return
	if confirm:
		button("Esc   Отмена",765,635,170,cancel)
		button("Купить за %d кр."%model.price,950,635,286,order,true)
		return
	if purchase:
		quiet("Мои машины",285,24,165,browse.bind(selected))
	elif p.cars.size()>1:
		quiet("Мои машины",285,24,165,select_section.bind(Page.CARS),section==Page.CARS)
	if not purchase:
		quiet("Купить авто",460 if p.cars.size()>1 else 285,24,155,browse.bind(selected,true))
	if direct: quiet("Магазин",625 if p.cars.size()>1 else 460,24,140,game.terminal)

	var nested:=section!=Page.OVERVIEW or purchase
	if nested:
		quiet("Esc    К машине" if inspected else "Esc    Назад",44,635,187,cancel)
	elif not direct or selected!=p.active:
		quiet("Esc    В цех" if direct else "Esc    В магазин",44,635,187,cancel)
	if purchase:
		button("Купить за %d кр."%model.price,900,633,336,ask,true,50,19)
	else:
		var back:="Esc    В цех" if direct and not nested else "В цех"
		button(back if selected==p.active else "Выбрать машину",900,633,336,choose,true,50,19)
		if not inspected:
			quiet("Внешность",689,635,165,customize)


	if section==Page.OVERVIEW:
		if not purchase:
			var pencil:=quiet("",1191,115,45,edit)
			pencil.flat=true
			pencil.tooltip_text="Переименовать «%s»"%car.title
		var pages:=[Page.STATS,Page.BUILD] if purchase else [Page.STATS,Page.BUILD,Page.HISTORY]
		for i in pages.size():
			var page:int=pages[i]
			var title:String="Комплектация" if purchase and page==Page.BUILD else TITLES[page]
			var link:=quiet("   "+title,900,402+i*62,336,select_section.bind(page),false,56,19)
			link.alignment=HORIZONTAL_ALIGNMENT_LEFT
			link.flat=true
			if page==Page.BUILD and not Chassis.missing(car).is_empty(): link.add_theme_color_override("font_color",Ink.GOLD)
	else:
		var name_text:String="Комплектация" if purchase and section==Page.BUILD else TITLES[section]
		var header:=quiet("  ‹    "+name_text,900,108,336,select_section.bind(Page.OVERVIEW),false,45,21)
		header.alignment=HORIZONTAL_ALIGNMENT_LEFT
		header.add_theme_color_override("font_color",Ink.MILK)
		if section==Page.CARS:
			var ids:Array=p.cars.keys()
			for i in range(first,mini(first+PER_PAGE,ids.size())):
				var id:int=ids[i]
				hit_area(Rect2(900,164+(i-first)*73,336,66),p.cars[id].title,browse.bind(id))
			if first>0: button("Предыдущие",900,539,160,turn_page.bind(-1),false,42)
			if first+PER_PAGE<ids.size(): button("Следующие",1076,539,160,turn_page.bind(1),false,42)
		elif section==Page.BUILD and not purchase:
			for i in BUILD_ROWS.size():
				var key:String=BUILD_ROWS[i][1]
				var id:int=car.mounted[key]
				if id<0: continue
				hit_area(Rect2(900,157+i*28,336,28),"Осмотреть  ·  "+Parts.title(p.catalog(id)),inspect_part.bind(key))

	# This control is outside the drag area handled below.
	hit_area(Rect2(670,529,176,42),"Сменить ракурс",flip_view)
	var area:=Control.new()
	controls.add_child(area)
	area.position=PREVIEW.position
	area.size=Vector2(PREVIEW.size.x,411)
	area.mouse_default_cursor_shape=Control.CURSOR_DRAG

func hit_area(rect:Rect2,tip:String,action:Callable) -> Button:
	var hit:=Button.new()
	controls.add_child(hit)
	hit.position=rect.position
	hit.size=rect.size
	hit.flat=true
	hit.focus_mode=FOCUS_NONE
	hit.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	hit.tooltip_text=tip
	hit.pressed.connect(action)
	hit.mouse_entered.connect(queue_redraw)
	hit.mouse_exited.connect(queue_redraw)
	return hit

func flip_view() -> void:
	angle(not rear_view)

func clear_inspection() -> void:
	if not inspected: return
	inspected.free()
	inspected=null
	socket=""
	rig.show()
	shadow.transform=Transform3D.IDENTITY
	angle(false)

func inspect_part(key:String) -> void:
	if section!=Page.BUILD or purchase or car.mounted.get(key,-1)<0: return
	if key==socket:
		select_section(Page.BUILD)
		return
	clear_inspection()
	socket=key
	rig.hide()
	var code:int=p.catalog(car.mounted[key])
	inspected=Service.component(game.art,stand_root,code)
	var bounds:=inspected.get_aabb()
	if code in Parts.MODULES: bounds=preload("res://models/turret.gd").bounds(code)
	if key in Parts.GUNS and car.mounted[key+"_ai"]>=0:
		var chip:=Service.component(game.art,inspected,p.catalog(car.mounted[key+"_ai"]))
		chip.position=Parts.adapter(code)
		bounds=bounds.merge(chip.transform*chip.get_aabb())
	# Keep the mesh inside a sphere that fits the camera at every orbit angle.
	var factor:=2.64/maxf(bounds.size.length(),.01)
	inspected.scale=Vector3.ONE*factor
	inspected.position=Vector3.UP*1.16-bounds.get_center()*factor
	half_size=bounds.size*factor*.5
	shadow.position.y=1.16-half_size.y
	shadow.scale=Vector3(.65*half_size.x,1.,.51*half_size.z)
	angle(key=="panel" or key.begins_with("aux"))
	if Parts.spec(code).kind=="wheel":
		yaw=1.03
		orbit()
	rebuild()

func turn_page(direction:int) -> void:
	var start:=first+direction*PER_PAGE
	if start<0 or start>=p.cars.size(): return
	first=start
	rebuild()

func select_section(value:Page) -> void:
	clear_inspection()
	if value==Page.CARS:
		first=floori(float(p.cars.keys().find(selected))/PER_PAGE)*PER_PAGE
	section=value
	rebuild()

func customize() -> void:
	if purchase or editor or editing or confirm or inspected: return
	editor=preload("res://ui/customization.gd").new()
	controls.hide()
	add_child(editor)
	editor.open(self)
	queue_redraw()

func close_editor(saved:bool) -> void:
	remove_child(editor)
	editor.queue_free()
	editor=null
	viewport.size=RENDER_SIZE
	viewport.get_node("Camera").fov=36
	angle(false)
	controls.show()
	message="Оформление сохранено" if saved else ""
	queue_redraw()

func toggle() -> void:
	select_section(Page.OVERVIEW if section==Page.HISTORY else Page.HISTORY)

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
		if selected==p.active: game.hud.workshop.vehicle=car.title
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
		message="Машина куплена"
	else:
		message="Покупка отменена. Проверьте профиль."
		rebuild()

func choose() -> void:
	if selected==p.active:
		game.resume(game.Mode.SHOP)
	elif not game.switch_car(selected):
		message="Не удалось сменить машину."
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
	elif inspected: select_section(Page.BUILD)
	elif section!=Page.OVERVIEW: select_section(Page.OVERVIEW)
	elif purchase: browse(selected)
	else: leave()

func leave() -> void:
	if direct: game.resume(game.Mode.SHOP)
	else: game.terminal()

func _input(event:InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.pressed and (event.keycode==KEY_ESCAPE or event.physical_keycode==KEY_ESCAPE):
		get_viewport().set_input_as_handled()
		if not event.echo: cancel()
		return
	if editor or editing or confirm: return
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		var point:Vector2=make_input_local(event).position
		dragging=event.pressed and PREVIEW.has_point(point) and not Rect2(670,529,176,42).has_point(point)
	elif event is InputEventMouseMotion and dragging:
		dragging=bool(event.button_mask&MOUSE_BUTTON_MASK_LEFT)
		if dragging:
			yaw-=event.relative.x*.009
			pitch=clampf(pitch+event.relative.y*.007,.03,.95)
			rear_view=cos(yaw)>0
			orbit()

func _draw() -> void:
	if car.is_empty() or editor: return
	var g:=Ink.new(self)
	frame(g,"Новая машина" if purchase else "Гараж")
	draw_preview(g)
	match section:
		Page.OVERVIEW: draw_overview(g)
		Page.BUILD: draw_build(g)
		Page.CARS: draw_vehicles(g)
		_: draw_specs(g)
	if confirm:
		g.text(44,650,"Купить «%s»?"%model.title,22,g.MILK,660,g.LEFT,g.heavy)
		g.text(44,680,"После покупки останется %d кр."%(p.credits-model.price),17,g.CYAN)
	elif editing:
		g.text(44,666,"Название машины",19,g.MILK,250,g.LEFT,g.heavy)
		g.text(318,632,message if message else "До 24 символов",15,g.GOLD if message else MUTED)
	elif not message.is_empty():
		g.text(250,663,message,17,g.GOLD,425,g.CENTER)
	elif purchase:
		var due:int=model.price-p.credits
		if due>0: g.text(250,663,"Не хватает %d кр."%due,17,ALERT,425,g.CENTER)

func draw_vehicles(g:Ink) -> void:
	var ids:Array=p.cars.keys()
	for i in range(first,mini(first+PER_PAGE,ids.size())):
		var item:Dictionary=p.cars[ids[i]]
		var chosen:bool=item.id==selected
		var y:=164+(i-first)*73
		var hover:=Rect2(900,y,336,66).has_point(get_local_mouse_position())
		g.box(900,y,336,66,BORDER if hover else (TILE if chosen else PANEL))
		if chosen: g.box(900,y,4,66,g.GOLD)
		g.text(918,y+28,short_text(item.title,g.heavy,18,236),18,g.MILK,237,g.LEFT,g.heavy)
		var scheme:=Coat.resolved(item.style,Chassis.TYPES[item.model])
		for j in 3:
			g.box(1167+j*17,y+19,15,12,Color(scheme[Coat.CHANNELS[j]]))
		var ready:=Chassis.missing(item).is_empty()
		var state:="В цехе" if item.id==p.active else "В гараже"
		if not ready: state+="  ·  Нужна сборка"
		g.text(918,y+51,state,15,g.CYAN if ready else ALERT,245)

func draw_overview(g:Ink) -> void:
	var title:String=model.title if purchase else car.title
	g.text(900,151,short_text(title,g.heavy,20,282),30,g.MILK,336 if purchase else 282,g.LEFT,g.heavy)
	if not purchase and not editing:
		# Pencil for renaming, with a larger invisible hit area.
		g.line(1207,144,1220,131,MUTED,5)
		g.line(1222,129,1224,127,MUTED,5)
		g.polygon([1207,141,1210,144,1203,148],MUTED)
	var state:=Chassis.next_task(car)
	var ready:=state.is_empty()
	if ready: state="Готова к выезду"
	g.circle(908,182,5,g.CYAN if ready else g.GOLD)
	g.text(925,188,state,17,g.CYAN if ready else g.GOLD,311)
	var compare:bool=not purchase and selected!=p.active
	if compare: g.text(900,229,"Разница с машиной в цехе",15,MUTED,336)
	var y:=267
	for spec in [["Скорость","speed","м/с"],["Разгон","accel","м/с²"],["Прочность","hull",""]]:
		var key:String=spec[1]
		g.text(900,y,spec[0],18,MUTED,121)
		g.text(1022,y,(number(stats[key])+" "+spec[2]).strip_edges(),20,g.MILK,132 if compare else 211,g.RIGHT,g.heavy)
		if compare: draw_delta(g,key,1162,y,71)
		y+=49
	if confirm or editing: return
	for i in (2 if purchase else 3):
		var top:=402+i*62
		g.box(900,top,336,1,BORDER)
		g.line(1213,top+22,1219,top+28,MUTED,2)
		g.line(1219,top+28,1213,top+34,MUTED,2)

func number(value:float) -> String:
	return String.num(value,2).trim_suffix(".0").replace(".",",")

func draw_delta(g:Ink,key:String,x:int,y:int,width:int) -> void:
	var delta:float=snappedf(stats[key]-baseline[key],.01)
	var tint:=g.CYAN if (delta>0)!=(key=="mass") else ALERT
	var sign_text:="+" if delta>0 else ""
	g.text(x,y,"—" if delta==0 else sign_text+number(delta),16,MUTED if delta==0 else tint,width,g.RIGHT,g.heavy)

func draw_preview(g:Ink) -> void:
	# Soft, unmarked studio backdrop. Retain the contact shadow from the live viewport.
	var a:=Color("b4c9ce")
	var b:=Color("ecf1ed")
	draw_polygon(PackedVector2Array([Vector2(44,112),Vector2(864,112),Vector2(864,586),Vector2(44,586)]),
		PackedColorArray([b,Color("d5e2e1"),a,Color("c6d4d4")]))
	draw_set_transform(Vector2(454,462),0,Vector2(1,.26))
	draw_circle(Vector2.ZERO,333,Color(g.INK,.052))
	draw_arc(Vector2.ZERO,333,0,TAU,128,Color(g.MILK,.78),3,true)
	draw_set_transform(Vector2.ZERO)
	draw_texture_rect(viewport.get_texture(),PREVIEW,false)
	if editing or confirm: return
	g.box(670,529,176,42,Color(g.INK,.86))
	g.text(671,556,"Вид спереди" if rear_view else "Вид сзади",16,g.MILK,174,g.CENTER,g.heavy)
	if inspected: draw_part(g)

func draw_part(g:Ink) -> void:
	var code:int=p.catalog(car.mounted[socket])
	var info:=Parts.spec(code)
	var stand:=Parts.station(code)
	var detail:=""
	match info.kind:
		"motor": detail="%d л. с.   ·   %d °C/с"%[info.power,info.heat]
		"cell": detail="%d ед.   ·   +%d ед/с"%[info.capacity,info.regen]
		"cooler": detail="Отвод тепла %d °C/с"%info.cooling
		"armor": detail="Прочность +%d"%info.hp
		"wheel": detail="Вклад в сцепление %d%%"%info.grip
		"gun": detail="Дальность %d м"%info.reach+("   ·   СУО" if car.mounted[socket+"_ai"]>=0 else "")
		"aux":
			if info.has("boost_speed"): detail="Турбо +%d м/с   ·   %d ед/с"%[info.boost_speed,info.drain]
			elif info.has("collection"): detail="Радиус сбора +%d м"%info.collection
			else: detail="Блокирует %d%% урона   ·   %d ед/с"%[info.mitigation*100,info.drain]
	g.box(60,128,380,76,Color(g.INK,.92))
	g.text(76,158,info.title,19,g.MILK,242,g.LEFT,g.heavy)
	g.text(76,185,"%d кг    ·    "%info.mass+detail,16,g.PALE,344)
	g.text(314,158,"%02d  %s"%[stand+1,Parts.STATIONS[stand]],15,g.CYAN,110,g.RIGHT)

func draw_specs(g:Ink) -> void:
	var h:Dictionary=car.history
	var history:=section==Page.HISTORY
	g.box(900,155,336,436,PANEL)
	if history:
		var log:Dictionary={"Вылазки":h.outings,"Победы":h.wins,"Поражения":h.losses,"Уничтожено":h.kills,
			"Рекорд":h.best_kills,"Время боя":"%.1f с"%h.seconds,"Выживание":"%.1f с"%h.best_time,
			"Заработок":"%d кр."%h.earned,"Пробег":"%.1f м"%h.meters}
		var y:=189
		for label in log:
			g.text(943,y,label,16,MUTED,126)
			g.text(1070,y,str(log[label]).replace(".",","),17,g.MILK,151,g.RIGHT,g.heavy)
			g.box(943,y+14,278,1,BORDER)
			y+=47
		return
	var compare:bool=not purchase and selected!=p.active
	if compare: g.text(943,185,"Разница с машиной в цехе",16,g.PAPER,278,g.LEFT,g.heavy)
	var specs:=[
		["Скорость","speed","м/с"],["Разгон","accel","м/с²"],["Мощность","power","л. с."],
		["Масса","mass","кг"],["Прочность","hull",""],["Энергия","capacity","ед."],["Охлаждение","cooling","°C/с"]]
	var y:=223 if compare else 191
	for spec in specs:
		var key:String=spec[1]
		g.text(943,y,spec[0],16,MUTED,111)
		var value:String=String.num(stats[key],2).trim_suffix(".0").replace(".",",")+" "+spec[2]
		g.text(1054,y,value.strip_edges(),17,g.MILK,108 if compare else 167,g.RIGHT,g.heavy)
		if compare: draw_delta(g,key,1164,y,57)
		g.box(943,y+12,278,1,BORDER)
		y+=38
	var modules:=PackedStringArray()
	var guns:=0
	var chips:=0
	var equipment_mass:=0
	for site:Dictionary in model.mounts.values():
		var id:int=car.mounted[site.key]
		if id<0: continue
		if site.kind in ["gun","control"]: equipment_mass+=Parts.spec(p.catalog(id)).mass
		match site.kind:
			"aux": modules.append(Parts.title(p.catalog(id)))
			"gun": guns+=1
			"control": chips+=1
	g.text(943,505,"Дополнительные модули",15,MUTED)
	g.text(943,532,"Нет" if modules.is_empty() else " + ".join(modules),18,g.MILK,276,g.LEFT,g.heavy)

	g.text(943,571,"Орудия  %d/3   ·   СУО  %d   ·   %d кг"%[guns,chips,equipment_mass],16,g.CYAN,278,g.LEFT,g.heavy)

func draw_build(g:Ink) -> void:
	g.box(900,155,336,436,PANEL)
	var unarmed:bool=Parts.GUNS.all(func(key): return car.mounted[key]<0)
	for i in BUILD_ROWS.size():
		var slot:Array=BUILD_ROWS[i]
		var key:String=slot[1]
		var id:int=car.mounted[key]
		var y:=157+i*28
		var active:=socket==key
		if active or (section==Page.BUILD and id>=0 and Rect2(900,y,336,28).has_point(get_local_mouse_position())):
			g.box(900,y,336,28,BORDER if active else TILE)
			g.box(900,y,4,28,g.GOLD)
		var required:=key in ["engine","battery","radiator","fl","fr","rl","rr"] or (unarmed and key in Parts.GUNS)
		var title:String=Parts.spec(p.catalog(id)).title if id>=0 else ("Нет" if required else "—")
		if key in Parts.GUNS and id>=0:
			title=title.split(" ")[0]
			if car.mounted[key+"_ai"]>=0:
				title+=" · "+("авто" if not purchase and p.automatic.get(id,false) else "СУО")
		if i>=9 and id>=0: title="Бархан" if p.catalog(id)>=13 else "Штатное"
		g.text(914,y+20,slot[0],15,MUTED,153)
		g.text(1074,y+20,title,15,ALERT if required and id<0 else (g.GOLD if active else g.MILK),150,g.RIGHT,g.heavy)
		g.box(914,y+27,310,1,BORDER)
	g.text(914,543,"Капот",15,MUTED)
	g.text(1074,543,"Открыт" if car.hood else "Закрыт",15,ALERT if car.hood else g.MILK,150,g.RIGHT,g.heavy)
	if not purchase and not inspected:
		var hint:="Нажмите на деталь для осмотра"
		if unarmed: hint="Нужно хотя бы одно орудие"
		g.text(940,574,hint,15,g.GOLD if unarmed else g.CYAN,284,g.CENTER)
