extends Control
const Ink=preload("res://ui/ink.gd")
var app
var fields:=[]
var poster:Texture2D

func setup(host) -> void:
	get_viewport().size_changed.connect(queue_redraw)
	app=host
	poster=preload("res://assets/zenit.png")
	match app.page:
		"home":
			button("Одиночная игра",256,app.start_game,true)
			button("Сетевая игра",322,app.show_page.bind("network"))
			button("Полигон 09  /  Боссы",381,app.show_page.bind("trial"))
			button("Настройки",465,app.show_page.bind("settings"))
			button("Выход",524,get_tree().quit)
		"trial":
			button("Чертополох  →  Бурмалда",244,app.start_trial.bind("res://director/arena.tscn"),true)
			button("Регент  /  Дуэль",309,app.start_trial.bind("res://director/regent_duel.tscn"))
			button("Регент  →  Бурмалда",374,app.start_trial.bind("res://director/succession.tscn"))
			button("Назад",553,app.show_page.bind("home"))
		"network":
			button("Создать комнату",247,app.show_page.bind("create"),true)
			button("Подключиться",312,app.show_page.bind("join"))
			button("Назад",377,app.show_page.bind("home"))
		"waiting": button("Отменить подключение",325,app.leave)
		_:
			field("Никнейм","nick",app.nickname,16)
			if app.page=="create":
				field("Название комнаты","room",app.room,24)
				var slots:=OptionButton.new()
				add_child(slots)
				slots.position=Vector2(331,344)
				slots.size=Vector2(229,40)
				for i in [2,3,4]: slots.add_item("%d игрока"%i)
				slots.select(app.capacity-2)
				fields.append("Участники")
				app.inputs.slots=slots
			else: field("IP или имя хоста","address",app.address,128)
			field("Порт UDP","port",str(app.port),5)
			button("Создать комнату" if app.page=="create" else "Подключиться",472,app.connect_form,true)
			button("Назад",530,app.show_page.bind("network"))

func field(title:String,key:String,value:String,limit:int) -> void:
	var edit:=LineEdit.new()
	add_child(edit)
	edit.position=Vector2(331,230+fields.size()*57)
	edit.size=Vector2(229,40)
	edit.add_theme_font_size_override("font_size",18)
	edit.max_length=limit
	edit.text=value
	edit.text_submitted.connect(func(_value): app.connect_form())
	fields.append(title)
	app.inputs[key]=edit

func button(title:String,y:int,action:Callable,active:=false) -> void:
	var home:bool=app.page=="home"
	var b:Button=app.hud.menu_button(title,-547,y-360,466,action,active,21 if home else 19)
	if home:
		b.draw.connect(draw_arrow.bind(b,active))
	if active and fields.is_empty(): b.grab_focus()

func draw_arrow(b:Button,active:bool) -> void:
	var g:=Ink.new(b)
	var x:=b.size.x-30
	var y:=b.size.y*.5
	var ink:=Ink.INK if active else Ink.PALE
	if active: g.line(x-12,y,x+5,y,ink,2.4)
	g.line(x-2,y-7,x+5,y,ink,2.4)
	g.line(x+5,y,x-2,y+7,ink,2.4)

func _draw() -> void:
	var g:=Ink.new(self)
	var margin:=(get_viewport_rect().size-size)*.5
	g.box(-margin.x,-margin.y,size.x+2*margin.x,size.y+2*margin.y,g.INK)
	# Keep the truck in frame and crop the printed masthead above the screen.
	var width:=maxf(765.+margin.x,(720.+2*margin.y)*1.055)
	draw_texture_rect(poster,Rect2(1280+margin.x-width,-width*.26-margin.y,width,width*4/3),false)
	var right:=684.+margin.y*.13
	var left:=590.-margin.y*.13
	g.polygon([-margin.x,-margin.y,right,-margin.y,left,720+margin.y,-margin.x,720+margin.y],g.INK)
	g.polygon([right,-margin.y,right+7,-margin.y,left+7,720+margin.y,left,720+margin.y],g.GOLD)
	g.zenit(94,53,28,g.GOLD)
	g.text(137,76,"З Е Н И Т",17,g.GOLD,220,g.LEFT,g.heavy)
	if app.page=="home":
		g.text(91,148,"INDUSTRIAL",64,g.MILK,467,g.LEFT,g.heavy)
		g.text(91,224,"ROGUE",86,g.MILK,390,g.LEFT,g.heavy)
		g.stripes(443,190,5,34,g.GOLD)
		g.box(94,446,464,1,Color(g.STEEL,.4))
	else:
		var title:String={"trial":"Полигон 09","network":"Сетевая игра","create":"Новая комната","join":"Подключение","waiting":"Поиск хоста"}[app.page]
		g.text(92,161,title,44,g.MILK,477,g.LEFT,g.heavy)
	if app.page=="trial":
		g.text(94,205,"Одиночная тренировка без наград",18,g.PALE,484)
		g.text(94,468,"Бурмалда может вызвать побеждённого босса.",18,g.PALE,484)
		g.text(94,507,"Приёмы   /   Регент F1–F4    •    БМ-09 F1–F5",17,g.GOLD,484,g.LEFT,g.heavy)
	for i in fields.size(): g.text(94,258+i*57,fields[i],19,g.MILK,218)
	if app.message!="": g.text(92,615,app.message,19,g.CYAN,477,g.LEFT,g.heavy)
	g.text(94,671,"v"+str(ProjectSettings.get_setting("application/config/version")),15,g.PALE)
