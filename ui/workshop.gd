extends Control

const Parts=preload("res://parts.gd")
const Ink=preload("res://ui/ink.gd")
const GREEN:=Color("92f1a3")
const CORAL:=Color("ff8368")
const NAMES:={"gun_heat":"Огонь, °С/с","gun_draw":"Огонь, ед/с","speed":"Скорость, м/с","accel":"Разгон, м/с²","grip":"Сцепление, %","shield":"Откат Q, с","wave":"Откат F, с","interval":"Импульс, с","hull":"Корпус","radius":"Сбор, м",
	"mass":"Масса, кг","power":"Мощность, л.с.","specific":"Удельная, л.с./т","max_heat":"Нагрев, °С/с",
	"capacity":"Энергия, ед.","regen":"Заряд, ед/с","cooling":"Отвод, °С/с","turbo_draw":"Расход, ед/с","field_draw":"Расход, ед/с"}
var rows:Array[Dictionary]=[]
var serial:=-1
var reference:=""
var message:=""
var input:=""
var accent:=Ink.PAPER
var hand:=-1
var reason:=""
var placement:=""
var vehicle:=""
var expanded:=false
var destination:=-1
var pin:=Vector2.ZERO
var direction:=0
var metres:=0
var busy:=false
var alpha:=1.
var pulse:=0.
var marker:=false

func _ready() -> void:
	mouse_filter=MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func update_car(profile,held:int) -> void:
	hand=profile.catalog(held)
	reason=profile.Chassis.next_task(profile.current)
	vehicle=profile.current.title
	placement=""
	if held>=0:
		match Parts.spec(hand).kind:
			"aux": placement="Крепление за кабиной"
			"motor","cell","cooler": placement="Под капот спереди" if profile.hood_open else "Откройте капот спереди"
			"wheel": placement="Свободная ступица сбоку"
			"armor": placement="Задняя панель под гнёздами"
			"gun": placement="Крыша или борт  ·  Shift для крыши" if hand in [18,20] else "Крыша   ·   Зажмите Shift у борта"
			"control": placement="Крепление на установленном орудии"
	clear_detail()

func clear_detail() -> void:
	expanded=false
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
		reference="Вместо   ·   "+Parts.title(profile.catalog(previous))
		config[key]=previous
	elif config[key]>=0 and not taking:
		reference="Вместо   ·   "+Parts.title(profile.catalog(config[key]))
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

func hide_marker() -> void:
	if pin!=Vector2.ZERO:
		pin=Vector2.ZERO
		queue_redraw()

func point_to(camera:Camera3D,where:Vector3,distance:=0) -> void:
	var local:=camera.to_local(where)
	var next:=Vector2.ZERO
	var edge:=0
	if local.z<-.05:
		next=camera.unproject_position(where).round()
	if local.z>=-.05 or next.x<35 or next.x>size.x-35:
		edge=1 if local.x>=0 else -1
		next=Vector2(size.x-36 if edge>0 else 36.,size.y*.5)
	next.y=clampf(next.y,78.,size.y-124.)
	if pin==next and direction==edge and metres==distance: return
	metres=distance
	pin=next
	direction=edge
	queue_redraw()

func draw_marker(g:Ink) -> void:
	if pin==Vector2.ZERO: return
	var color:=g.CYAN if destination>=0 else g.GOLD
	if metres>3 and destination>=0:
		var x:=clampf(pin.x-30.,12.,size.x-72.)
		g.box(x,pin.y-65,60,26,Color(g.INK,.93))
		g.text(x,pin.y-46,"%d м"%metres,15,g.MILK,60,g.CENTER,g.heavy)
	draw_set_transform(pin,-direction*PI*.5)
	g.circle(0,-18,14,Color(g.INK,.9),2,color)
	g.polygon([-7,-7,7,-7,0,2],color)
	g.circle(0,-18,5,color)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if vehicle.is_empty(): return
	var g:=Ink.new(self)
	draw_marker(g)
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
	if alpha==0.: return
	# One action strip. Unavailable actions never get a keycap.
	var items:=[]
	if not message.is_empty(): items.append([input,message])
	if serial>=0 and not rows.is_empty():
		items.append(["F","Скрыть" if expanded else "Сравнить"])
	if hand>=0 and input!="Q" and not busy:
		items.append(["Q","Вернуть"])
	elif destination>=0 and input=="" and not busy:
		items.append(["Q","Скрыть метку"])
	elif hand<0 and serial<0 and input not in ["Esc","Q"] and not busy:
		items.append(["G","Гараж"])
	if items.is_empty(): return
	var widths:Array[float]=[]
	var total:=12.
	for item in items:
		var width:=g.heavy.get_string_size(item[1],g.LEFT,-1,17).x+30.
		if item[0]!="": width+=key_width(item[0])+10.
		widths.append(width)
		total+=width
	var x:=roundf((size.x-total)*.5)
	var y:=size.y-80.+(1.-alpha)*6.
	if expanded: draw_comparison(g,24.,y-10.)
	g.box(x,y,total,54,Color(g.INK,.95*alpha))
	x+=6.
	for i in items.size():
		var item:Array=items[i]
		if i>0: g.box(x,y+14,1,26,Color(g.STEEL,alpha*.55))
		var tx:=x+15.
		if item[0]!="":
			var k:=key_width(item[0])
			g.box(tx,y+13,k,28,Color(g.GOLD if i==0 else g.GUN.lightened(.14),alpha))
			g.text(tx,y+33,item[0],15,Color(g.INK if i==0 else g.MILK,alpha),k,g.CENTER,g.heavy)
			tx+=k+10.
		g.text(tx,y+33,item[1],17,Color(accent if i==0 else g.PALE,alpha),0,g.LEFT,g.heavy)
		x+=widths[i]

func key_width(key:String) -> float:
	return 28. if key.length()==1 else (61. if key=="WASD" else 44.)

func toggle_comparison() -> void:
	if serial<0 or rows.is_empty(): return
	expanded=not expanded
	queue_redraw()

func draw_comparison(g:Ink,x:float,y:float) -> void:
	var top:=y-91-29*rows.size()
	g.box(x,top,378,y-top,Color(g.INK,.97))
	g.box(x,top,4,y-top,g.CYAN)
	g.text(x+17,top+30,Parts.title(serial),20,g.MILK,346,g.LEFT,g.heavy)
	g.text(x+17,top+56,reference,15,g.PALE,176)
	g.text(x+194,top+56,"Было",14,g.PALE,48,g.RIGHT)
	g.text(x+292,top+56,"Станет",14,g.PALE,64,g.RIGHT)
	g.box(x+16,top+66,344,1,g.STEEL)
	for i in rows.size():
		var row:=rows[i]
		var line:=top+91+i*29
		var tint:=GREEN if row.change>0 else (CORAL if row.change<0 else g.PAPER)
		g.text(x+15,line,row.label,17,g.PAPER,167)
		g.text(x+182,line,number(row.before),17,g.PALE,60,g.RIGHT,g.heavy)
		g.text(x+246,line,"→",19,tint,42,g.CENTER)
		g.text(x+289,line,number(row.after),19,tint,67,g.RIGHT,g.heavy)

func number(value:float) -> String:
	return String.num(value,2).trim_suffix(".0").replace(".",",")
