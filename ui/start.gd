extends Control
const Ink=preload("res://ui/ink.gd")
var app
var fields:=[]
var poster:Texture2D

func setup(host) -> void:
	app=host
	poster=preload("res://assets/zenit.png")
	match app.page:
		"home":
			button("Одиночная игра",244,app.start_game,true)
			button("Сетевая игра",309,app.show_page.bind("network"))
			button("Полигон 09  /  Боссы",374,app.show_page.bind("trial"))
			button("Настройки",439,app.show_page.bind("settings"))
			button("Выход",504,get_tree().quit)
		"trial":
			button("Чертополох  →  Бурмалда",216,app.start_trial.bind("res://director/arena.tscn"),true)
			button("Регент  /  Дуэль",272,app.start_trial.bind("res://director/regent_duel.tscn"))
			button("Регент  →  Бурмалда",328,app.start_trial.bind("res://director/succession.tscn"))
			button("Кузина «Воскресшая»",384,app.start_trial.bind("res://director/kuzina.tscn"))
			button("Шустрик «Молния»",440,app.start_trial.bind("res://director/shustrik.tscn"))
			button("Назад",584,app.show_page.bind("home"))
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
	var b:Button=app.hud.button(title,-547,y-360,466,action)
	if not active:
		var frame:StyleBoxFlat=b.get_theme_stylebox("normal").duplicate()
		frame.bg_color=Ink.GUN
		frame.border_color=Ink.STEEL
		b.add_theme_stylebox_override("normal",frame)
		b.add_theme_color_override("font_color",Ink.MILK)

func _draw() -> void:
	var g:=Ink.new(self)
	g.box(-1000,-1000,3280,2720,g.INK)
	draw_texture_rect(poster,Rect2(620,0,660,880),false)
	g.polygon([0,0,712,0,606,720,0,720],g.INK)
	g.polygon([701,0,714,0,608,720,595,720],g.GOLD)
	g.stripes(95,55,8,17,g.RUST)
	g.text(93,141,"INDUSTRIAL ROGUE",46,g.PAPER,502,g.LEFT,g.slant)
	var title:String={"home":"ГЛАВНОЕ МЕНЮ","trial":"ПОЛИГОН 09  /  РЕЗЕРВ БОССОВ","network":"СЕТЕВАЯ ИГРА","create":"НОВАЯ КОМНАТА","join":"ПОДКЛЮЧЕНИЕ","waiting":"ПОИСК ХОСТА"}[app.page]
	g.text(95,192,title,26,g.GOLD,492,g.LEFT,g.heavy)
	if app.page=="trial":
		g.text(94,512,"Одиночная тренировка без наград.",19,g.MILK,484)
		g.text(94,537,"Бурмалда может вызвать побеждённого босса.",18,g.PALE,484)
		g.text(94,562,"F1–F8 Шустрик   •   F1–F5 Кузина и БМ-09   •   F1–F4 Регент",16,g.GOLD,466,g.LEFT,g.heavy)
	for i in fields.size(): g.text(94,258+i*57,fields[i],19,g.MILK,218)
	if app.message!="": g.text(92,611,app.message,20,g.CYAN,477,g.LEFT,g.heavy)
	g.zenit(90,647,33,g.GOLD)
	g.text(143,674,"ЗЕНИТ   /   СОВМЕСТНАЯ ВЫЛАЗКА     "+str(ProjectSettings.get_setting("application/config/version")),15,g.PALE,427,g.LEFT,g.heavy)
