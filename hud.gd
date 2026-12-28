extends CanvasLayer

const Art = preload("res://art.gd")
var status: Label
var hint: Label
var toast: Label
var workshop:=preload("res://ui/workshop.gd").new()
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
	hint = label(self,"",18,Art.MINT)
	hint.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	hint.position.x = 26
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.position.y -= 30
	var small: StyleBoxFlat = backing.duplicate()
	small.content_margin_bottom = 9
	hint.add_theme_stylebox_override("normal",small)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(workshop)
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
	item.set_anchors_preset(Control.PRESET_CENTER)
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

func store(message:String) -> void:
	menu("")
	var supply:=preload("res://ui/supply.gd").new()
	place(supply,-640,-360,1280,720)
	supply.open(get_parent(),message)

func menu_button(title:String,x:int,y:int,width:int,action:Callable,active:=false,px:=19) -> Button:
	var b:Button=button(title,x,y,width,action)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.focus_mode=Control.FOCUS_ALL
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",px)
	for state in ["normal","hover","pressed","focus"]:
		var frame:=StyleBoxFlat.new()
		frame.content_margin_left=26
		frame.content_margin_right=38
		frame.bg_color=(Ink.GOLD if state=="normal" else Ink.PAPER) if active else (Ink.GUN if state=="normal" else Color("374350"))
		if state=="focus":
			frame.draw_center=false
			frame.set_border_width_all(2)
			frame.border_color=Ink.MILK
		frame.skew=Vector2(.12,0)
		b.add_theme_stylebox_override(state,frame)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Ink.INK if active else Ink.MILK)
	b.size.y=54 if active else 46
	return b

const OPTIONS := [
	["volume","Громкость"],["sensitivity","Чувствительность мыши"],
	["fullscreen","Полный экран"],["quality","Графика"],
	["shake","Тряска камеры"],["fov","Обзор в кабине"]]

func settings(values:Dictionary,changed:Callable,back:Callable) -> void:
	menu("Настройки")
	for i in OPTIONS.size():
		var key:String=OPTIONS[i][0]
		var y:=-218+i*66
		var text:=label(panel,OPTIONS[i][1],20)
		place_label(text,-368,y,318)
		if key=="fullscreen":
			var toggle:=CheckButton.new()
			place(toggle,235,y,133,42)
			toggle.button_pressed=values[key]
			toggle.text="Вкл." if toggle.button_pressed else "Выкл."
			toggle.add_theme_font_size_override("font_size",18)
			toggle.toggled.connect(func(on:bool):
				toggle.text="Вкл." if on else "Выкл."
				changed.call("fullscreen",on))
		elif key=="quality":
			var select:=OptionButton.new()
			place(select,-30,y,398,42)
			for option in ["Экономная","Средняя","Высокая"]: select.add_item(option)
			select.select(values[key])
			select.item_selected.connect(func(index:int): changed.call("quality",index))
		else:
			var limits:Vector2=preload("res://preferences.gd").LIMITS[key]
			var slider:=HSlider.new()
			place(slider,-30,y,292,42)
			for state in ["slider","grabber_area","grabber_area_highlight"]:
				var track:=StyleBoxFlat.new()
				track.bg_color=Color("475461") if state=="slider" else Ink.CYAN
				track.content_margin_top=3
				track.content_margin_bottom=3
				track.set_corner_radius_all(3)
				slider.add_theme_stylebox_override(state,track)
			slider.min_value=limits.x
			slider.max_value=limits.y
			slider.step=1. if key=="fov" else .05
			slider.value=values[key]
			var value:=label(panel,option_text(key,slider.value),19,Ink.CYAN)
			place_label(value,269,y,99)
			value.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
			# Preview while dragging and save once on release. Keys apply immediately.
			slider.drag_started.connect(func(): slider.set_meta("drag",true))
			slider.drag_ended.connect(func(updated:bool):
				slider.remove_meta("drag")
				if updated: changed.call(key,slider.value))
			slider.value_changed.connect(func(amount:float):
				value.text=option_text(key,amount)
				if not slider.has_meta("drag"): changed.call(key,amount))
	var close:=menu_button("Esc    Назад",-152,218,304,back,true)
	close.alignment=HORIZONTAL_ALIGNMENT_CENTER
	close.grab_focus()

func place_label(item:Label,x:int,y:int,w:int) -> void:
	item.set_anchors_preset(Control.PRESET_CENTER)
	item.position=panel.size*.5+Vector2(x,y)
	item.size=Vector2(w,42)
	item.vertical_alignment=VERTICAL_ALIGNMENT_CENTER

func option_text(key:String,amount:float) -> String:
	return "%d°"%int(amount) if key=="fov" else "%d %%"%roundi(amount*100)

func result(win: bool,kills: int,reward: int,level: int) -> void:
	dismiss_result()
	fade = 0
	receipt = label(self,("ЭВАКУАЦИЯ" if win else "ПОРАЖЕНИЕ")+"    /    +%d КР.\nРоботы   %d      •      Уровень   %d\nСледующая смена утверждена без вашего участия."%[reward,kills,level],22)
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
