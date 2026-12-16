extends CanvasLayer

const Art = preload("res://art.gd")
var status: Label
var hint: Label
var toast: Label
var cross: Label
var fade := 0.0
var panel: ColorRect

func label(parent: Node, title: String, size: int, tint := Art.WHITE) -> Label:
	var item := Label.new()
	parent.add_child(item)
	item.text = title
	item.add_theme_font_size_override("font_size",size)
	item.add_theme_color_override("font_color",tint)
	item.add_theme_color_override("font_outline_color",Art.INK)
	item.add_theme_constant_override("outline_size",6)
	return item

func _ready() -> void:
	status = label(self,"",20)
	status.position = Vector2(26,20)
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("151923ec")
	backing.content_margin_left = 16
	backing.content_margin_right = 24
	backing.content_margin_top = 9
	backing.content_margin_bottom = 20
	backing.border_width_left = 5
	backing.border_color = Art.GOLD
	backing.corner_radius_bottom_right = 3
	status.add_theme_stylebox_override("normal",backing)
	cross = label(self,"+",22,Art.MINT)
	cross.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	hint = label(self,"",18,Art.MINT)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position.x = 26
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.position.y -= 30
	var small: StyleBoxFlat = backing.duplicate()
	small.content_margin_bottom = 9
	hint.add_theme_stylebox_override("normal",small)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inspect=label(self,"",18)
	inspect.add_theme_stylebox_override("normal",small)
	inspect.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	inspect.grow_vertical=Control.GROW_DIRECTION_BEGIN
	inspect.position=Vector2(26,get_viewport().get_visible_rect().size.y-92)
	inspect.hide()
	toast = label(self,"",18,Art.WHITE)
	toast.add_theme_stylebox_override("normal",small)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toast.position.x -= 26
	toast.position.y = 76
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel = ColorRect.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = Color("101622e8")
	panel.hide()

func note(title: String) -> void:
	toast.text = title
	toast.reset_size()
	toast.offset_left = -26-toast.size.x
	toast.offset_right = -26
	fade = 3.6

func _process(delta: float) -> void:
	fade = maxf(0,fade-delta)
	hint.reset_size()
	status.reset_size()
	toast.modulate.a = minf(1,fade*3)

func menu(title: String) -> void:
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	move_child(panel,-1)
	panel.show()
	var heading := label(panel,title,34)
	heading.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	heading.position.y = 46
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

const Run = preload("res://run.gd")
const Sheet = preload("res://ui/sheet.gd")
const Instruments = preload("res://ui/instruments.gd")
const Ink = preload("res://ui/ink.gd")
var gauges: Instruments
var receipt: Label

func battle(run: Run, actor: Node3D) -> void:
	if not gauges:
		gauges = Instruments.new()
		add_child(gauges)
		gauges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gauges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status.hide()
	hint.hide()
	gauges.show()
	gauges.update(run,actor)

func hide_battle() -> void:
	if gauges:
		gauges.hide()
	status.show()
	hint.show()

func place(item: Control, x: float,y: float, w: float,h: float) -> void:
	panel.add_child(item)
	item.anchor_left = .5
	item.anchor_top = .5
	item.position = panel.size*.5 + Vector2(x,y)
	item.size = Vector2(w,h)
	item.pivot_offset = item.size*.5

func button(title: String,x: float,y: float,width: float, action: Callable) -> Button:
	var btn := Button.new()
	btn.text = title
	btn.add_theme_font_size_override("font_size",18)
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_color_override("font_color",Ink.INK)
	btn.add_theme_color_override("font_hover_color",Ink.INK)
	for state in ["normal","hover","pressed"]:
		var frame := StyleBoxFlat.new()
		frame.bg_color = Ink.GOLD if state=="normal" else Ink.PAPER
		frame.skew = Vector2(.12,0)
		frame.border_width_bottom = 4
		frame.border_color = Ink.RUST
		btn.add_theme_stylebox_override(state,frame)
	btn.pressed.connect(action)
	place(btn,x,y,width,46)
	return btn

func present(card: Sheet,i: int,action: Callable) -> void:
	place(card,-553+i*378,-234,350,436)
	card.pressed.connect(action)
	var t := card.create_tween().set_parallel()
	t.tween_property(card,"position:y",card.position.y,.17).from(card.position.y+35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(card,"modulate:a",1.0,.13).from(.0)

func cards(run: Run, action: Callable, reroll: Callable) -> void:
	menu("УР. %02d    /    ИНЖЕНЕРНЫЙ ОТДЕЛ"%(run.level-run.pending+1))
	for i in 3:
		var card := Sheet.new()
		card.setup_card(run,i)
		present(card,i,action.bind(i,run.generation))
	var btn := button("R     Заменить предложения   ×1" if run.rerolls else "Замена использована",-186,253,372,reroll)
	btn.disabled = run.rerolls==0

var inspect:Label
const Parts=preload("res://parts.gd")

func show_part(profile,serial:int,index:int,taking:bool) -> void:
	var kind:String=Parts.spec(serial).kind
	var config:Dictionary=profile.mounted.duplicate()
	if index<0:
		for idx:int in Parts.MOUNTS:
			if Parts.MOUNTS[idx].kind==kind:
				index=idx
				if profile.at(idx)<0: break
	var current:Dictionary=profile.stats(config)
	var key:String=Parts.MOUNTS[index].key
	config[key]=-1 if taking else serial
	var after:Dictionary=profile.stats(config)
	var fields:Array
	match kind:
		"motor": fields=["speed","accel"]
		"wheel": fields=["grip"]
		"cell": fields=["shield","wave"]
		"cooler": fields=["interval"]
		"armor": fields=["hull"]
		_: fields=[["speed","accel"],["radius"],["hull"]][serial]
	var names:={"speed":"Скорость, м/с","accel":"Разгон, м/с²","grip":"Сцепление на песке, %","shield":"Откат Q, с","wave":"Откат F, с","interval":"Пауза импульсов, с","hull":"Корпус","radius":"Сбор, м"}
	var text:=Parts.title(serial).to_upper()
	var gain:=0.
	for field in fields:
		var low:bool=field in ["wave","shield","interval"]
		var a:float=current[field]
		var b:float=after[field]
		var change:float=b-a
		if low and a>0 and b>0: change=-change
		gain+=change
		text+="\n%s    %s  →  %s"%[names[field],str(a) if a>0 else "—",str(b) if b>0 else "—"]
	if serial<3: text+="\n"+Parts.LINKS[serial]
	inspect.text=text
	inspect.add_theme_color_override("font_color",Color("89efa5") if gain>0 else (Color("ff8876") if gain<0 else Art.WHITE))
	inspect.reset_size()
	inspect.offset_top=-97-inspect.size.y
	inspect.offset_bottom=-97
	inspect.show()

func store(profile: RefCounted,purchase: Callable,message:String,page:int,change_page:Callable) -> void:
	menu("СКЛАД    /    БАЛАНС   %d КР."%profile.credits)
	for i in 3:
		var card := Sheet.new()
		var id:=2+page*3+i
		if id>=Parts.PRICE.size():
			card.free()
			break
		card.setup_product(profile,id)
		present(card,1 if page==2 else i,purchase.bind(id))
	var line := label(panel,message if message else "Возврат списанной техники оплачивает сотрудник.",18,Ink.PAPER)
	line.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	line.position.y -= 100
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button("Tab    Раздел  %d / 3    →"%(page+1),8,278,244,change_page)
	button("Esc   Закрыть",-234,278,222,func(): get_parent().resume(0))

const OPTIONS := [
	["volume","Громкость",0,1,.05],["sensitivity","Мышь",.3,2,.1],
	["fullscreen","Полный экран",0,1,1],["quality","Графика",0,2,1],
	["shake","Движение камеры",0,1,.05],["fov","Обзор в кабине",68,90,1]]
func pause(settings: Dictionary, changed: Callable, resume_callable: Callable) -> void:
	menu("ПАУЗА    /    НАСТРОЙКИ")
	for i in OPTIONS.size():
		var option: Array = OPTIONS[i]
		var y := -208+i*67
		var text := label(panel,option[1],22)
		text.position = panel.size*.5+Vector2(-320,y+6)
		var value := label(panel,"",20,Ink.CYAN)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.position = panel.size*.5+Vector2(32,y+6)
		value.size = Vector2(220,32)
		update_option(option,settings,value)
		for signum in [-1,1]:
			button("−" if signum<0 else "+",113+signum*152,y,58,adjust.bind(option,settings,value,changed,signum))
	button("Esc    Продолжить",-160,238,320,resume_callable)

func adjust(item: Array, settings: Dictionary, value: Label, changed: Callable, direction: int) -> void:
	var next := clampf(float(settings[item[0]])+direction*float(item[4]),item[2],item[3])
	changed.call(item[0],bool(next) if item[0]=="fullscreen" else next)
	update_option(item,settings,value)

func update_option(item: Array,settings: Dictionary,value: Label) -> void:
	var current: Variant = settings[item[0]]
	match item[0]:
		"quality": value.text = ["Экономная","Средняя","Высокая"][int(current)]
		"fullscreen": value.text = "Да" if current else "Нет"
		"fov": value.text = "%d°"%int(current)
		_: value.text = "%d %%"%roundi(float(current)*100)

func result(win: bool,kills: int,reward: int,level: int) -> void:
	dismiss_result()
	fade = 0
	receipt = label(self,("СМЕНА ЗАКРЫТА" if win else "ЭВАКУАЦИЯ")+"    /    +%d КР.\nРоботы   %d      •      Уровень   %d\nСледующая смена утверждена без вашего участия."%[reward,kills,level],22)
	receipt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var frame := StyleBoxFlat.new()
	frame.bg_color = Ink.INK
	frame.border_width_top = 9
	frame.border_color = Ink.GOLD if win else Ink.RED
	frame.set_content_margin_all(24)
	receipt.add_theme_stylebox_override("normal",frame)
	receipt.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var t := receipt.create_tween()
	t.tween_property(receipt,"modulate:a",1.,.15).from(0.)
	t.tween_interval(4.5)
	t.tween_property(receipt,"modulate:a",0.,.35)
	t.tween_callback(receipt.queue_free)

func dismiss_result() -> void:
	if is_instance_valid(receipt):
		receipt.hide()
		receipt.queue_free()

func selected(index: int) -> void:
	var item := panel.get_child(index+1) as Sheet
	var pop := label(self,"✓  "+item.name_line,26,item.tint)
	pop.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	var t := pop.create_tween().set_parallel()
	t.tween_property(pop,"position:y",pop.position.y-85,.46)
	t.tween_property(pop,"modulate:a",0.,.46)
	t.chain().tween_callback(pop.queue_free)

func transition() -> void:
	var cover := ColorRect.new()
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.color = Ink.INK
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var t := cover.create_tween()
	t.tween_property(cover,"modulate:a",0.,.19)
	t.tween_callback(cover.queue_free)
