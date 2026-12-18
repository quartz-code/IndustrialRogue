extends Control

const Ink=preload("res://ui/ink.gd")
const Coat=preload("res://livery.gd")
const CATEGORIES:=["Основной","Дополнительный","Акцентный","Диски","Рисунок","Бортовой номер","Оформления"]
const PALETTE:=[
	"efa22c","dc7624","ffcc19","ff5144","b32539","ee2757",
	"20232d","424a56","788691","b8c5c6","f4e7c5","f7f8fb",
	"393f30","697655","9aaf60","c5b485","dcb47a","a54e34",
	"172f68","2054bf","2988cd","71c7ed","44eccc","177f70",
	"69438a","a784ea","f89bb1","ffc695","aad7bc","c5ddec"]
const FRAME:=Rect2(261,115,648,432)
const VIEWS:=[[-34,21],[0,9],[180,10],[-90,9],[35,26]]
var host
var draft:Dictionary
var original:Dictionary
var category:=6
var advanced:=false
var confirming:=false
var dragging:=false
var yaw:=0.
var pitch:=0.
var zoom:=1.
var tools:Control
var hex:LineEdit
var sliders:Array[HSlider]=[]
var message:=""
var active_view:=0

func open(fleet) -> void:
	host=fleet
	size=Vector2(1280,720)
	original=Coat.resolved(host.car.style,host.model)
	draft=original.duplicate(true)
	host.viewport.size=Vector2i(1080,720)
	host.viewport.get_node("Camera").fov=33
	view(0)
	modulate.a=.3
	create_tween().tween_property(self,"modulate:a",1.,.12)

func view(index:int) -> void:
	active_view=index
	yaw=deg_to_rad(VIEWS[index][0])
	pitch=deg_to_rad(VIEWS[index][1])
	zoom=1.
	camera()
	rebuild()

func camera() -> void:
	var cam:Camera3D=host.viewport.get_node("Camera")
	var center:=Vector3(0,1.12,0)
	var dir:=Vector3(sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
	var distance:float=(6.38+1.16*absf(sin(yaw*2.))+.55*sin(pitch))*zoom
	cam.position=center+dir*distance
	cam.look_at(center)
	host.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

func _input(event:InputEvent) -> void:
	if confirming: return
	if event is InputEventMouseButton:
		var pointer:Vector2=make_input_local(event).position
		if event.button_index==MOUSE_BUTTON_LEFT:
			dragging=event.pressed and FRAME.has_point(pointer)
		if event.pressed and FRAME.has_point(pointer):
			if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				zoom=clampf(zoom*(.92 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.09),.66,1.45)
				camera()
	elif event is InputEventMouseMotion and dragging:
		yaw-=event.relative.x*.009
		pitch=clampf(pitch+event.relative.y*.008,.035,1.18)
		camera()

func update_preview() -> void:
	message=""
	Coat.apply(host.rig,host.model,draft)
	host.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE
	queue_redraw()

func select(index:int) -> void:
	category=index
	message=""
	advanced=false
	rebuild()

func preset(index:int) -> void:
	draft=Coat.preset(index)
	draft.decals=original.decals.duplicate()
	update_preview()
	rebuild()

func pattern(index:int) -> void:
	draft.pattern=Coat.PATTERNS[index]
	update_preview()
	rebuild()

func plate(value:int) -> void:
	draft.plate="" if value<0 else "%02d"%(value%100)
	update_preview()
	rebuild()

func color(value:String) -> void:
	var code:=value.strip_edges().trim_prefix("#").to_lower()
	if code.length()!=6 or not Color.html_is_valid(code):
		message="Введите 6 знаков HEX"
		queue_redraw()
		return
	draft[Coat.CHANNELS[category]]=code
	update_preview()
	rebuild()

func hsv(_value:float) -> void:
	var c:=Color.from_hsv(sliders[0].value/360.,sliders[1].value/100.,sliders[2].value/100.)
	draft[Coat.CHANNELS[category]]=c.to_html(false)
	hex.text=c.to_html(false).to_upper()
	update_preview()

func copy_color() -> void:
	host.clipboard=draft[Coat.CHANNELS[category]]
	rebuild()
	message="Цвет скопирован"

func back() -> void:
	if confirming:
		confirming=false
		rebuild()
	elif draft!=original:
		dragging=false
		confirming=true
		rebuild()
	else: discard()

func discard() -> void:
	Coat.apply(host.rig,host.model,original)
	host.close_editor(false)

func apply() -> void:
	if not host.p.set_style(host.selected,draft):
		confirming=false
		message="Ошибка записи профиля"
		rebuild()
		return
	if host.selected==host.p.active:
		Coat.apply(host.game.car,host.model,draft)
	host.game.sound.cue("success")
	host.close_editor(true)

func btn(title:String,x:int,y:int,w:int,h:int,action:Callable,on:=false,tint:=Color.TRANSPARENT) -> Button:
	var b:=Button.new()
	tools.add_child(b)
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.text=title
	b.focus_mode=FOCUS_NONE
	b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed"]:
		var frame:=StyleBoxFlat.new()
		frame.bg_color=Ink.GOLD if on else Ink.GUN
		if tint.a>0: frame.bg_color=tint
		frame.set_border_width_all(3 if on or state!="normal" else 1)
		frame.border_color=Ink.MILK if state!="normal" else (Ink.GOLD if on else Color("44505d"))
		frame.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state,frame)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Ink.INK if on else Ink.MILK)
	b.pressed.connect(host.game.sound.cue.bind("menu"))
	b.pressed.connect(action)
	return b

func draw_symbol(glyph:Control,i:int,tint:Color) -> void:
	var g:=Ink.new(glyph)
	if i==4:
		g.stripes(1,2,2,17,tint)
	elif i==5:
		g.text(0,18,"№",20,tint)
	else:
		for j in 3: g.box(2,2+j*7,20-4*j,4,tint)

func rebuild() -> void:
	if tools:
		remove_child(tools)
		tools.queue_free()
	tools=Control.new()
	add_child(tools)
	sliders.clear()
	queue_redraw()
	if confirming:
		btn("Применить",346,377,182,45,apply,true)
		btn("Не сохранять",542,377,184,45,discard)
		btn("Продолжить",740,377,184,45,back)
		return
	for i in 7:
		if i<4 and Coat.CHANNELS[i] not in host.model.finish.zones: continue
		var b:=btn(CATEGORIES[i],48,148+i*57,197,47,select.bind(i),category==i)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size",15)
		b.text="  "+b.text
		if i>=4:
			var glyph:=Control.new()
			b.add_child(glyph)
			glyph.mouse_filter=MOUSE_FILTER_IGNORE
			glyph.position=Vector2(161,12)
			glyph.draw.connect(draw_symbol.bind(glyph,i,Ink.INK if i==category else Ink.CYAN))
		if i<4:
			var chip:=ColorRect.new()
			b.add_child(chip)
			chip.mouse_filter=MOUSE_FILTER_IGNORE
			chip.color=Color(draft[Coat.CHANNELS[i]])
			chip.position=Vector2(163,11)
			chip.size=Vector2(23,25)
	for i in 5:
		btn(["Сброс вида","Спереди","Сзади","Сбоку","Три четверти"][i],261+i*131,559,124,39,view.bind(i),active_view==i)
	btn("Esc   Назад",48,628,194,44,back)
	btn("Сброс к заводскому",264,628,202,44,preset.bind(host.model.finish.factory))
	btn("Отменить",824,628,174,44,discard)
	btn("Применить",1010,628,219,44,apply,true)
	match category:
		6:
			for i in Coat.NAMES.size():
				var data:=Coat.preset(i)
				var chosen:bool=Coat.CHANNELS.all(func(k): return draft[k]==data[k]) and data.pattern==draft.pattern
				var b:=btn("  "+Coat.NAMES[i],936,153+56*i,292,47,preset.bind(i),chosen)
				b.alignment=HORIZONTAL_ALIGNMENT_LEFT
				for j in 4:
					var chip:=ColorRect.new()
					b.add_child(chip)
					chip.mouse_filter=MOUSE_FILTER_IGNORE
					chip.position=Vector2(179+j*25,10)
					chip.size=Vector2(23,27)
					chip.color=Color(data[Coat.CHANNELS[j]])
		5:
			var n:=int(draft.plate)
			for i in 2:
				var step:=10 if i==0 else 1
				btn("+",953+i*136,201,119,42,plate.bind((n+step)%100 if i==0 else n-n%10+(n+1)%10))
				btn("−",953+i*136,364,119,42,plate.bind(posmod(n-step,100) if i==0 else n-n%10+posmod(n-1,10)))
			btn("Скрыть номер" if draft.plate!="" else "Показать номер",936,454,292,48,plate.bind(-1 if draft.plate!="" else 0))
		4:
			for i in Coat.LABELS.size():
				btn(Coat.LABELS[i],936,160+64*i,292,53,pattern.bind(i),draft.pattern==Coat.PATTERNS[i])
		_: colors()

func colors() -> void:
	var value:String=draft[Coat.CHANNELS[category]]
	btn("Палитра",936,214,139,37,change_mode.bind(false),not advanced)
	btn("Точно  /  HSV",1081,214,147,37,change_mode.bind(true),advanced)
	if advanced:
		var c:=Color(value)
		for i in 3:
			var s:=HSlider.new()
			tools.add_child(s)
			sliders.append(s)
			s.position=Vector2(942,295+i*63)
			s.size=Vector2(280,24)
			s.max_value=360 if i==0 else 100
			s.value=[c.h*360,c.s*100,c.v*100][i]
			s.value_changed.connect(hsv)
	else:
		for i in PALETTE.size():
			var code:String=PALETTE[i]
			btn("",937+i%6*49,266+floori(i/6.)*37,44,32,color.bind(code),code==value,Color(code))
	hex=LineEdit.new()
	tools.add_child(hex)
	hex.position=Vector2(997,461)
	hex.size=Vector2(143,40)
	hex.text=value.to_upper()
	hex.max_length=7
	hex.add_theme_font_size_override("font_size",20)
	hex.text_submitted.connect(color)
	btn("Ввод",1146,461,82,40,func(): color(hex.text))
	btn("Копировать",936,521,141,42,copy_color)
	btn("Вставить",1085,521,143,42,color.bind(host.clipboard)).disabled=host.clipboard==""

func change_mode(value:bool) -> void:
	advanced=value
	rebuild()

func _draw() -> void:
	var g:=Ink.new(self)
	g.polygon([23,20,1257,20,1257,670,1227,700,23,700],g.INK,3,g.STEEL)
	g.polygon([24,21,393,21,357,94,24,94],g.GOLD)
	g.zenit(50,39,39,g.INK)
	g.text(111,73,"ВНЕШНОСТЬ",32,g.INK,229,g.LEFT,g.slant)
	g.text(403,69,host.car.title,27,g.PAPER,440,g.LEFT,g.heavy)
	g.stripes(887,46,5,21,g.RUST)
	g.text(986,65,"ОКРАСКА   /   БЕСПЛАТНО",16,g.CYAN,241,g.RIGHT,g.heavy)
	g.text(49,132,"ЗОНЫ И СХЕМЫ",15,g.PALE,198,g.LEFT,g.heavy)
	g.text(936,134,CATEGORIES[category].to_upper(),19,g.GOLD,290,g.LEFT,g.heavy)
	g.box(261,115,648,432,Color("d4c7ac"))
	g.dots(262,116,Color(g.INK,.20))
	g.stripes(757,129,9,16,Color("b8a689"))
	g.text(280,149,"ЗН   /   "+("—" if draft.plate=="" else draft.plate),18,g.INK,155,g.LEFT,g.heavy)
	draw_texture_rect(host.viewport.get_texture(),FRAME,false)
	g.text(49,569,"ЛКМ    /   Вращение",15,g.PALE,198,g.LEFT,g.heavy)
	g.text(49,593,"Колесо   /   Масштаб",15,g.PALE,198,g.LEFT,g.heavy)
	g.line(48,611,1229,611,g.STEEL,2)
	g.text(483,657,message if message!="" else ("Изменения не сохранены" if draft!=original else "Сохранённый вид"),16,g.GOLD if draft!=original or message!="" else g.PALE,321,g.CENTER,g.heavy)
	if category<4:
		var key:String=Coat.CHANNELS[category]
		for i in 2:
			var x:=937+i*145
			g.text(x,161,["Исходный","Выбранный"][i],14,g.PALE)
			g.box(x,169,140,31,Color(original[key] if i==0 else draft[key]))
		g.text(939,488,"HEX",17,g.PALE)
		if advanced:
			for i in 3:
				g.text(943,288+63*i,["Тон","Насыщенность","Яркость"][i],16,g.MILK)
				g.text(1160,288+63*i,str(int(sliders[i].value))+("°" if i==0 else "%"),16,g.CYAN,62,g.RIGHT)
	elif category==5:
		for i in 2:
			g.text(953+136*i,338,draft.plate[i] if draft.plate!="" else "–",100,g.PAPER,119,g.CENTER,g.heavy)
		g.text(935,543,"На бортах и бампере",16,g.PALE,292,g.CENTER)
	if confirming:
		g.box(25,22,1230,674,Color(g.INK,.82))
		g.box(310,274,650,182,g.GUN)
		g.box(310,274,650,5,g.GOLD)
		g.text(330,339,"Сохранить изменения внешности?",26,g.MILK,611,g.CENTER,g.heavy)
