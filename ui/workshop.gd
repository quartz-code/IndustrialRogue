extends Control

const Parts=preload("res://parts.gd")
const Ink=preload("res://ui/stamps.gd")
const GREEN:=Color("92f1a3")
const CORAL:=Color("ff8368")
const NAMES:={"gun_heat":"Огонь, °С/с","gun_draw":"Огонь, ед/с","speed":"Скорость, м/с","accel":"Разгон, м/с²","grip":"Сцепление, %","shield":"Откат Q, с","wave":"Откат F, с","interval":"Импульс, с","hull":"Корпус","radius":"Сбор, м",
	"mass":"Масса, кг","power":"Мощность, л.с.","specific":"Удельная, л.с./т","max_heat":"Нагрев, °С/с",
	"capacity":"Энергия, ед.","regen":"Заряд, ед/с","cooling":"Отвод, °С/с","turbo_draw":"Расход, ед/с","field_draw":"Расход, ед/с"}
const ICONS:=[2,2,5,7,7,9,9,1,3,1,1,1,18,19,20,21,22]
var rows:Array[Dictionary]=[]
var serial:=-1
var reference:=""
var message:=""
var input:=""
var accent:=Ink.PAPER
var stats:Dictionary
var bay:=0
var hand:=-1
var missing:=0
var credits:=0
var alpha:=1.
var pulse:=0.
var marker:=false

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func update_car(profile,held:int) -> void:
	hand=profile.catalog(held)
	missing=profile.missing().size()
	credits=profile.credits
	stats=profile.stats(profile.mounted)
	clear_detail()

func clear_detail() -> void:
	rows.clear()
	serial=-1
	reference=""
	accent=Ink.PAPER
	marker=false
	queue_redraw()

func describe(profile,id:int,index:int,taking:bool) -> void:
	serial=profile.catalog(id)
	var kind:String=Parts.spec(serial).kind
	if index<0:
		for idx:int in profile.mounts:
			if profile.mounts[idx].kind==kind:
				index=idx
				if profile.at(idx)<0: break
	var config:Dictionary=profile.mounted.duplicate()
	var key:String=profile.mounts[index].key
	var previous:int=profile.removed.get(key,-1)
	# Compare the two alternatives in the same car, never count a wheel twice.
	var compare:bool=previous>=0 and previous!=id and (taking or config[key]<0) and previous not in config.values()
	if compare:
		reference="Было   /   "+Parts.title(profile.catalog(previous))
		config[key]=previous
	elif config[key]>=0 and not taking:
		reference="Вместо   /   "+Parts.title(profile.catalog(config[key]))
	elif serial<3:
		reference=Parts.LINKS[serial]
	else:
		reference="Снятие" if taking else "Установка"
	if kind=="gun": config[key+"_ai"]=profile.controls.get(config[key],-1)
	var current:Dictionary=profile.stats(config)
	config[key]=-1 if taking and not compare else id
	if kind=="gun": config[key+"_ai"]=profile.controls.get(config[key],-1)
	var after:Dictionary=profile.stats(config)
	var fields:Array
	match kind:
		"gun","control": fields=["gun_heat","gun_draw"]
		"motor": fields=["speed","accel","power","specific","max_heat"]
		"wheel": fields=["grip"]
		"cell": fields=["shield","wave","capacity","regen","max_heat"]
		"cooler": fields=["cooling","interval"]
		"armor": fields=["hull"]
		_: fields=["max_heat","turbo_draw","radius","hull","field_draw"]
	fields.append("mass")
	if kind!="motor": fields.append_array(["speed","accel"])
	for field in fields:
		var a:float=current[field]
		var b:float=after[field]
		if is_equal_approx(a,b): continue
		var change:=b-a
		if field in ["gun_draw","gun_heat","mass","max_heat","turbo_draw","field_draw"]:
			change=-change
		if field in ["wave","shield","interval"] and a>0 and b>0:
			change=-change
		rows.append({label=NAMES[field], before=a, after=b, change=change})

func prompt(key:String,title:String) -> void:
	if message!=title or input!=key:
		alpha=0.
	input=key
	message=title
	queue_redraw()

func flash() -> void:
	pulse=1.
	queue_redraw()

func _process(delta:float) -> void:
	if not visible or (alpha>=1. and pulse<=0.): return
	alpha=minf(1.,alpha+delta*8.)
	pulse=maxf(0.,pulse-delta*3.3)
	queue_redraw()

func _draw() -> void:
	if stats.is_empty(): return
	var g:=Ink.new(self)
	var w:=size.x
	var ink:=Color(g.INK,.96)
	g.polygon([22,19,335,19,317,54,22,54],g.GOLD)
	g.polygon([22,54,317,54,305,89,22,89],ink)
	g.zenit(31,23,24,g.INK)
	g.text(68,44,"ПОСТ %02d"%bay if bay else "ЦЕХ  07",20,g.INK,90,g.LEFT,g.slant)
	g.line(159,25,150,48,g.INK,2)
	g.text(166,43,"К ВЫЕЗДУ" if not missing else "НЕ ГОТОВ  /  %d"%missing,15,g.INK,140,g.CENTER,g.heavy)
	g.text(35,78,"%s м/с   •   %d кг   •   ОЗ %d"%[number(stats.speed),stats.mass,stats.hull],16,g.MILK,256,g.LEFT,g.heavy)
	g.polygon([w-202,19,w-22,19,w-22,60,w-218,60],ink)
	g.circle(w-182,39,12,g.GOLD,2,g.PAPER)
	g.circle(w-182,39,5,g.INK)
	g.text(w-158,46,"%d КР."%credits,20,g.MILK,115,g.RIGHT,g.heavy)
	if hand>=0:
		g.polygon([22,93,305,93,294,120,22,120],ink)
		g.text(34,112,"В РУКАХ   /   "+Parts.title(hand),14,g.CYAN,252,g.LEFT,g.heavy)
	var p:=size*.5
	var c:=GREEN if pulse>0 else (g.CYAN if marker else accent)
	var r:=12. if marker else 6.
	g.circle(p.x,p.y,2.4,c,1,g.INK)
	for s in [-1,1]:
		for t in [-1,1]:
			var corner:=p+Vector2(s,t)*r
			for v in [Vector2(-s,0),Vector2(0,-t)]:
				draw_line(corner,corner+v*r*.52,g.INK,3.)
				draw_line(corner,corner+v*r*.52,c,1.5)
	if pulse>0:
		for i in 8:
			var dir:=Vector2.from_angle(PI*i/4+.22)
			draw_line(p+dir*(14+19*(1-pulse)),p+dir*(35+8*(1-pulse)),Color(GREEN,pulse),3.)
	if message.is_empty() or alpha==0.: return
	var y:=size.y-65+(1-alpha)*12
	if serial>=0:
		var top:=y-74-29*rows.size()
		g.polygon([22,top,400,top,400,y-24,382,y-6,22,y-6],Color(g.INK,.97*alpha))
		g.polygon([22,top,98,top,78,top+54,22,top+54],Color(g.GOLD,alpha))
		g.paint(ICONS[Parts.INSTANCES[serial]],Vector2(57,top+28),g.GOLD,.265)
		g.text(106,top+25,Parts.title(serial).to_upper(),20,Color(g.MILK,alpha),273,g.LEFT,g.slant)
		g.text(106,top+47,reference,15,Color(g.PALE,alpha),273,g.LEFT,g.heavy)
		for i in rows.size():
			var row:=rows[i]
			var line:=top+79+i*29
			var tint:=GREEN if row.change>0 else (CORAL if row.change<0 else g.PAPER)
			g.text(37,line,row.label,17,Color(g.PAPER,alpha),167)
			g.text(204,line,number(row.before),17,Color(g.PALE,alpha),60,g.RIGHT,g.heavy)
			g.text(268,line,"→",19,Color(tint,alpha),42,g.CENTER)
			g.text(311,line,number(row.after),19,Color(tint,alpha),61,g.RIGHT,g.heavy)
	var width:=clampf(g.heavy.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+105.,378. if serial>=0 else 238.,600.)
	g.polygon([22,y,width+22,y,width+7,y+42,22,y+42],Color(g.INK,.96*alpha))
	g.polygon([22,y,84,y,69,y+42,22,y+42],Color(g.GOLD if accent==g.PAPER else accent,alpha))
	g.text(25,y+28,input,18,Color(g.INK,alpha),49,g.CENTER,g.slant)
	g.text(90,y+27,message,17,Color(accent,alpha),width-94,g.LEFT,g.heavy)

func number(value:float) -> String:
	return String.num(value,2).trim_suffix(".0").replace(".",",") if value>0 else "—"
