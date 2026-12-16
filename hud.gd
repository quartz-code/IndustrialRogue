extends CanvasLayer

const Art = preload("res://art.gd")
var status: Label
var hint: Label
var tools: Label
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
	backing.bg_color = Color("20211ff0")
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
	hint.position.y -= 46
	var small: StyleBoxFlat = backing.duplicate()
	small.content_margin_bottom = 9
	hint.add_theme_stylebox_override("normal",small)
	tools = label(self,"",17,Art.WHITE)
	tools.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	tools.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	tools.grow_vertical = Control.GROW_DIRECTION_BEGIN
	tools.position -= Vector2(26,24)
	tools.add_theme_stylebox_override("normal",small)
	tools.hide()
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast = label(self,"",18,Art.WHITE)
	toast.add_theme_stylebox_override("normal",small)
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	toast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	toast.position.x -= 26
	toast.position.y = 20
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	panel = ColorRect.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.color = Color("201f1be9")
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
	heading.position.y = 94
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

var bar: ProgressBar
var hit: ColorRect

const Run = preload("res://run.gd")
func battle(run: Run) -> void:
	if not bar:
		bar = ProgressBar.new()
		bar.show_percentage = false
		add_child(bar)
		bar.position = Vector2(43,83)
		bar.custom_minimum_size = Vector2(0,0)
		var track := StyleBoxFlat.new()
		track.bg_color = Color("5e5a48")
		bar.add_theme_stylebox_override("background",track)
		bar.size = Vector2(310,6)
		bar.set_custom_minimum_size(Vector2(310,6))
		move_child(panel,-1)
		var fill := StyleBoxFlat.new()
		fill.bg_color = Art.GOLD
		bar.add_theme_stylebox_override("fill",fill)
		hit = ColorRect.new()
		add_child(hit)
		hit.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.show()
	bar.max_value = run.need
	bar.value = run.xp
	hit.color = Color(1,.1,.15,clampf((run.safe-run.immunity+.28)*.88,0,.24))
	var time := ceili(run.seconds)
	status.text = "КОРПУС  %d / %d        %02d:%02d        +%d КР.\nУР. %d      ОПЫТ  %d / %d"%[
		run.hp,run.max_hp,time/60,time%60,run.kills*3,run.level,run.xp,run.need]
	hint.text = "Q    Защита      " + ready_in(run.reloads[0],run.safe_drive)
	tools.text = "F    Волна      " + ready_in(run.reloads[1],0)
	if run.surge>0:
		hint.text += "    •    ×2   %d с"%ceili(run.surge)
	if run.suction>0:
		tools.text += "    •    Сбор   %d с"%ceili(run.suction)
	tools.reset_size()
	tools.offset_left = -26-tools.size.x
	tools.offset_right = -26
	tools.show()

func ready_in(time: float,active: float) -> String:
	if active>0:
		return "активна  %d с"%ceili(active)
	return "%d с"%ceili(time) if time>0 else "готово"

func option(i: int, title: String, tint: Color, action: Callable) -> Button:
	var btn := Button.new()
	panel.add_child(btn)
	btn.anchor_left = .5
	btn.anchor_top = .5
	btn.offset_left = -522+i*357
	btn.offset_top = -150
	btn.size = Vector2(330,346)
	btn.text = title
	btn.add_theme_font_size_override("font_size",22)
	btn.add_theme_color_override("font_color",tint)
	btn.focus_mode = Control.FOCUS_NONE
	btn.pressed.connect(action)
	for state: String in ["normal","hover","pressed","disabled"]:
		var frame := StyleBoxFlat.new()
		frame.bg_color = Color("514534") if state=="hover" else Color("302e28")
		frame.border_color = tint
		frame.set_border_width_all(2)
		frame.border_width_top = 10
		frame.corner_radius_top_left = 3
		frame.corner_radius_bottom_right = 3
		frame.shadow_size = 8
		btn.add_theme_stylebox_override(state,frame)
	return btn

func cards(run: Run, action: Callable) -> void:
	menu("УР. %d    /    Выберите усиление"% (run.level-run.pending+1))
	for i in 3:
		var id := run.offers[i]
		var tier := run.rarities[i]
		var tint: Color = Run.COLORS[tier]
		var card := option(i,"",tint,action.bind(i,run.generation))
		card.tooltip_text = Run.DESCRIPTION[id]
		card.draw.connect(print_card.bind(card,id,tint,i+1,tier,run))
	var footer := label(panel,"R     Заменить все три карты    •    1 раз за смену" if run.rerolls else "Замена использована",20,Art.MINT)
	footer.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.position.y -= 86

func print_card(card: Button,id: int,tint: Color,key: int,tier: int,run: Run) -> void:
	var font := ThemeDB.fallback_font
	var paper := Color("efe2bf")
	card.draw_rect(Rect2(3,10,324,157),paper)
	for i in 12:
		var x := 8+26*i
		card.draw_colored_polygon(PackedVector2Array([Vector2(x,166),Vector2(x+9,155),Vector2(x+22,155),Vector2(x+13,166)]),Art.INK)
	card.draw_rect(Rect2(15,21,34,32),Art.INK)
	card.draw_string(font,Vector2(15,45),str(key),HORIZONTAL_ALIGNMENT_CENTER,34,21,paper)
	card.draw_string(font,Vector2(50,44),"СЕРИЯ   /   "+Run.RARITY[tier].to_upper(),HORIZONTAL_ALIGNMENT_RIGHT,261,15,Art.INK)
	card.draw_circle(Vector2(165,99),49,Art.INK)
	card.draw_arc(Vector2(165,99),54,0,TAU,48,Art.INK,2,true)
	emblem(card,id,tint)
	card.draw_string(font,Vector2(0,205),Run.NAMES[id].to_upper(),HORIZONTAL_ALIGNMENT_CENTER,330,24,tint)
	card.draw_string(font,Vector2(0,232),"УРОВЕНЬ   %02d"%(run.ranks[id]+1),HORIZONTAL_ALIGNMENT_CENTER,330,15,paper)
	card.draw_line(Vector2(26,247),Vector2(304,247),Color(paper,.28))
	var numbers := "%.2f    →    %.2f"%[run.value(id),run.after(key-1)]
	card.draw_string(font,Vector2(0,285),numbers,HORIZONTAL_ALIGNMENT_CENTER,330,23,paper)
	card.draw_string(font,Vector2(0,316),Run.UNITS[id],HORIZONTAL_ALIGNMENT_CENTER,330,17,tint)

# Ломаные пиктограммы в локальных координатах карточки.
func emblem(button: Button, id: int, tint: Color) -> void:
	var strokes: Array[PackedVector2Array] = [
		PackedVector2Array([Vector2(7,-24),Vector2(-16,3),Vector2(0,3),Vector2(-6,23),Vector2(18,-5),Vector2(3,-5),Vector2(7,-24)]),
		PackedVector2Array([Vector2(-29,4),Vector2(-14,4),Vector2(-7,-16),Vector2(3,19),Vector2(13,-6),Vector2(19,4),Vector2(29,4)]),
		PackedVector2Array([Vector2(-17,-18),Vector2(-17,9),Vector2(0,19),Vector2(17,9),Vector2(17,-18)]),
		PackedVector2Array([Vector2(0,-19),Vector2(-19,-11),Vector2(-14,8),Vector2(0,20),Vector2(14,8),Vector2(19,-11),Vector2(0,-19)]),
		PackedVector2Array([Vector2(-27,0),Vector2(0,-16),Vector2(27,0),Vector2(0,16),Vector2(-27,0)]),
		PackedVector2Array([Vector2(-22,13),Vector2(-22,-7),Vector2(0,-20),Vector2(22,-7),Vector2(22,13)])]
	button.draw_set_transform(Vector2(165,99))
	for i in 3:
		var y := 10*i-12
		button.draw_line(Vector2(-40+i*5,y+8),Vector2(40-i*5,y-7),Color(tint,.16),8)
	match id:
		6:
			button.draw_rect(Rect2(-6,-24,12,48),tint)
			button.draw_rect(Rect2(-24,-6,48,12),tint)
		7:
			button.draw_arc(Vector2.ZERO,23,-PI/2,PI,32,tint,5,true)
			button.draw_line(Vector2.ZERO,Vector2(14,-14),tint,5,true)
		8:
			for i in 3:
				button.draw_arc(Vector2(0,13-i*13),12,0,PI,16,tint,4,true)
		_:
			button.draw_polyline(strokes[id],tint,5,true)
	if id==4:
		button.draw_circle(Vector2.ZERO,6,tint)
	button.draw_set_transform(Vector2.ZERO)
