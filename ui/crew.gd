extends Control
const Ink=preload("res://ui/ink.gd")
const Supply=preload("res://supply.gd")
const Spec=preload("res://net/spec.gd")
var battle
var results:=false
var occupied:Array[Vector2]=[]

func _draw() -> void:
	if not is_instance_valid(battle) or not battle.own: return
	var g:=Ink.new(self)
	if results:
		report(g)
		return
	var mid:=size.x*.5
	var own=battle.own
	if battle.countdown>0:
		g.polygon([mid-162,106,mid+170,106,mid+148,218,mid-179,218],g.INK,3,g.GOLD)
		g.text(mid-151,138,"ВЫЕЗД   /   СЕКТОР 07",20,g.GOLD,302,g.CENTER,g.heavy)
		g.text(mid-92,202,str(ceili(battle.countdown)),62,g.PAPER,184,g.CENTER,g.slant)
	if battle.drafting:
		g.box(mid-194,92,388,30,g.INK)
		g.text(mid-186,114,"Бой остановлен   /   Выберите карту" if own.picking>0 else "Ждём выбора экипажа",17,g.CYAN,372,g.CENTER,g.heavy)
		return
	if battle.paused: return
	occupied.clear()
	var row:=0
	var help:=""
	for d in battle.crew.values():
		if d==own: continue
		var color:Color=Spec.COLORS[d.slot]
		var y:=crew_top()+row*45
		row+=1
		g.box(22,y,226,41,Color("141927e3"))
		g.box(22,y,5,41,color)
		g.text(36,y+20,d.nick,16,color,117,g.LEFT,g.heavy)
		var status:="Нет связи" if d.left else ("%d с"%ceili(d.down) if d.down>0 else ("Выбыл" if not d.active() else str(d.run.hp)))
		g.text(155,y+20,status,15,g.MILK if d.active() else g.RED,84,g.RIGHT)
		g.box(36,y+28,199,5,g.STEEL)
		g.box(36,y+28,199*(float(d.run.hp)/d.run.max_hp if d.active() else d.progress/4.),5,color if d.active() else g.GOLD)
		if d.left or (not d.active() and d.down<=0): continue
		var distance:float=d.body.position.distance_to(own.body.position)
		if d.down>0 and distance<=5 and own.active():
			help="Удерживайте E   /   %s   •   %d%%"%[d.nick,roundi(d.progress*25)]
		if d.id!=battle.watching: marker(g,d,color)
	if not own.active():
		help=("Спасение   %d с   •   %d%%"%[ceili(own.down),roundi(own.progress*25)] if own.down>0 else "Машина выбыла")+"     /     Tab   Сменить союзника"
	if help!="":
		g.box(mid-293,size.y-84,586,42,g.INK)
		g.text(mid-284,size.y-56,help,19,g.GOLD,568,g.CENTER,g.heavy)

func crew_top() -> int:
	if not battle.own.active(): return 182
	var supply:Supply=battle.own.run.guns.supply
	return 214+29*(supply.jobs.size()+supply.waiting.size())

func marker(g:Ink,d,color:Color) -> void:
	var cam:Camera3D=battle.game.camera
	var p:Vector3=d.body.position+Vector3.UP*2.7
	var rel:=cam.to_local(p)
	var point:=cam.unproject_position(p) if rel.z<-.01 else Vector2(-1,size.y*.5)
	var off:=not Rect2(86,92,size.x-172,size.y-214).has_point(point)
	if off:
		point=Vector2(94 if rel.x<0 else size.x-94,size.y*.53+minf(92.,rel.z*2))
	if point.x<360: point.y=maxf(point.y,crew_top()+45*(battle.crew.size()-1)+23)
	for i in 3:
		if not overlaps(point): break
		point.y+=-38 if point.y>size.y*.68 else 38
	occupied.append(point)
	var text:="%s   %d м"%[d.nick,roundi(cam.global_position.distance_to(p))]
	if d.down>0:
		color=g.GOLD
		text="SOS  %s  •  %d с"%[text,ceili(d.down)]
	var x:=point.x
	var y:=point.y
	g.box(x-82,y-22,164,24,Color("101626d8"))
	g.text(x-78,y-5,text,15,color,156,g.CENTER,g.heavy)
	if off:
		var side:=signf(x-size.x*.5)
		g.polygon([x+side*91,y-11,x+side*81,y-19,x+side*81,y-3],color)
	else: g.polygon([x-7,y+3,x+7,y+3,x,y+11],color,1)

func overlaps(point:Vector2) -> bool:
	for other in occupied:
		if absf(point.x-other.x)<170 and absf(point.y-other.y)<36: return true
	return false

func report(g:Ink) -> void:
	var data:Dictionary=battle.summary
	var color:=g.CYAN if data.win else g.RUST
	g.polygon([0,0,1100,0,1100,565,1065,600,0,600],g.INK,3,g.STEEL)
	g.polygon([0,0,396,0,366,81,0,81],color)
	g.text(37,54,"ЭВАКУАЦИЯ" if data.win else "ПОРАЖЕНИЕ",38,g.INK,310,g.LEFT,g.slant)
	g.text(412,51,"СЕКТОР 07    /    ИТОГИ СМЕНЫ",26,g.PAPER,646,g.RIGHT,g.heavy)
	g.text(42,128,"Время   %02d:%02d       Уровень   %d       Роботы   %d       Спасения   %d"%[int(data.time)/60,int(data.time)%60,data.level,data.kills,data.rescues],23,g.MILK,1014,g.LEFT,g.heavy)
	var widths:=[220,112,130,140,130,126,126]
	var titles:=["ЭКИПАЖ","РОБОТЫ","УРОН","ПОЛУЧЕНО","СПАСЕНО","МЕТРЫ","КРЕДИТЫ"]
	var x:=46
	for i in titles.size():
		g.text(x,181,titles[i],15,g.PALE,widths[i]-12,g.LEFT,g.heavy)
		x+=widths[i]
	for row in data.rows:
		var d=battle.crew[row[0]]
		var y:int=194+59*d.slot
		g.box(35,y,1030,52,g.GUN)
		g.box(35,y,5,52,Spec.COLORS[d.slot])
		x=46
		var values:=[d.nick,str(row[1]),str(row[2]),str(row[3]),str(row[4]),str(roundi(row[5])),"+"+str(row[6]) if row[7] else "Вышел"]
		for i in values.size():
			g.text(x,y+33,values[i],19,Spec.COLORS[d.slot] if i==0 else (g.GOLD if i==6 else g.MILK),widths[i]-12,g.LEFT,g.heavy)
			x+=widths[i]
	var note:="Чертёж сканера получен" if data.plan else "Задание закрыто"
	if battle.saved: note+="    /    Результат сохранён"
	else: note="Ошибка записи. Освободите место и повторите сохранение."
	g.text(45,470,note,19,color if battle.saved else g.RED,1000,g.CENTER,g.heavy)
