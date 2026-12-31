extends CanvasLayer
const Ink = preload("res://ui/ink.gd")
const Kuzma = preload("res://director/kuzma.gd")
const NAMES := ["I   /   ВОСЕМЬ ШАГОВ","II   /   ВЕРХНИЙ ПУТЬ","III   /   НОЧНАЯ ОХОТА","IV   /   СРЫВ ТОРМОЗОВ"]
var canvas := Control.new()
var boss: Kuzma
const Plant = preload("res://director/foundry.gd")
const Shop = preload("res://director/press_shop.gd")
const Field = preload("res://director/workshop13_field.gd")
var battle: Field
var intro := 0.
var escaped := false

func _ready() -> void:
	layer = 5
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)

# Keep the edge prompt out of the dashboard, the weapon strip and the reticle.
# A point behind the driver cannot be projected directly (the sides reverse).
func lock_direction(camera: Camera3D) -> Vector2:
	if not camera or not boss.socket.visible: return Vector2.ZERO
	var p := boss.socket.global_position
	# At close range the painted face can cross the edge before the pivot.
	p.z += signf(camera.global_position.z-p.z)*Kuzma.LOCK.size.z*.5
	var rel := camera.to_local(p)
	if rel.z>=-.01:
		return Vector2.LEFT if rel.x<0. else Vector2.RIGHT
	var area := camera.get_viewport().get_visible_rect()
	var point := (camera.unproject_position(p)-area.position)/area.size
	if Rect2(.073,.20,.854,.62).has_point(point): return Vector2.ZERO
	var offset := point-Vector2(.5,.5)
	if absf(offset.x)>.427: return Vector2(signf(offset.x),0.)
	return Vector2(0.,signf(offset.y))

func _lock(g: Ink, size: Vector2, fit: float) -> void:
	var direction := lock_direction(canvas.get_viewport().get_camera_3d())
	if direction==Vector2.ZERO: return
	var edge := size*.5 + direction*(size*.5-Vector2(198.,190.)*fit)
	canvas.draw_set_transform(edge,0.,Vector2.ONE*fit)
	g.polygon([-58,-17,58,-17,49,17,-58,17],g.INK,2,g.CYAN)
	g.line(-45,-8,-29,8,g.CYAN,4)
	g.line(-45,8,-29,-8,g.CYAN,4)
	g.text(-19,6,"ЗАМОК",16,g.MILK,65,g.CENTER,g.heavy)
	var tip := edge+direction*fit*(64. if direction.x else 23.)
	canvas.draw_set_transform(tip,direction.angle(),Vector2.ONE*fit)
	g.polygon([0,-11,15,0,0,11],g.CYAN,2)

func _paint() -> void:
	var g := Ink.new(canvas)
	var size := canvas.size
	var fit := minf(size.x/1280.,size.y/720.)
	if intro>=0. or escaped:
		if intro<2.1 and not escaped: return
		var exit := smoothstep(3.96,4.2,intro)
		var slide := smoothstep(2.1,2.34,intro)-exit if not escaped else 1.
		var role := smoothstep(2.26,2.55,intro)-exit if not escaped else 1.
		var anchor := Vector2((42.-640.*(1.-slide))*fit,size.y*.73)
		if not escaped:
			var bar := 27.*slide*fit
			g.box(0,0,size.x,bar,g.INK)
			g.box(0,size.y-bar,size.x,bar,g.INK)
		canvas.draw_set_transform(anchor,-.089,Vector2.ONE*fit)
		g.polygon([-120,-58,554,-60,494,63,-120,92],g.CYAN,4)
		g.polygon([-120,-49,537,-52,487,61,-120,79],g.INK,4)
		g.polygon([-120,-95,350,-95,324,-48,-120,-46],g.GOLD,4)
		g.text(0,-62,"ХОЗЯИН ЦЕХА № 13",24,g.INK,302,g.LEFT,g.heavy)
		g.stripes(352,-92,5,39,g.GOLD)
		g.text(3,46,"КУЗЬМА",111,Color("155674"),465,g.LEFT,g.slant)
		g.text(-1,41,"КУЗЬМА",111,g.MILK,465,g.LEFT,g.slant)
		for j in 3:
			var x := 504.+j*23.
			g.polygon([x,-26,x+20,-35,x-54,96],g.CYAN)
		canvas.draw_set_transform(Vector2((42.-520.*(1.-role))*fit,anchor.y),-.066,Vector2.ONE*fit)
		g.polygon([-120,62,436,53,407,104,-120,112],g.CYAN,4)
		g.text(1,93,"ПИЛОТ ЭВАКУИРОВАН" if escaped else "ОХОТНИК ЗА ПЯТКАМИ",27,g.INK,389,g.LEFT,g.slant)
		return
	if not is_instance_valid(boss): return
	_lock(g,size,fit)
	_factory(g,size,fit)
	_riggers(g,size,fit)
	canvas.draw_set_transform(Vector2(size.x*.5,size.y-19.*fit),0.,Vector2.ONE*fit)
	g.polygon([-301,-88,301,-88,273,0,-273,0],g.INK)
	var accent := g.RED if boss.winding_up else g.CYAN
	g.polygon([-301,-88,301,-88,292,-60,-292,-60],accent)
	g.text(-280,-68,boss.notice,17,g.INK,560,g.CENTER,g.heavy)
	g.text(-267,-35,"КУЗЬМА",22,g.MILK,126,g.LEFT,g.slant)
	g.text(-136,-36,NAMES[boss.stage-1],17,g.CYAN,277,g.LEFT,g.heavy)
	g.text(176,-35,"%d%%"%ceili(100.*boss.hp/boss.hull),21,g.MILK,90,g.RIGHT,g.heavy)
	g.box(-265,-24,530,13,g.STEEL)
	g.box(-265,-24,530.*boss.hp/boss.hull,13,g.CYAN)
	for mark: float in [.2,.5,.75]: g.box(-267+530*mark,-24,5,13,g.INK)
	if boss.stage==3:
		canvas.draw_set_transform(Vector2(size.x*.5,99.*fit),0.,Vector2.ONE*fit)
		var sound := "ВЫСТРЕЛ" if boss.report>0. else ("МОТОР" if boss.noise else "НАКАТ")
		var heard := "СЛЫШНО" if boss.audible() else "ТИХО"
		g.polygon([-138,-10,138,-10,125,24,-125,24],g.INK)
		g.text(-118,13,sound+"  /  "+heard,16,g.RED if boss.audible() else g.CYAN,236,g.CENTER,g.heavy)
	if (boss.stage>=3 or boss.cut.drawing) and boss.cycle>0.: _threat(g,size,fit)

# The floor can disappear under the bonnet. Keep a second warning in view
# and use the same countdown as the blade, skates and vulnerability window.
func _threat(g: Ink, size: Vector2, fit: float) -> void:
	var danger := boss.in_zone
	var label := ""
	var left := 1.-boss.pulse
	if boss.stage==2:
		if boss.cycle<Kuzma.Cut.LOCK: return
		if boss.cycle<Kuzma.Cut.FIRE:
			label = "КРЕСТ   /   СМЕНИТЕ КУРС" if danger else "ВНЕ ЛИНИЙ"
		elif boss.cut.burning:
			left = (Kuzma.Cut.COLD-boss.cycle)/(Kuzma.Cut.COLD-Kuzma.Cut.FIRE)
			if boss.cut.touched: label = "ВЫЕЗЖАЙТЕ ИЗ ОГНЯ"
			elif boss.cut.striking: label = "НА ЛИНИИ РЕЗА" if danger else "ВНЕ ЛИНИЙ"
			else: label = "ОСТЫВАНИЕ ШВОВ"
	elif boss.stage==3:
		if boss.cycle<Kuzma.LISTEN:
			label = "СЛУШАЕТ"
			left = 1.-boss.cycle/Kuzma.LISTEN
			danger = boss.audible()
		elif boss.winding_up:
			label = "ПОД КЛИНКОМ" if danger else "ВНЕ УДАРА"
			if boss.echoing: label = "ЭХО   /   "+label
	elif boss.winding_up or boss.sliding:
		var pass_id := "II" if boss.returning else "I"
		var approach := "НА ПУТИ"
		var cam := canvas.get_viewport().get_camera_3d()
		if cam and cam.is_position_behind(boss.global_position): approach = "СЗАДИ"
		label = "ТАРАН "+pass_id+"   /   "+(approach if danger else "ВНЕ ПОЛОСЫ")
		if boss.sliding: left = 0.
	elif boss.exposed:
		danger = false
		label = "КОРПУС   ×1,55"
		left = 1.-(boss.cycle-Kuzma.BACK_STOP)/Kuzma.COOL
	if label.is_empty(): return
	var colour := g.RED if danger else g.CYAN
	var y := 148. if boss.stage==3 else 109.
	canvas.draw_set_transform(Vector2(size.x*.5,y*fit),0.,Vector2.ONE*fit)
	g.polygon([-146,-18,146,-18,134,15,-134,15],g.INK,2,colour)
	g.text(-131,5,label,18,colour,262,g.CENTER,g.heavy)
	g.box(-126,10,252*clampf(left,0.,1.),4,colour)

func _factory(g: Ink, size: Vector2, fit: float) -> void:
	if not battle: return
	var plant := battle.plant
	var caption := ""
	var accent := g.CYAN
	var i := plant.line
	if plant.molten:
		caption = "РАСПЛАВ    /    СРОЧНО ПОКИНЬТЕ ВАННУ"
		accent = g.RED
	elif i>=0:
		if plant.halted[i]>0.:
			caption = "ЛЕНТА ОСТАНОВЛЕНА    /    %.1f с"%plant.halted[i]
		else:
			var side := "СПРАВА" if Plant.SIGNS[i]>0. else "СЛЕВА"
			var cam := canvas.get_viewport().get_camera_3d()
			if cam:
				var flow: Vector3 = cam.global_basis.inverse()*Vector3.RIGHT*Plant.SIGNS[i]
				side = ("СПРАВА" if flow.x>0. else "СЛЕВА") if absf(flow.x)>absf(flow.z) else ("ВПЕРЕДИ" if flow.z<0. else "СЗАДИ")
			var warning := "РАЗГОН" if plant.surge[i]>0. else "ЛЕНТА"
			caption = "%s   /   РАСПЛАВ %s   /   СЪЕЗЖАЙТЕ"%[warning,side]
			accent = g.RED if plant.surge[i]>0. else g.GOLD
	elif plant.night and not plant.restored():
		if plant.range_m<Plant.RADIUS:
			if boss.in_zone and boss.winding_up:
				caption = "УХОДИТЕ   /   РЕМОНТ СОХРАНИТСЯ"
				accent = g.RED
			elif plant.working: caption = "РЕМОНТ   /   ОСТАЛОСЬ %.1f с"%(Plant.REPAIR-plant.power)
			else: caption = "ЭЛЕКТРОЩИТ    /    ОСТАНОВИТЕСЬ В КРУГЕ"
		else:
			caption = "НЕТ СВЕТА   /   ЩИТ 0%d   /   %d м   /   %d%%"%[plant.nearest+1,ceili(plant.range_m),int(100.*plant.power/Plant.REPAIR)]
			var cam := canvas.get_viewport().get_camera_3d()
			if cam:
				var rel := cam.global_basis.inverse()*plant.to_pad
				canvas.draw_set_transform(Vector2(size.x*.5-221.*fit,size.y-144.*fit),atan2(rel.z,rel.x),Vector2.ONE*fit)
				g.polygon([14,0,-10,-10,-5,0,-10,10],g.CYAN,3)
	if caption=="": return
	canvas.draw_set_transform(Vector2(size.x*.5,size.y-144.*fit),0.,Vector2.ONE*fit)
	g.polygon([-197,-19,197,-19,185,18,-185,18],g.INK,2,accent)
	g.text(-177,4,caption,16,accent,354,g.CENTER,g.heavy)
	if plant.night and not plant.restored() and not plant.molten and i<0:
		g.box(-175,10,350,4,g.STEEL)
		g.box(-175,10,350*plant.power/Plant.REPAIR,4,g.CYAN)

# Keep environmental warnings under the sight, clear of the overhead blade cue.
func _riggers(g: Ink, size: Vector2, fit: float) -> void:
	if not battle: return
	var shop := battle.shop
	var i := shop.danger
	var warning := i>=0
	var accent := g.RED if warning else g.GOLD
	var caption := ""
	if not warning:
		for j in 3:
			if shop.timer[j]>0.:
				i = j
				break
	if i>=0:
		caption = "%s   /   %s   /   %.1f с"%[Shop.LABELS[i],"УЕЗЖАЙТЕ" if warning else "ДО УДАРА",shop.timer[i]]
	else: return
	canvas.draw_set_transform(Vector2(size.x*.5,size.y-190.*fit),0.,Vector2.ONE*fit)
	g.polygon([-172,-19,172,-19,159,19,-159,19],g.INK,2,accent)
	g.text(-152,4,caption,16,accent,304,g.CENTER,g.heavy)
	if i>=0:
		g.box(-147,10,294,4,g.STEEL)
		g.box(-147,10,294*(1.-shop.progress(i)),4,accent)
