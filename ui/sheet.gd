extends Button

const Print = preload("res://ui/stamps.gd")
const Parts = preload("res://parts.gd")
const Run = preload("res://run.gd")
const Eng = Run.Engineering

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
var quantity:=""
var paired:=false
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
	paired=id>=10
	key_id = (id-2)%3+1
	item_id = [9,10,11,7,1,9,3,7,7,2,7,1,9,7,18,19,20,21,22][id-2]
	name_line = Parts.NAMES[id].to_upper()
	tint = [Print.GOLD,Print.PALE,Print.CYAN][(id-2)%3]
	tag = "МОДУЛЬ" if id==2 or id>=5 else "ПОСТОЯННО"
	serial = "%d КР." % Parts.PRICE[id]
	match id:
		2:
			var part:=Parts.spec(2)
			body = "Поле в радиусе %d м снижает урон на %d%%. Расход %d ед/с."%[Eng.FIELD_RANGE,part.mitigation*100,part.drain]
			left = str(profile.hull()-(part.hp if profile.slots.has(id) else 0))
			right = str(int(left)+part.hp)
			units = "прочность с модулем"
		3:
			body = "Усиление рамы для всех следующих вылазок."
			left = str(profile.hull()-(Eng.FRAME_HP if profile.owned[id] else 0))
			right = str(int(left)+Eng.FRAME_HP)
			units = "прочность корпуса"
		4:
			body = "Дальнее обнаружение целей во всех вылазках."
			left = str(int(Eng.ZENIT.reach))
			right = str(int(Eng.ZENIT.reach+Eng.SCANNER_RANGE))
			units = "м поиска"
		5:
			var motor:=Parts.spec(4)
			body="%d л. с. при массе %d кг. Нагрев до %d °C/с."%[motor.power,motor.mass,motor.heat]
			var config:Dictionary=profile.mounted.duplicate()
			config.engine=3
			left=String.num(profile.stats(config).speed,2)
			config.engine=4
			right=String.num(profile.stats(config).speed,2)
			units="м/с при смене МК-I на МК-II"
		6:
			body="Четыре колеса. Быстрее входите в поворот на песке."
			left="100"
			right="132"
			units="% сцепления комплекта"
		7:
			var cell:=Parts.spec(6)
			body="%d ед., заряд +%d ед/с. Откат короче на %d%%."%[cell.capacity,cell.regen,(1.-cell.factor)*100]
			var config:Dictionary=profile.mounted.duplicate()
			config.battery=5
			var standard:Dictionary=profile.stats(config)
			config.battery=6
			var reserve:Dictionary=profile.stats(config)
			left="%d / %d"%[standard.shield,standard.wave]
			right=("%.2f / %d"%[reserve.shield,reserve.wave]).replace(".",",")
			units="с до готовности Q / F"
		8:
			var hp:int=Parts.spec(8).hp
			body="Съёмная защита кормы. Добавит %d единиц корпуса."%hp
			left=str(profile.hull()-(hp if profile.mounted.panel>=0 else 0))
			right=str(int(left)+hp)
			units="прочность с панелью"
		9:
			body="Две секции для МК-II. Масса %d кг. Установка под капотом."%Parts.spec(17).mass
			left=str(Parts.spec(7).cooling)
			right=str(Parts.spec(17).cooling)
			units="°C/с охлаждения"
		10:
			body="При сильном газе даёт тягу. Расход 8 ед/с, нагрев +5 °C/с."
			left="+6 м/с"
			right="+3 м/с²"
			units="прибавка до учёта массы"
		11:
			body="Притягивает шестерёнки с большего расстояния. Масса 35 кг."
			left="+7"
			right="35"
			units="метров сбора   /   кг"
		12:
			body="Штатный двигатель на 180 л. с. Нагрев до 3 °C/с. Масса 180 кг."
			left="16 м/с"
			right="15 м/с²"
			units="при эталонной массе"
		13:
			body="Штатная резина. Одно колесо на каждую ступицу."
			left="25 кг"
			right="25%"
			units="масса и сцепление одного колеса"
		14:
			body="Базовая батарея массой 30 кг. Откат Q и F за 17 и 12 с."
			left="100 ед."
			right="+5 ед/с"
			units="запас и восстановление"
		15:
			body="Штатное охлаждение для МК-I. Интервал импульса 0,64 с."
			left="40 кг"
			right="5 °C/с"
			units="масса и отвод тепла"
	if id>=16:
		key_id=1+(id-16)%2
		var part:=Parts.spec(Parts.PRODUCTS[id])
		body=part.description+" • %d кг"%part.mass
		if id==20:
			tag="СУО"
			left="2,5 ед/с"
			right="1 °C/с"
			units="энергия и нагрев в авторежиме"
		else:
			tag="АВТО" if part.auto else "РУЧНОЕ"
			body+=". "+("Крыша и борта" if id in [16,18] else "Крыша")+". %.2f ед. • %.1f °C/выстрел"%[part.energy,part.thermal]
			left=("8 × " if id==18 else "")+str(part.damage)
			right="%.1f / с"%(1./part.period)
			units="урон и темп   •   %d м"%part.reach
	if id not in [3,4]:
		var counts:Dictionary=profile.counts(Parts.PRODUCTS[id])
		quantity="Всего %d    /    Установлено %d    /    Свободно %d"%[counts.total,counts.installed,counts.free]
	available = false
	if id in [3,4] and profile.owned[id]:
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
	if quantity.is_empty():
		g.paint(item_id,Vector2(175,129),tint,1.05)
	else:
		g.paint(item_id,Vector2(175,100),tint,.82)
		g.box(8,158,334,27,g.INK)
		g.text(13,177,quantity,14,g.MILK,324,g.CENTER,g.heavy)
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
	if paired:
		g.line(181,319,171,343,tint,3)
	else:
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
