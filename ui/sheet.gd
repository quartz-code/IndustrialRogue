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
var detailed:=false
var product_id:=-1
var free_count:=0
var purchase_button:Button
var sample:SubViewport
const BRIEF := [
	"Снижает получаемый урон","Укрепляют все машины","Видит врагов дальше",
	"Больше мощности","Лучше держат дорогу на песке","Быстрее заряжает способности",
	"Защищает машину сзади","Отводит больше тепла","Ускоряет на полном газу",
	"Притягивает добычу","Базовый двигатель","Комплект из четырёх колёс",
	"Базовый аккумулятор","Охлаждает двигатель","Скорострельный пулемёт",
	"Пушка с пробитием","Дробовик для ближнего боя","Ракеты с уроном по площади",
	"Включает автоогонь","30 мм  ·  100 мм  ·  ПТУР","Автопушка  ·  АГС  ·  ПТУР","Тяжёлый навесной удар","Серия из трёх мин","Сменный пулемётный короб","Автоподача боезапаса"]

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
	product_id=id
	paired=id>=10
	key_id = Parts.SHOP[Parts.shop_page(id)].find(id)+1
	item_id = [5,3,4,7,1,9,3,7,1,2,7,1,9,7,18,19,20,21,22,23,24,25,26,27,-1][id-2]
	name_line = Parts.NAMES[id]
	tint = [Print.GOLD,Print.PALE,Print.CYAN][(id-2)%3]
	var cost:int=profile.price(id)
	serial = "%d КР."%cost if cost>0 else "Макс."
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
			left=String.num(profile.stats(config).speed,2).trim_suffix(".0").replace(".",",")
			config.engine=4
			right=String.num(profile.stats(config).speed,2).trim_suffix(".0").replace(".",",")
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
	if id==Parts.DRONE_PRODUCT:
		quantity="В парке %d   ·   Свободно %d"%[profile.drones,profile.drones]
		body="Один дрон на установку. Два ускоряют замену на %d%%. Остальные работают параллельно."%roundi(100*(Parts.PAIR_RATE-1.))
		left=str(profile.drones)
		right=str(mini(profile.drones+1,Parts.DRONE_PRICES.size()+1))
		paired=false
		units="дронов снабжения"
	elif id>=16:
		var part:=Parts.spec(Parts.PRODUCTS[id])
		body=part.description+" • %d кг"%part.mass
		if Parts.PRODUCTS[id] in Parts.MORTARS:
			body+=". Дальность %d–%d м. Полёт %.2f с. Цикл зарядки %.2f с."%[part.minimum,part.reach,part.flight,part.eject+part.reload]
			left="%d × %d"%[part.volley,part.damage]
			right="%.1f м"%part.blast
			units="выстрелы × урон   /   радиус"
		elif Parts.PRODUCTS[id] in Parts.MODULES:
			body+=". Крыша. Магазины на %d и %d выстр. %d ПТУР, пополнение за %d с."%[part.magazine,part.secondary.magazine,Parts.ATGM.rounds,Parts.ATGM.refill]
			left=str(part.damage)
			right=str(part.secondary.damage)
			units="урон за выстрел  •  осн. / доп."
		elif id==20:
			left="2,5 ед/с"
			right="1 °C/с"
			units="энергия и нагрев в авторежиме"
		else:
			body+=". %d выстр. "%part.magazine+("Крыша и борта" if id in [16,18] else "Крыша")+". "+("%.2f ед. • %.1f °C/выстрел"%[part.energy,part.thermal]).replace(".",",")
			left=("8 × " if id==18 else "")+str(part.damage)
			right=("%.1f / с"%(1./part.period)).replace(".",",")
			units="урон и темп   •   %d м"%part.reach
	if id not in [3,4,Parts.DRONE_PRODUCT]:
		var counts:Dictionary=profile.counts(Parts.PRODUCTS[id])
		free_count=counts.free
		quantity="Всего %d  ·  Занято %d  ·  Свободно %d"%[counts.total,counts.installed,counts.free]
	available = false
	if cost==0:
		synergy="Парк укомплектован"
		disabled=true
	elif id in [3,4] and profile.owned[id]:
		synergy = "Уже приобретено"
		disabled = true
	elif id==4 and not profile.blueprint:
		synergy = "Найдите чертёж в карьере"
		disabled = true
	elif profile.credits<cost:
		synergy = "Не хватает %d кр."%(cost-profile.credits)
	else:
		synergy = "Купить за "+serial.to_lower()
		available = true
	# Only the clearly labelled action spends credits. The illustration is inert.
	mouse_filter=MOUSE_FILTER_IGNORE
	purchase_button=Button.new()
	add_child(purchase_button)
	purchase_button.size=Vector2(260,48)
	purchase_button.position=Vector2(18,366)
	purchase_button.flat=true
	purchase_button.focus_mode=FOCUS_NONE
	purchase_button.disabled=not available
	purchase_button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if available else Control.CURSOR_ARROW
	for state in ["normal","pressed","hover","focus","disabled"]:
		purchase_button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	purchase_button.mouse_entered.connect(queue_redraw)
	purchase_button.mouse_exited.connect(queue_redraw)
	purchase_button.pressed.connect(pressed.emit)

func _ready() -> void:
	if product and (item_id in Parts.MORTARS or item_id in Parts.MODULES or item_id in [27,-1]):
		sample=SubViewport.new()
		sample.size=Vector2i(530,380)
		sample.transparent_bg=true
		sample.own_world_3d=true
		sample.render_target_update_mode=SubViewport.UPDATE_ONCE
		add_child(sample)
		var stage:=Node3D.new()
		sample.add_child(stage)
		if item_id==-1:
			var bot:=preload("res://models/supply.gd").drone()
			stage.add_child(bot)
			bot.position.y=.12
			bot.get_node("Yoke").hide()
			for s in [-1,1]: bot.get_node("Jaw%d"%s).position.x=s*.15
		else: preload("res://models/turret.gd").create(stage,item_id)
		var camera:=Camera3D.new()
		stage.add_child(camera)
		camera.fov=31.
		camera.position=Vector3(3.47,2.38,-2.36)
		if item_id in Parts.MORTARS: camera.look_at(Vector3(0,.863,-.17))
		else:
			var focus:=Vector3.ZERO if item_id==-1 else Vector3(0,.38,-.31)
			camera.position=focus+Vector3(1,.55,-.91)*(1.13 if item_id==-1 else (1.95 if item_id==27 else 2.45))
			camera.look_at(focus)
		camera.environment=Environment.new()
		camera.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
		camera.environment.ambient_light_color=Color("e1e9fa")
		camera.environment.ambient_light_energy=1.33 if item_id in [23,24,27] else .75
		var light:=DirectionalLight3D.new()
		stage.add_child(light)
		light.rotation_degrees=Vector3(-46,136,0)
		light.light_energy=1.35
		if item_id in [23,24,27]:
			var fill:=DirectionalLight3D.new()
			stage.add_child(fill)
			fill.rotation_degrees=Vector3(-32,-52,0)
			fill.light_energy=1.28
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

func draw_product(g:Print) -> void:
	var over:=available and purchase_button.is_hovered()
	g.box(0,0,296,432,Color("1c2531"))
	var height:=128 if detailed else 197
	g.box(0,0,296,height,Color("d6dfdd"))
	if sample:
		var w:=height*530./380.
		g.box(0,0,296,height,Color("364250"))
		draw_texture_rect(sample.get_texture(),Rect2((296-w)*.5,0,w,height),false)
	else: g.paint(item_id,Vector2(148,height*.5),tint,.65 if detailed else .93)
	if detailed:
		g.text(16,159,name_line,21,g.MILK,264,g.LEFT,g.heavy)
		g.text(16,185,Parts.spec(item_id).get("maker","ВЕКТОР") if sample and item_id>=0 else (quantity if quantity else "Для всех машин"),15,g.PALE,264)
		canvas_text(body,209)
		g.box(16,282,264,1,Color("394556"))
		g.text(16,314,left+("    /    " if paired else "    →    ")+right,21,g.MILK,264,g.CENTER,g.heavy)
		g.text(16,340,units,15,g.PALE,264,g.CENTER)
	else:
		g.text(18,238,name_line,22,g.MILK,260,g.LEFT,g.heavy)
		g.text(18,269,("Короб · %d патронов"%Parts.spec(27).magazine if item_id==27 else BRIEF[product_id-2]),17,g.PALE,260)
		if item_id==-1:
			g.text(18,298,quantity,15,g.CYAN,264)
			g.text(18,328,"Один +%d%%   ·   Пара +%d%%"%[roundi(100*(Parts.SERVICE_RATE-1.)),roundi(100*(Parts.SERVICE_RATE*Parts.PAIR_RATE-1.))],15,g.GOLD,264)
		elif sample: g.text(18,298,Parts.spec(item_id).get("maker","ВЕКТОР"),15,g.GOLD,264,g.LEFT,g.heavy)
		if free_count>0: g.text(18,332,"На полке  ×%d"%free_count,16,g.CYAN,260)
	if available:
		g.box(18,366,260,48,g.PAPER if over else g.GOLD)
		g.box(29,377,26,26,Color(g.INK,.12))
		g.text(29,396,str(key_id),16,g.INK,26,g.CENTER,g.heavy)
		g.text(58,396,synergy,17,g.INK,212,g.CENTER,g.heavy)
	else:
		g.text(18,397,serial.to_lower(),18,g.MILK,86,g.LEFT,g.heavy)
		g.text(107,396,synergy,15,g.PALE,171,g.RIGHT)

func canvas_text(value:String,y:int) -> void:
	var font:=ThemeDB.fallback_font
	var px:=16
	while px>12 and font.get_multiline_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,264,px).y>74: px-=1
	draw_multiline_string(font,Vector2(16,y+9),value,HORIZONTAL_ALIGNMENT_LEFT,264,px,-1,Print.MILK)

func _draw() -> void:
	var g := Print.new(self)
	if product:
		draw_product(g)
		return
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
	if not synergy.is_empty():
		var accent := tint if available else g.PALE
		g.polygon([9,381,341,381,341,408,323,427,9,427],accent if available else g.GUN)
		var lettering := g.INK if available else g.PAPER
		if synergy.length()<=32:
			g.text(14,410,synergy,17,lettering,316,g.CENTER,g.heavy)
		else:
			g.block(13,399,317,synergy,15,lettering)
	else:
		g.stripes(103,398,10,9,Color(g.PALE,.55))
	if tier>=2:
		g.line(6,45,6,177,edge,2)
		g.line(344,45,344,177,edge,2)
	g.polygon(outline,Color.TRANSPARENT,5 if over else 3,edge)
