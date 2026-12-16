extends Button

const Print = preload("res://ui/stamps.gd")
const Parts = preload("res://parts.gd")
const Run = preload("res://run.gd")

var tier := 0
var item_id := 0
var key_id := 0
var tint: Color
var name_line: String
var body: String
var synergy := ""
var left := ""
var right := ""
var units := ""
var tag := ""
var serial := ""
var product := false
var available := true

func setup_card(run: Run, index:int) -> void:
	key_id = index+1
	item_id = run.offers[index]
	tier = run.rarities[index]
	tint = Run.COLORS[tier]
	name_line = Run.NAMES[item_id].to_upper()
	body = Run.DESCRIPTION[item_id]
	if run.has_method("synergy"):
		synergy = run.call("synergy",item_id)
	left = String.num(run.value(item_id),2)
	right = String.num(run.after(index),2)
	units = Run.UNITS[item_id]
	tag = Run.RARITY[tier].to_upper()
	var rank := run.ranks[item_id]
	serial = "УР. %02d   →   %02d"%[rank,rank+1]

func setup_product(profile:RefCounted, id:int) -> void:
	product = true
	key_id = (id-2)%3+1
	item_id = [9,10,11,7,1,9,3][id-2]
	name_line = Parts.NAMES[id].to_upper()
	tint = [Print.GOLD,Print.PALE,Print.CYAN][(id-2)%3]
	tag = "МОДУЛЬ" if id==2 or id>=5 else "ПОСТОЯННО"
	serial = "%d КР." % Parts.PRICE[id]
	match id:
		2:
			body = "Сменный блок. После покупки заберите его со стенда."
			left = str(profile.hull()-(50 if profile.slots.has(id) else 0))
			right = str(int(left)+50)
			units = "прочность с модулем"
		3:
			body = "Усиление рамы для всех следующих вылазок."
			left = str(profile.hull()-(25 if profile.owned[id] else 0))
			right = str(int(left)+25)
			units = "прочность корпуса"
		4:
			body = "Дальнее обнаружение целей во всех вылазках."
			left = "19"
			right = "23"
			units = "м поиска"
		5:
			body="Сменный двигатель. Разгон 21 м/с² вместо 15 м/с²."
			left="16"
			right="21"
			units="м/с без турбины"
		6:
			body="Четыре колеса. Быстрее входите в поворот на песке."
			left="100"
			right="132"
			units="% сцепления комплекта"
		7:
			body="Ускоряет возврат защиты и волны на четверть."
			left="17 / 12"
			right="12.75 / 9"
			units="с до готовности Q / F"
		8:
			body="Съёмная защита кормы. Добавит 35 единиц корпуса."
			left=str(profile.hull()-(35 if profile.mounted.panel>=0 else 0))
			right=str(int(left)+35)
			units="прочность с панелью"
	available = false
	if profile.owned[id]:
		synergy = "Уже приобретено"
		disabled = true
	elif id==4 and not profile.blueprint:
		synergy = "Найдите чертёж в карьере"
		disabled = true
	elif profile.credits<Parts.PRICE[id]:
		synergy = "Не хватает %d кр."%(Parts.PRICE[id]-profile.credits)
	else:
		synergy = "Купить за "+serial.to_lower()
		available = true

func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus"]:
		add_theme_stylebox_override(state,StyleBoxEmpty.new())
	mouse_entered.connect(_lift.bind(true))
	mouse_exited.connect(_lift.bind(false))

var tween: Tween
func _lift(on:bool) -> void:
	if disabled:
		return
	if tween:
		tween.kill()
	tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self,"scale",Vector2.ONE*(1.025 if on else 1.0),.12)
	queue_redraw()

func _draw() -> void:
	var g := Print.new(self)
	var over := is_hovered() and not disabled
	var edge := g.GOLD.lightened(.15) if over else tint
	var paper := g.MILK if over else g.PAPER
	if disabled:
		paper = Color("c1bcad")
		edge = g.PALE
	var outline := [0,0,350,0,350,414,328,436,0,436]
	g.polygon([7,9,357,9,357,423,335,445,7,445],Color(g.INK,.8))
	g.polygon(outline,paper,5 if over else 3,edge)
	g.box(1,1,348,41,edge)
	g.key(11,7,str(key_id),g.MILK)
	g.text(54,28,tag,16,g.INK,174,g.LEFT,g.heavy)
	g.text(233,28,serial,15,g.INK,106,g.RIGHT,g.heavy)
	g.dots(8,50,Color(g.INK,.18))
	g.paint(item_id,Vector2(175,129),tint,1.05)
	g.polygon([0,202,350,186,350,414,328,436,0,436],g.INK)
	g.line(2,202,349,186,g.INK,4)
	g.stripes(12,187,4,8,g.INK)
	if not product:
		for j in 5:
			var x := 270+j*14
			g.polygon([x,177,x+5,168,x+10,177,x+5,183],g.INK if j<=tier else paper,1.5)
	g.text(18,237,name_line,27,tint,314,g.CENTER,g.slant)
	g.block(18,267,314,body,17,g.MILK)
	g.line(24,303,325,303,Color(g.PAPER,.3))
	g.text(15,340,left,24,g.PAPER,123,g.RIGHT,g.heavy)
	g.line(158,332,190,332,tint,3)
	g.line(181,323,191,332,tint,3)
	g.line(181,341,191,332,tint,3)
	g.text(210,340,right,27,tint,122,g.LEFT,g.heavy)
	g.text(19,366,units,16,g.PALE,312,g.CENTER)
	if product or not synergy.is_empty():
		var accent := tint if available else g.PALE
		g.polygon([9,381,341,381,341,408,323,427,9,427],accent if available else g.GUN)
		var lettering := g.INK if available else g.PAPER
		if synergy.length()<=32:
			g.text(14,410,synergy,17,lettering,316,g.CENTER,g.heavy)
		else:
			g.block(13,399,317,synergy,15,lettering)
	else:
		g.stripes(103,398,10,9,Color(g.PALE,.55))
	if tier>=2 and not product:
		g.line(6,45,6,177,edge,2)
		g.line(344,45,344,177,edge,2)
	g.polygon(outline,Color.TRANSPARENT,5 if over else 3,edge)
