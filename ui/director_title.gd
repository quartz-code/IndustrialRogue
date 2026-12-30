extends CanvasLayer

const Ink = preload("res://ui/ink.gd")
const Circuit = preload("res://director/shustrik_special.gd")
const PINK := Color("ff508f")
const TITLES := ["ПРОВЕРКА", "ОХОТА", "ТЫГЫДЫК"]

var canvas := Control.new()
var clock := -3.0
var ratio := 1.0
var phase := 1
var notice := ""
var regent := false
const KUZINA_INTRO := 12.
var kuzina := false
var shustrik := false
var charge := 2
const SHUSTRIK_PHASES := ["ПЕРЕХВАТ","НА ЗАЦЕПЕ","РОСЧЕРК"]
var pin_index := -1
var _post := Vector3.ZERO
var grounded := false
var landing := -1.
var press_time := 0.
var entered := 0.
const HEADLINES := ["ПЛАНОВАЯ ПРОВЕРКА","СВЕРХУРОЧНАЯ СМЕНА","ТЫГЫДЫК"]
const TACTICS := ["Двойной залп и таран","Уходите из зоны прыжка","Бейте после трёх рывков"]

func _ready() -> void:
	layer = 5
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)

func display(t: float, health: float, stage: int, message: String) -> void:
	# The combat clock stops with gameplay, including during pause.
	if stage!=phase or (clock<0. and t>=0.): entered = t
	clock = t
	ratio = clampf(health, 0., 1.)
	phase = clampi(stage, 1, 3)
	notice = message
	canvas.queue_redraw()

func reply(t: float) -> void:
	landing = t
	canvas.queue_redraw()

func _paint() -> void:
	var g := Ink.new(canvas)
	if landing>=0.:
		var factor := minf(1.15,canvas.size.x/1280.)
		canvas.draw_set_transform(Vector2(0,canvas.size.y*.84),-.041,Vector2.ONE*factor)
		g.polygon([-32,-57,251,-57,232,-24,-32,-24],g.GOLD,3)
		g.text(26,-33,"ВЫШКА" if landing<2.4 else "КВ-02    /    КУЗИНА",18,g.INK,198,g.LEFT,g.heavy)
		g.polygon([-32,-24,385,-24,361,22,-32,22],g.INK)
		g.text(26,9,"Кузина, как слышишь?" if landing<2.4 else "Мяу!",23,g.MILK,325,g.LEFT,g.heavy)
	elif clock < 0.:
		_intro(g)
	else:
		if not regent or phase==2: _phase_card(g)
		_bar(g)
		if shustrik and pin_index>=0: _pin_marker(g)
		if press_time>0.:
			canvas.draw_set_transform(Vector2(canvas.size.x*.5,canvas.size.y*.23),0.,Vector2.ONE)
			g.polygon([-210,-20,210,-20,193,20,-193,20],g.INK,3)
			g.stripes(-189,-11,3,22,PINK)
			g.text(-144,7,"ПРЕСС   /   СМЕНИТЕ ПОЗИЦИЮ   %.1f" % press_time,17,g.MILK,325,g.CENTER,g.heavy)

# The second pivot of the lightning run can land behind the driver.
# Guide the camera to a live target without moving the driver's crosshair.
func track_pin(circuit: Circuit) -> void:
	pin_index = -1
	if not circuit or circuit.struck or circuit.slipping: return
	match circuit.move:
		Circuit.Move.BOLT:
			if circuit.pin_hp[1]>0: pin_index = 1
		Circuit.Move.FENCE, Circuit.Move.SLING, Circuit.Move.SWEEP:
			if circuit.pin_hp[0]>0: pin_index = 0
			if circuit.move==Circuit.Move.FENCE and circuit.pin_hp[1]>0:
				var cam := get_viewport().get_camera_3d()
				if cam and cam.is_position_in_frustum(circuit.route.pins[1]+Circuit.TIP):
					pin_index = 1
	if pin_index>=0: _post = circuit.route.pins[pin_index]+Vector3.UP*2.52

func _pin_marker(g: Ink) -> void:
	var cam := get_viewport().get_camera_3d()
	if not cam: return
	var size := canvas.size
	var local := cam.to_local(_post)
	var side := -1. if local.x<0. else 1.
	var anchor := Vector2(size.x*.5+side*(size.x*.5-81.),size.y*.396)
	var direction := Vector2(side,0.)
	if not cam.is_position_behind(_post):
		var screen := cam.unproject_position(_post)
		if screen.x>=64. and screen.x<=size.x-64.:
			anchor = Vector2(screen.x,clampf(screen.y-42.,202.,size.y-146.))
			if absf(anchor.x-size.x*.5)<68. and absf(anchor.y-size.y*.5)<47.:
				anchor.y = size.y*.5-52.
			direction = Vector2.UP if screen.y<anchor.y else Vector2.DOWN
	if clock-entered<1.94 and anchor.x<525.:
		anchor.y = minf(anchor.y,size.y*.61-102.)
	canvas.draw_set_transform(anchor)
	g.polygon([-50,-13,51,-13,45,13,-56,13],g.INK,2,g.CYAN)
	g.text(-47,5,"ШТЫРЬ %02d"%(pin_index+1),15,g.MILK,90,g.CENTER,g.heavy)
	var offset := 65. if direction.x!=0. else 23.
	canvas.draw_set_transform(anchor+direction*offset,direction.angle())
	g.polygon([-6,-10,8,0,-6,10,-3,0],g.CYAN,2)
	canvas.draw_set_transform(Vector2.ZERO)

func _nameplate() -> String:
	if shustrik: return "ШУСТРИК"
	if kuzina: return "КУЗИНА"
	return "РЕГЕНТ" if regent else "БУРМАЛДА"

func _accent(g: Ink) -> Color:
	if shustrik:
		return [Color("64dcff"),Color("ffb64a"),Color("b8a0ff")][phase-1]
	if kuzina:
		return [Color("ff942c"),Color("7ee3ff"),Color("ff5353")][phase-1]
	return g.RUST if regent else [g.GOLD,PINK,g.RED][phase-1]

func _phase_card(g: Ink) -> void:
	var age := clock-entered
	if age<0. or age>=1.94: return
	var slide := smoothstep(0.,.21,age)-smoothstep(1.59,1.94,age)
	var scale := minf(1.12,canvas.size.x/1280.)
	var anchor := Vector2(-437.*(1.-slide)*scale,canvas.size.y*.61)
	canvas.draw_set_transform(anchor,-.062,Vector2.ONE*scale)
	var accent := _accent(g)
	g.polygon([-26,-65,188,-65,169,-30,-26,-30],accent,3)
	g.text(26,-40,"ФАЗА  "+["I","II","III"][phase-1],20,g.INK,130,g.LEFT,g.heavy)
	g.stripes(184,-61,phase+2,24,accent)
	g.polygon([-26,-34,410,-34,383,21,-26,21],g.INK)
	var headline: String = "ФОРСАЖ" if regent else HEADLINES[phase-1]
	var tactic: String = "Берегитесь отвала" if regent else TACTICS[phase-1]
	if kuzina:
		headline = ["РУЛЁЖКА","ВЗЛЁТ РАЗРЕШЁН","КАСАНИЕ"][phase-1]
		tactic = ["Уходите от винтов","Цельтесь в двигатели","Не стойте под шасси"][phase-1]
		if grounded:
			headline = "ОТКАЗ ДВИГАТЕЛЕЙ"
			tactic = "Уходите от тарана"
	if shustrik:
		headline = SHUSTRIK_PHASES[phase-1]
		tactic = ["Стреляйте после рывка","Сбивайте штыри","Выбейте второй штырь"][phase-1]
	g.text(20,5,headline,30,g.MILK,355,g.LEFT,g.slant)
	g.polygon([-26,20,358,20,339,52,-26,52],accent,3)
	g.text(20,43,tactic,18,g.INK,310,g.LEFT,g.heavy)

func _call(g: Ink) -> void:
	var t := clock+KUZINA_INTRO
	var slide := smoothstep(0.,.26,t)-smoothstep(7.54,7.96,t)
	var size := canvas.size
	var factor := minf(1.15,size.x/1280.)
	var anchor := Vector2(-430.*(1.-slide)*factor,size.y*.79)
	canvas.draw_set_transform(anchor,-.043,Vector2.ONE*factor)
	var corrected := t>=4.76
	var accent := Color("79ebff") if corrected else _accent(g)
	g.polygon([-32,-63,288,-63,267,-29,-32,-29],accent,3)
	g.text(26,-39,"ВЕКТОР    /    БОРТ КВ-02",18,g.INK,237,g.LEFT,g.heavy)
	g.polygon([-32,-32,352,-32,316,34,-32,34],g.INK)
	g.text(25,15,"КУЗИНА" if corrected else "КУЗЯ",42,g.MILK,218,g.LEFT,g.slant)
	if not corrected and t>3.64:
		g.polygon([22,5,21,-1,154,-10,152,-4],g.RED)
	for i in 8:
		var h := 4.+absf(sin(t*11.+2.41*i))*24.
		g.box(244+i*9,-h*.5,5,h,accent)
	var subtitle := "Кузя, приём. Доложи готовность."
	if t>2.83: subtitle = "Мяу!" if t<4.66 else "Кузина. Поправку принял."
	g.polygon([-32,34,402,34,381,67,-32,67],g.INK)
	g.text(26,57,subtitle,18,g.MILK,348,g.LEFT,g.heavy)

func _intro(g: Ink) -> void:
	if kuzina and clock< -4.:
		_call(g)
		return
	var stripe := _accent(g) if kuzina or regent or shustrik else PINK
	var reveal := smoothstep(-3.72,-3.44,clock) if kuzina else smoothstep(-3., -2.72, clock)
	var exit_slide := smoothstep(-.25, 0., clock)
	var progress := reveal - exit_slide
	var size := canvas.size
	var factor := minf(1.15, size.x / 1280.)
	var height := 35. * progress
	g.box(0, 0, size.x, height, g.INK)
	g.box(0, size.y - height, size.x, height, g.INK)
	# Offset the three plates independently so the name lands before the role.
	var slide := -740. * (1. - progress) + 10. * (clock + 2.7)
	var anchor := Vector2(slide * factor, size.y * .55)
	canvas.draw_set_transform(anchor, -.099, Vector2.ONE * factor)
	g.polygon([-50,-81,586,-85,557,-51,646,-63,574,56,-50,70], stripe)
	g.polygon([-50,-62,608,-70,566,52,-50,58], g.INK)
	g.polygon([-50,-112,352,-112,327,-70,-50,-67], g.GOLD, 4)
	g.stripes(352, -108, 5, 29, g.GOLD)
	g.text(34,-83,"БОСС   /   РАНГ II" if regent else "ЛЕГЕНДАРНЫЙ БОСС",23,g.INK,288,g.LEFT,g.heavy)
	var nameplate := _nameplate()
	g.text(28,27,nameplate,92,g.RUST,535,g.LEFT,g.slant)
	g.text(25,23,nameplate,92,g.MILK,535,g.LEFT,g.slant)
	g.polygon([-30,71,564,62,534,68,-30,80], g.INK)
	g.polygon([562,76,659,66,585,81], stripe)
	g.stripes(578,-48,3,28,g.INK)
	var lag := 1. - smoothstep(-2.81, -2.52, clock+.72 if kuzina else clock)
	canvas.draw_set_transform(anchor + Vector2(-585. * lag * factor,0), -.069, Vector2.ONE * factor)
	g.polygon([-50,51,497,48,474,95,-50,95], stripe, 4)
	var role := "СМОТРИТЕЛЬ ПОЛИГОНА" if regent else "ДИРЕКТОР КОНЦЕРНА «ЗЕНИТ»"
	if shustrik: role = "«МОЛНИЯ»"
	g.text(35,81,"«ВОСКРЕСШАЯ»" if kuzina else role,24,g.INK,433,g.LEFT,g.heavy)

	if kuzina:
		g.polygon([-50,99,448,96,427,129,-50,134],g.INK)
		g.text(34,123,"ВЕКТОР    /    ПИЛОТ-ИСПЫТАТЕЛЬ",18,g.MILK,380,g.LEFT,g.heavy)

func _bar(g: Ink) -> void:
	var s := canvas.size
	var factor := clampf((s.x - 510.) / 600., .6, 1.)
	canvas.draw_set_transform(Vector2(s.x * .5, s.y - 20.), 0., Vector2.ONE * factor)
	var accent := _accent(g)
	g.polygon([-284,-58,284,-58,267,0,-267,0],g.INK)
	g.polygon([-283,-56,-206,-56,-214,-30,-275,-30],accent)
	var badge := "КВ-02" if kuzina else ("РАНГ II" if regent else "БМ-09")
	g.text(-276,-36,"№ 03" if shustrik else badge,16,g.INK,62,g.CENTER,g.heavy)
	g.text(-197,-34,_nameplate(),20,g.MILK,161,g.LEFT,g.slant)
	var caption: String = ["I","II","III"][phase-1]+"  /  "+TITLES[phase-1]
	if regent: caption = "I  /  ПЕРЕХВАТ" if phase==1 else "II  /  ФОРСАЖ"
	if kuzina:
		caption = ["I  /  РУЛЁЖКА","II  /  В ВОЗДУХЕ","III  /  КАСАНИЕ"][phase-1]
		if grounded: caption = ["I","II","III"][phase-1]+"  /  НА ЗЕМЛЕ"
	if shustrik:
		caption = ["I","II","III"][phase-1]+"  /  "+SHUSTRIK_PHASES[phase-1]
		# Two copper cells mirror the actual capacitor, even when driving head-on.
		g.polygon([145,-51,154,-51,148,-43,154,-43,141,-31,145,-41,139,-41],g.GOLD)
		for i in 2:
			var x := 161.+i*19.
			g.polygon([x,-49,x+16,-49,x+12,-35,x-4,-35],g.GOLD if i<charge else g.STEEL)
	g.text(-40,-35,caption,16,accent,170 if shustrik else 202,g.LEFT,g.heavy)
	g.text(169,-34,"%d%%" % ceili(ratio * 100.),19,g.MILK,92,g.RIGHT,g.heavy)
	g.box(-258,-23,516,12,g.STEEL)
	g.box(-258,-23,516 * ratio,12,accent)
	# Nine cells, with the three groups respecting the real HP thresholds.
	for cutoff: float in ([] if regent or kuzina or shustrik else [.10,.20,.30+.35/3.,.30+.7/3.,.65+.35/3.,.65+.7/3.]):
		g.box(-259.+516.*cutoff,-23,2,12,g.INK)
	var thresholds := [.50] if regent else [.30,.65]
	if kuzina or shustrik: thresholds = [.30,.70]
	for cutoff: float in thresholds:
		var x := -258. + 516. * cutoff
		g.box(x-3,-25,6,16,g.INK)
		g.box(x-1,-23,2,12,g.PAPER)
	if not notice.is_empty():
		g.polygon([-276,-85,276,-85,284,-58,-284,-58],g.GUN)
		g.text(-266,-65,notice,16,g.MILK,532,g.CENTER,g.heavy)
