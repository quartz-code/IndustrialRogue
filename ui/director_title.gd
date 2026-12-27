extends CanvasLayer

const Ink = preload("res://ui/ink.gd")
const PINK := Color("ff508f")
const TITLES := ["ПРОВЕРКА", "ОХОТА", "ТЫГЫДЫК"]

var canvas := Control.new()
var clock := -3.0
var ratio := 1.0
var phase := 1
var notice := ""

func _ready() -> void:
	layer = 5
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)

func display(t: float, health: float, stage: int, message: String) -> void:
	clock = t
	ratio = clampf(health, 0., 1.)
	phase = clampi(stage, 1, 3)
	notice = message
	canvas.queue_redraw()

func _paint() -> void:
	var g := Ink.new(canvas)
	if clock < 0.:
		_intro(g)
	else:
		_bar(g)

func _intro(g: Ink) -> void:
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
	g.polygon([-50,-81,586,-85,557,-51,646,-63,574,56,-50,70], PINK)
	g.polygon([-50,-62,608,-70,566,52,-50,58], g.INK)
	g.polygon([-50,-112,352,-112,327,-70,-50,-67], g.GOLD, 4)
	g.stripes(352, -108, 5, 29, g.GOLD)
	g.text(34,-83,"ЛЕГЕНДАРНЫЙ БОСС",23,g.INK,288,g.LEFT,g.heavy)
	g.text(28,27,"БУРМАЛДА",92,g.RUST,535,g.LEFT,g.slant)
	g.text(25,23,"БУРМАЛДА",92,g.MILK,535,g.LEFT,g.slant)
	g.polygon([-30,71,564,62,534,68,-30,80], g.INK)
	g.polygon([562,76,659,66,585,81], PINK)
	g.stripes(578,-48,3,28,g.INK)
	var lag := 1. - smoothstep(-2.81, -2.52, clock)
	canvas.draw_set_transform(anchor + Vector2(-585. * lag * factor,0), -.069, Vector2.ONE * factor)
	g.polygon([-50,51,497,48,474,95,-50,95], PINK, 4)
	g.text(35,81,"ДИРЕКТОР КОНЦЕРНА «ЗЕНИТ»",24,g.INK,433,g.LEFT,g.heavy)

func _bar(g: Ink) -> void:
	var s := canvas.size
	var factor := clampf((s.x - 510.) / 600., .6, 1.)
	canvas.draw_set_transform(Vector2(s.x * .5, s.y - 20.), 0., Vector2.ONE * factor)
	var accent := g.RED if phase == 3 else g.GOLD
	g.polygon([-284,-58,284,-58,267,0,-267,0],g.INK)
	g.polygon([-283,-56,-206,-56,-214,-30,-275,-30],accent)
	g.text(-276,-36,"БМ-09",16,g.INK,62,g.CENTER,g.heavy)
	g.text(-197,-34,"БУРМАЛДА",20,g.MILK,161,g.LEFT,g.slant)
	g.text(-40,-35,["I","II","III"][phase-1]+"  /  "+TITLES[phase-1],16,accent,202,g.LEFT,g.heavy)
	g.text(169,-34,"%d%%" % ceili(ratio * 100.),19,g.MILK,92,g.RIGHT,g.heavy)
	g.box(-258,-23,516,12,g.STEEL)
	g.box(-258,-23,516 * ratio,12,accent)
	for cutoff: float in [.30,.65]:
		var x := -258. + 516. * cutoff
		g.box(x-3,-25,6,16,g.INK)
		g.box(x-1,-23,2,12,g.PAPER)
	if not notice.is_empty():
		g.polygon([-276,-85,276,-85,284,-58,-284,-58],g.GUN)
		g.text(-266,-65,notice,16,g.MILK,532,g.CENTER,g.heavy)
