extends CanvasLayer

const Ink = preload("res://ui/ink.gd")
const PINK := Color("ff508f")
const TITLES := ["ПРОВЕРКА", "ОХОТА", "ТЫГЫДЫК"]

var canvas := Control.new()
var clock := -3.0
var ratio := 1.0
var phase := 1
var notice := ""
var regent := false
var press_time := 0.
var entered := 0.
var finale_time := -1.
var precise := false
var part_label := ""
var part_until := 0.
var part_hp := 0
var part_max := 1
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
	finale_time = -1.
	ratio = clampf(health, 0., 1.)
	phase = clampi(stage, 1, 3)
	notice = message
	canvas.queue_redraw()

func show_part(label: String, hp: int, maximum: int, now: float) -> void:
	part_label = label
	part_hp = hp
	part_max = maximum
	part_until = now+(1.4 if hp else 2.2)

func _module(g: Ink) -> void:
	var scale := minf(1.05,canvas.size.x/1152.)
	var slide := smoothstep(0.,.17,part_until-clock)
	canvas.draw_set_transform(Vector2(canvas.size.x-284.*slide*scale,canvas.size.y*.41),0.,Vector2.ONE*scale)
	var accent := g.GOLD if part_hp>0 else g.RUST
	g.polygon([0,-19,296,-19,296,23,17,23],g.INK,3)
	g.text(23,5,part_label,16,g.MILK,157,g.LEFT,g.heavy)
	var status := "%d / %d"%[part_hp,part_max] if part_hp else "ОТКАЗ"
	g.text(180,5,status,16,accent,82,g.RIGHT,g.heavy)
	g.box(23,12,239,5,g.STEEL)
	if part_hp: g.box(23,12,239.*part_hp/part_max,5,accent)
	else: g.stripes(24,12,17,5,accent)

func finale(time: float, precision: bool) -> void:
	finale_time = maxf(finale_time,time)
	precise = precision
	show()
	canvas.queue_redraw()

func _ending(g: Ink) -> void:
	var size := canvas.size
	var s := minf(1.22,size.x/1280.)
	var bar := 32.*s*smoothstep(0.,.23,finale_time)
	g.box(0,0,size.x,bar,g.INK)
	g.box(0,size.y-bar,size.x,bar,g.INK)
	if precise and finale_time<.86:
		var open := smoothstep(0.,.1,finale_time)-smoothstep(.59,.86,finale_time)
		canvas.draw_set_transform(Vector2(size.x*.5,bar),-.037,Vector2.ONE*s*open)
		g.polygon([-194,-17,194,-17,176,22,-176,22],g.CYAN,3)
		g.text(-165,11,"ТОЧНОЕ ДОБИВАНИЕ",23,g.INK,330,g.CENTER,g.slant)
	var cutoff := 1.94 if regent else 2.45
	if finale_time<cutoff: return
	var slide := smoothstep(cutoff,cutoff+.19,finale_time)
	var accent := g.RUST if regent else PINK
	canvas.draw_set_transform(Vector2((slide-1.)*550.*s,size.y*.74),-.06,Vector2.ONE*s)
	g.polygon([-30,-69,272,-69,249,-32,-30,-32],accent,3)
	g.text(22,-43,"РЕГЕНТ  /  II" if regent else "БУРМАЛДА  /  БМ-09",19,g.INK,218,g.LEFT,g.heavy)
	g.polygon([-30,-34,468,-34,431,33,-30,33],g.INK)
	g.stripes(454,-27,4,36,accent)
	g.text(20,14,"КОРОНА СБИТА" if regent else "ПИЛОТ В ПОРЯДКЕ",38,g.MILK,408,g.LEFT,g.slant)
	g.polygon([-30,32,423,32,378,41,-30,41],accent)

func _paint() -> void:
	var g := Ink.new(canvas)
	if finale_time>=0.:
		_ending(g)
	elif clock < 0.:
		_intro(g)
	else:
		if not regent or phase==2: _phase_card(g)
		_bar(g)
		if part_until>clock: _module(g)
		if press_time>0.:
			canvas.draw_set_transform(Vector2(canvas.size.x*.5,canvas.size.y*.23),0.,Vector2.ONE)
			g.polygon([-210,-20,210,-20,193,20,-193,20],g.INK,3)
			g.stripes(-189,-11,3,22,PINK)
			g.text(-144,7,"ПРЕСС   /   СМЕНИТЕ ПОЗИЦИЮ   %.1f" % press_time,17,g.MILK,325,g.CENTER,g.heavy)

func _phase_card(g: Ink) -> void:
	var age := clock-entered
	if age<0. or age>=1.94: return
	var slide := smoothstep(0.,.21,age)-smoothstep(1.59,1.94,age)
	var scale := minf(1.12,canvas.size.x/1280.)
	var anchor := Vector2(-437.*(1.-slide)*scale,canvas.size.y*.61)
	canvas.draw_set_transform(anchor,-.062,Vector2.ONE*scale)
	var accent := (g.RUST if regent else [g.GOLD,PINK,g.RED][phase-1]) as Color
	g.polygon([-26,-65,188,-65,169,-30,-26,-30],accent,3)
	g.text(26,-40,"ФАЗА  "+["I","II","III"][phase-1],20,g.INK,130,g.LEFT,g.heavy)
	_insignia(g,accent,age)
	g.polygon([-26,-34,410,-34,383,21,-26,21],g.INK)
	g.text(20,5,("ФОРСАЖ" if regent else HEADLINES[phase-1]),30,g.MILK,355,g.LEFT,g.slant)
	g.polygon([-26,20,358,20,339,52,-26,52],accent,3)
	g.text(20,43,("Берегитесь отвала" if regent else TACTICS[phase-1]),18,g.INK,310,g.LEFT,g.heavy)

func _insignia(g: Ink, accent: Color, age: float) -> void:
	var rise := smoothstep(.16,.42,age)
	if regent:
		g.polygon([186,-36,178,-36-37*rise,202,-52,218,-36-52*rise,234,-52,258,-36-37*rise,251,-36],g.GOLD,4)
		g.polygon([213,-45,218,-57,223,-45,218,-40],g.INK)
	elif phase==2:
		for i in 3:
			var x := 180.+i*22.
			var tip := -38.-(33.+i*7.)*rise
			g.polygon([x,-36,x+9,-55,x+31,tip,x+17,-36],accent,3)
	elif phase==3:
		for i in 3:
			var x := 181.+i*(16.+9.*rise)
			g.polygon([x,-70,x+17,-70,x+28,-53,x+12,-36,x-5,-36,x+11,-53],accent,3)
	else:
		g.stripes(184,-61,3,24,accent)

func _intro(g: Ink) -> void:
	var stripe := g.RUST if regent else PINK
	var reveal := smoothstep(-3., -2.72, clock)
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
	var nameplate := "РЕГЕНТ" if regent else "БУРМАЛДА"
	g.text(28,27,nameplate,92,g.RUST,535,g.LEFT,g.slant)
	g.text(25,23,nameplate,92,g.MILK,535,g.LEFT,g.slant)
	g.polygon([-30,71,564,62,534,68,-30,80], g.INK)
	g.polygon([562,76,659,66,585,81], stripe)
	g.stripes(578,-48,3,28,g.INK)
	var lag := 1. - smoothstep(-2.81, -2.52, clock)
	canvas.draw_set_transform(anchor + Vector2(-585. * lag * factor,0), -.069, Vector2.ONE * factor)
	g.polygon([-50,51,497,48,474,95,-50,95], stripe, 4)
	g.text(35,81,"СМОТРИТЕЛЬ ПОЛИГОНА" if regent else "ДИРЕКТОР КОНЦЕРНА «ЗЕНИТ»",24,g.INK,433,g.LEFT,g.heavy)

func _bar(g: Ink) -> void:
	var s := canvas.size
	var factor := clampf((s.x - 510.) / 600., .6, 1.)
	canvas.draw_set_transform(Vector2(s.x * .5, s.y - 20.), 0., Vector2.ONE * factor)
	var accent := (g.RUST if regent else [g.GOLD,PINK,g.RED][phase-1]) as Color
	g.polygon([-284,-58,284,-58,267,0,-267,0],g.INK)
	g.polygon([-283,-56,-206,-56,-214,-30,-275,-30],accent)
	g.text(-276,-36,"РАНГ II" if regent else "БМ-09",16,g.INK,62,g.CENTER,g.heavy)
	g.text(-197,-34,"РЕГЕНТ" if regent else "БУРМАЛДА",20,g.MILK,161,g.LEFT,g.slant)
	var caption: String = ["I","II","III"][phase-1]+"  /  "+TITLES[phase-1]
	if regent: caption = "I  /  ПЕРЕХВАТ" if phase==1 else "II  /  ФОРСАЖ"
	g.text(-40,-35,caption,16,accent,202,g.LEFT,g.heavy)
	g.text(169,-34,"%d%%" % ceili(ratio * 100.),19,g.MILK,92,g.RIGHT,g.heavy)
	g.box(-258,-23,516,12,g.STEEL)
	g.box(-258,-23,516 * ratio,12,accent)
	# Nine cells, with the three groups respecting the real HP thresholds.
	for cutoff: float in ([] if regent else [.10,.20,.30+.35/3.,.30+.7/3.,.65+.35/3.,.65+.7/3.]):
		g.box(-259.+516.*cutoff,-23,2,12,g.INK)
	for cutoff: float in ([.50] if regent else [.30,.65]):
		var x := -258. + 516. * cutoff
		g.box(x-3,-25,6,16,g.INK)
		g.box(x-1,-23,2,12,g.PAPER)
	if ratio>0. and ratio<=.10:
		g.polygon([-227,-114,227,-114,210,-85,-210,-85],g.CYAN,3)
		g.text(-201,-94,"ДОБИВАНИЕ   /   БЕЙТЕ В БИРЮЗОВЫЙ БЛОК",16,g.INK,402,g.CENTER,g.heavy)
	if not notice.is_empty():
		g.polygon([-276,-85,276,-85,284,-58,-284,-58],g.GUN)
		g.text(-266,-65,notice,16,g.MILK,532,g.CENTER,g.heavy)
