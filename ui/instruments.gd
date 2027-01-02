extends Control

const Ink = preload("res://ui/ink.gd")
const Run = preload("res://run.gd")
const Targeting=preload("res://targeting.gd")
const Preferences=preload("res://preferences.gd")
var prefs:Preferences
var run:Run
var trial := false
var bearing := Vector2.ZERO
var hit_direction:=Vector3.ZERO
var hit_time:=0.

func hit(offset:Vector3) -> void:
	hit_direction=offset
	hit_direction.y=0.
	hit_time=.55
	queue_redraw()

var pickup := 0.0
var xp := 0

func update(next:Run,actor:Node3D) -> void:
	if next!=run:
		hit_time=0.
		xp = next.xp
		pickup = 0
	run = next
	if run.xp != xp:
		pickup = .26
		xp = run.xp
	bearing = Vector2.ZERO
	if actor and "threat_range" in run and run.get("threat_range") < 13:
		var local := actor.to_local(run.get("threat"))
		bearing = Vector2(local.x,local.z).normalized()
	queue_redraw()

func _process(delta:float) -> void:
	if hit_time>0:
		hit_time=maxf(0.,hit_time-delta)
		queue_redraw()
	if pickup>0:
		pickup = maxf(0,pickup-delta)
		queue_redraw()

func _draw() -> void:
	if not is_instance_valid(run):
		return
	var g := Ink.new(self)
	var mid := size.x*.5
	if run.hp>0: weapons(g)
	var hp := float(run.hp)/run.max_hp
	var danger := hp<.3
	var color := g.RED if danger else g.GOLD
	g.polygon([22,19,322,19,338,34,322,104,22,104],g.GUN,3)
	g.box(22,19,5,85,color)
	g.text(41,42,"КОРПУС",16,g.MILK,135,g.LEFT,g.heavy)
	g.text(166,42,"%d / %d"%[run.hp,run.max_hp],19,color,149,g.RIGHT,g.slant)
	for i in 12:
		var x := 40+i*23
		g.polygon([x+3,53,x+22,53,x+18,66,x-1,66],g.STEEL)
		var fill := clampf(hp*12-i,0,1)*19
		if fill>0:
			g.polygon([x+3,53,x+3+fill,53,x+fill-1,66,x-1,66],color)
	g.text(40,91,"УР. %02d"%run.level,15,g.CYAN,70,g.LEFT,g.heavy)
	g.box(116,80,134,7,g.INK)
	g.box(116,80,134*run.xp/float(run.need),7,g.CYAN.lerp(g.MILK,pickup/.26))
	g.text(253,91,"%d/%d"%[run.xp,run.need],14,g.MILK,61,g.RIGHT)
	var sys:=run.systems
	var heat_color:Color=[g.MILK,Color("ffe16d"),Color("ff9238"),Color("ff6053"),Color("ff6053")][sys.phase]
	g.polygon([22,108,321,108,311,144,22,144],g.INK)
	g.polygon([42,113,35,127,41,127,38,139,51,122,45,122,49,113],g.CYAN)
	g.text(58,132,"%d / %d"%[floori(sys.energy),sys.spec.capacity],17,g.CYAN,104,g.LEFT,g.heavy)
	g.box(164,116,2,20,g.STEEL)
	g.text(176,132,"%d °C"%floori(sys.temperature),17,heat_color,70,g.LEFT,g.heavy)
	var mode:="АВАР." if sys.phase==Run.Engineering.Phase.EMERGENCY else ("−%d%%"%roundi(100*(1.-Run.Engineering.OUTPUT[sys.phase])) if sys.phase>=Run.Engineering.Phase.HOT else "")
	g.text(242,132,mode,15,heat_color,57,g.RIGHT,g.heavy)
	if sys.field or sys.turbo:
		g.polygon([22,147,182,147,173,170,22,170],g.INK)
		g.text(34,164,("ТУРБО   " if sys.turbo else "")+("ЩИТ" if sys.field else ""),14,g.CYAN,134,g.LEFT,g.heavy)
	g.polygon([mid-80,0,mid+80,0,mid+61,55,mid-61,55],g.INK)
	var seconds := floori(run.seconds)
	g.text(mid-67,39,"%02d:%02d"%[seconds/60,seconds%60],27,g.PAPER,134,g.CENTER,g.heavy)
	g.box(mid-64,55,128,26,g.INK)
	if trial:
		g.text(mid-64,74,"ПОЛИГОН 09",15,g.GOLD,128,g.CENTER,g.heavy)
	else:
		var phase:=fmod(run.seconds,Run.WAVE_TIME)
		var rest:=phase>=Run.WAVE_TIME-Run.REST
		g.text(mid-64,74,"ПЕРЕРЫВ" if rest else "ВОЛНА %d"%run.wave_number(),15,g.CYAN if rest else g.GOLD,128,g.CENTER,g.heavy)
		g.box(mid-64,81,128*phase/Run.WAVE_TIME,3,g.GOLD)
		g.polygon([size.x-163,20,size.x-21,20,size.x-21,63,size.x-177,63],g.INK)
		g.circle(size.x-142,41,12,g.GOLD,2,g.PAPER)
		g.circle(size.x-142,41,5,g.INK)
		g.text(size.x-123,48,"+%d КР."%(run.kills*3 if run.team_credits<0 else run.team_credits),18,g.MILK,90,g.LEFT,g.heavy)
	ability(g,23,size.y-84,0,run.surge,"Маховик")
	ability(g,size.x-247,size.y-84,1,run.suction,"Сборщик")
	if hit_time>0 and get_viewport().get_camera_3d():
		var cam:=get_viewport().get_camera_3d()
		var relative:=cam.global_basis.inverse()*hit_direction
		var direction:=Vector2(relative.x,relative.z).normalized()
		var angle:=direction.angle()
		var fade:=minf(1.,hit_time*4.)
		# Keep frontal indicators clear of the capsule and the lower boss bar.
		var arc := (.30 if direction.y<0. else .245) if trial else .17
		for i in 3:
			var radius:=size.y*(arc+.025*i)
			draw_arc(size*.5,radius,angle-.44,angle+.44,22,Color(1.,.18,.06,fade*(1.-.3*i)),9.-i*2,true)
		draw_set_transform(size*.5+direction*size.y*(arc+.065),angle+PI/2)
		draw_colored_polygon(PackedVector2Array([Vector2(-16,7),Vector2(0,-11),Vector2(16,7)]),Color(1.,.88,.45,fade))
		draw_set_transform(Vector2.ZERO)
	elif bearing.length_squared()>.01:
		var point := size*.5+bearing*Vector2(size.x*.37,size.y*(.33 if trial else .22))
		draw_set_transform(point,bearing.angle()+PI/2)
		g.polygon([-17,9,0,-13,17,9,0,2],g.RED,3)
		g.line(-10,16,0,12,g.INK,5)
		g.line(0,12,10,16,g.INK,5)
		draw_set_transform(Vector2.ZERO)

func ability(g:Ink,x:float,y:float,id:int,buff:float,name_line:String) -> void:
	var active := id==0 and run.safe_drive>0
	var recharge := run.reloads[id]
	var cost:int=Run.Engineering.COST[id]
	var ready:=run.systems.energy>=cost
	var tint := g.CYAN if active else (g.GOLD if recharge<=0 and ready else g.PALE)
	var remaining := run.safe_drive if active else recharge
	var title := "Защита" if id==0 else "Волна"
	draw_set_transform(Vector2(x,y))
	g.polygon([0,5,216,5,225,17,216,59,0,59],g.INK,2)
	g.key(11,14,["Q","F"][id],tint)
	g.text(53,34,title,18,g.MILK,83,g.LEFT,g.heavy)
	g.text(136,34,("%d ед."%cost if ready else "мало") if remaining<=0 else "%d с"%ceili(remaining),16,tint,72,g.RIGHT)
	g.box(53,42,151,5,g.STEEL)
	g.box(53,42,151*clampf(1-recharge/run.durations[id],0,1),5,tint)
	if buff>0 or active:
		g.box(0,-24,218,27,g.CYAN)
		var info := "%s  %d с"%[name_line,ceili(buff)] if buff>0 else "Защита включена"
		g.text(12,-5,info,15,g.INK,194,g.LEFT,g.heavy)
	draw_set_transform(Vector2.ZERO)

func supply_panel(g:Ink) -> void:
	var a:=run.guns
	var service:=a.supply
	var free:=service.free_ids().size()
	var y:=182
	g.box(22,y,252,27,g.INK)
	g.text(34,y+19,"ДРОНЫ",15,g.GOLD,96,g.LEFT,g.heavy)
	g.text(110,y+19,"Свободно  %d / %d"%[free,service.count],15,g.CYAN if free else g.PALE,152,g.RIGHT)
	for key:int in service.jobs.keys()+service.waiting:
		y+=29
		var j:Dictionary=service.jobs.get(key,{})
		var code:int=a.stations[service.site(key)].code
		var label:String=service.TAGS[key]+" · "+a.Parts.spec(code).title.split(" ")[0]
		g.box(22,y,252,27,g.INK)
		g.text(32,y+18,label,14,g.MILK,142)
		if j.is_empty(): g.text(171,y+18,"В очереди",13,g.PALE,94,g.RIGHT)
		else:
			g.text(170,y+18,"×%d   +%d%%"%[j.team.size(),roundi(100.*(service.rate(j)-1.))],14,g.GOLD,94,g.RIGHT)
			g.box(24,y+24,248*j.progress,3,g.CYAN)

func weapons(g:Ink) -> void:
	supply_panel(g)
	var a:=run.guns
	var top:=135
	var x:=size.x-315
	if not a.mortars.is_empty():
		for n in 2:
			var selected:=a.active_set==n+1
			var left:=x+149*n
			g.box(left,top,145,30,g.GOLD if selected else g.INK)
			g.text(left+7,top+21,["1   Орудия","2   Миномёты"][n],16,g.INK if selected else g.PALE,131,g.CENTER,g.heavy)
		top+=35
		if a.active_set==2:
			var status:=1
			for i:int in a.mortars:
				var station:=a.stations[i]
				var m:=a.mortars[i]
				mortar_panel(g,x,top,m,station.status)
				if station.status==0: status=0 if m.phase==Mortar.Phase.READY else (2 if status!=0 else 0)
				top+=79
			reticle(g,status,0.,0.,0.)
			return
	if not a.mortars.is_empty() and a.stations.all(func(station): return station.code<0 or station.code in a.Parts.MORTARS):
		g.box(x,top,294,34,g.INK)
		g.text(x+12,top+23,"Нет орудий   ·   2  Миномёты",16,g.PALE,267)
		return
	var y:=top
	for i in a.stations.size():
		var gun:=a.stations[i]
		if gun.code<0: continue
		var spec:=a.Parts.spec(gun.code)
		if a.mortars.has(i): continue
		var tint:=g.GOLD if a.selected==i else g.PALE
		var state:String=a.STATUS[clampi(gun.status,0,6)]
		if i>0 and not a.mortars.is_empty() and gun.status==0: state=prefs.binding_label("flanks")
		if a.supply.busy(i): state="ЗАМЕНА" if gun.code in a.Parts.MODULES else "ЗАМЕНА · 0"
		elif gun.code not in a.Parts.MODULES:
			if gun.ammo==0: state="ОЧЕРЕДЬ"
			elif gun.status==0: state="%d/%d"%[gun.ammo,spec.magazine]
			else: state+=" · %d"%gun.ammo
		g.box(x,y,294,30,g.INK)
		draw_set_transform(Vector2(x+19,y+15),0,Vector2.ONE*.17)
		preload("res://ui/stamps.gd").new(self).weapon(gun.code)
		draw_set_transform(Vector2.ZERO)
		x+=34
		g.box(x,y,4,30,tint)
		g.text(x+11,y+20,"%d  %s"%[i+1,spec.title.split(" ")[0]],16,tint,91,g.LEFT,g.heavy)
		g.text(x+101,y+20,"АВТО" if gun.auto else "РУЧ",14,g.CYAN,48,g.LEFT,g.heavy)
		g.text(x+147,y+20,state,14,g.MILK,105,g.RIGHT)
		if i==0 and a.has_module():
			module_panel(g,x-34,y+30,gun,spec)
		else:
			g.box(x+5,y+27,254*clampf(1.-gun.delay/spec.period,0,1),2,tint)
		x-=34
		y+=32+(119 if i==0 and a.has_module() else 0)
		if a.selected!=i and (not a.has_module() or i!=0 or a.stations[a.selected].code>=0): continue
		reticle(g,2 if a.supply.busy(i) else gun.status,gun.delay,spec.spread,gun.flash)

func reticle(g:Ink,status:int,delay:float,spread:float,flash:float) -> void:
	var c:=size*.5
	var col:=g.RED if status in [1,3,4,6] else (g.GOLD if status==2 or delay>0 else g.CYAN)
	draw_circle(c,2.4,g.MILK)
	var r:=9.+spread*108.+flash*40.
	for j in 4:
		draw_arc(c,r,j*PI*.5-.28,j*PI*.5+.28,7,col,2,true)
		if run.guns.hit_time>0:
			var axis:=Vector2.ONE.rotated(j*PI*.5)
			var gap:=4.+run.guns.hit_time*23.
			draw_line(c+axis*gap,c+axis*(gap+6.),g.INK,4)
			draw_line(c+axis*gap,c+axis*(gap+6.),g.MILK,2)

func ammo_row(g:Ink,x:float,y:float,key:String,spec:Dictionary,count:int,delay:float) -> void:
	var color:=g.GOLD if count==0 else g.MILK
	g.text(x+9,y+19,prefs.binding_label(key),15,g.PALE,69,g.LEFT,g.heavy)
	g.text(x+83,y+19,spec.label,15,color,96)
	g.text(x+179,y+19,"%d / %d"%[count,spec.magazine],15,color,58,g.RIGHT)
	if delay>=.2: g.text(x+238,y+19,"%.1f с"%delay,13,g.GOLD,48,g.RIGHT)
	var duration:float=spec.reload if count==0 else spec.period
	g.box(x+9,y+24,276,2,g.STEEL)
	g.box(x+9,y+24,276*clampf(1.-delay/duration,0,1),2,g.GOLD if delay>0 else g.CYAN)

func module_panel(g:Ink,x:float,y:float,roof:Dictionary,spec:Dictionary) -> void:
	if not prefs: return
	g.box(x,y,294,118,Color("141927ed"))
	ammo_row(g,x,y,"primary",spec,roof.ammo,roof.delay)
	ammo_row(g,x,y+28,"secondary",spec.secondary,roof.secondary_ammo,roof.secondary_delay)
	var tint:=g.PALE
	var text:="ЗАХВАТ ЦЕЛИ"
	var active:bool=roof.lock_state in [Targeting.State.TRACK,Targeting.State.READY]
	match roof.lock_state:
		Targeting.State.SEARCH:
			text="ПОИСК"
			tint=g.GOLD
		Targeting.State.TRACK:
			text="ЗАХВАТ  %d%%"%floori(roof.lock_progress*100.)
			tint=g.GOLD
			if roof.lock_progress>=1.:
				if run.systems.phase==4: text="ПЕРЕГРЕВ"
				elif run.systems.depleted or run.systems.energy<run.guns.Parts.ATGM.energy: text="НЕТ ЭНЕРГИИ"
				else: text="ПРЕГРАДА"
		Targeting.State.READY:
			text="ГОТОВО  /  ПУСК"
			tint=g.CYAN
		Targeting.State.LOST:
			text="ЦЕЛЬ ПОТЕРЯНА"
			tint=g.RED
		Targeting.State.RELOAD:
			text=("ПОПОЛН.  %.1f с" if roof.missiles==0 else "ЗАРЯДКА  %.1f с")%roof.missile_delay
		Targeting.State.EMPTY:
			text="РАКЕТ НЕТ"
	g.text(x+9,y+76,prefs.binding_label("atgm"),15,tint,69,g.LEFT,g.heavy)
	g.text(x+83,y+76,"ПТУР ×%d"%roof.missiles,15,g.MILK,65)
	g.text(x+148,y+76,text,14,tint,138,g.RIGHT,g.heavy)
	var fill:float=roof.lock_progress
	if roof.lock_state==Targeting.State.RELOAD: fill=1.-roof.missile_delay/Targeting.reload_duration(roof.missiles)
	g.box(x+9,y+82,276,3,g.STEEL)
	g.box(x+9,y+82,276*fill,3,tint)
	var hint:=prefs.binding_label("cancel_atgm")+"  сброс"
	if roof.lock_state not in [Targeting.State.SEARCH,Targeting.State.TRACK,Targeting.State.READY]:
		hint=prefs.binding_label("auto")+"  СУО"
	if run.guns.stations[1].code>=0 or run.guns.stations[2].code>=0:
		hint+="   /   "+prefs.binding_label("flanks")+"  борта"
	g.text(x+9,y+106,hint,14,g.PALE,276,g.CENTER)
	if active: lock_marker(g,roof,tint)

func lock_marker(g:Ink,roof:Dictionary,tint:Color) -> void:
	var camera:=get_viewport().get_camera_3d()
	if not camera: return
	var point:Vector3=roof.lock_point
	var at:=Vector2.INF if camera.is_position_behind(point) else camera.unproject_position(point)
	if not Rect2(Vector2(50,74),size-Vector2(100,145)).has_point(at):
		var side:=1. if camera.to_local(point).x>=0. else -1.
		at=size*.5+Vector2(side*(size.x*.5-54.),0)
		draw_set_transform(at,0.,Vector2(side,1.))
		g.polygon([-8,-10,12,0,-8,10,-3,0],tint,2.)
		draw_set_transform(Vector2.ZERO)
		return
	var edge:=lerpf(42.,23.,roof.lock_progress)
	for j in 4:
		draw_set_transform(at,j*PI*.5)
		for width in [5.,2.]:
			var color:Color=g.INK if width>2. else tint
			g.line(edge-11.,edge,edge,edge,color,width)
			g.line(edge,edge-11.,edge,edge,color,width)
	draw_set_transform(Vector2.ZERO)
	var ready:bool=roof.lock_state==Targeting.State.READY
	var caption:=prefs.binding_label("atgm")+"  ПУСК" if ready else "ЗАХВАТ"
	g.box(at.x-49.,at.y-edge-25.,98,20,g.INK)
	g.text(at.x-46.,at.y-edge-10.,caption,13,tint,92,g.CENTER,g.heavy)

const Mortar=preload("res://mortar.gd")
func mortar_panel(g:Ink,x:float,y:float,m:Mortar,status:int) -> void:
	var ready:=m.phase==Mortar.Phase.READY
	var tint:=g.CYAN if ready else g.GOLD
	var label:String=Mortar.LABELS[m.phase]
	if m.phase==Mortar.Phase.RELOAD:
		var job:Dictionary=run.guns.supply.jobs.get(m.slot,{})
		label="В ОЧЕРЕДИ" if job.is_empty() else "ЗАРЯДКА  %.1f с"%(m.timer/run.guns.supply.rate(job))
	elif not ready: label+="  %.1f с"%m.timer
	elif status==1:
		label="ВНЕ СЕКТОРА"
		tint=g.RED
	elif run.systems.phase==4 or run.systems.energy<m.spec.energy*mini(m.ammo,m.spec.volley) or run.systems.depleted:
		label="НЕТ ПИТАНИЯ"
		tint=g.RED
	g.box(x,y,294,74,Color("141927ed"))
	g.box(x,y,4,74,tint)
	g.text(x+13,y+24,m.spec.title,18,g.MILK,122,g.LEFT,g.heavy)
	g.text(x+135,y+23,label,14,tint,149,g.RIGHT,g.heavy)
	var key:=prefs.binding_label("primary" if m.slot==0 else "secondary")
	g.text(x+13,y+49,key+"   ·   "+["Крыша","Левый борт","Правый борт"][m.slot],15,g.PALE,158)
	g.text(x+170,y+49,("Заряд" if m.heavy else "Кассета")+"  %d / %d"%[m.ammo,m.spec.magazine],15,g.MILK,112,g.RIGHT)
	g.box(x+13,y+60,268,4,g.STEEL)
	g.box(x+13,y+60,268*m.progress(),4,tint)
