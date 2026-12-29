extends CanvasLayer
const Ink = preload("res://ui/ink.gd")
const Kuzma = preload("res://director/kuzma.gd")
const NAMES := ["I   /   ВОСЕМЬ ШАГОВ","II   /   ВЕРХНИЙ ПУТЬ","III   /   НОЧНАЯ ОХОТА","IV   /   СРЫВ ТОРМОЗОВ"]
var canvas := Control.new()
var boss: Kuzma
var intro := 0.
var escaped := false

func _ready() -> void:
	layer = 5
	canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	canvas.draw.connect(_paint)

func _paint() -> void:
	var g := Ink.new(canvas)
	var size := canvas.size
	var fit := minf(size.x/1280.,size.y/720.)
	if intro>=0. or escaped:
		if intro<2.1 and not escaped: return
		var slide := smoothstep(2.1,2.38,intro) if not escaped else 1.
		canvas.draw_set_transform(Vector2(47.-490.*(1.-slide),size.y*.73),-.079,Vector2.ONE*fit)
		g.polygon([-120,-81,330,-81,302,-42,-120,-42],g.CYAN,5)
		g.text(0,-54,"ЦЕХ № 13   /   НОЧНАЯ СМЕНА",21,g.INK,302,g.LEFT,g.heavy)
		g.polygon([-120,-43,467,-43,410,62,-120,62],g.INK,4)
		g.text(-4,40,"КУЗЬМА",91,g.MILK,408,g.LEFT,g.slant)
		g.polygon([-120,62,414,62,390,104,-120,104],g.CYAN,4)
		g.text(1,92,"ПИЛОТ ЭВАКУИРОВАН" if escaped else "ОХОТНИК ЗА ПЯТКАМИ",26,g.INK,376,g.LEFT,g.slant)
		for j in 3:
			var x := 469.+j*23.
			g.line(x,-40,x-51,57,g.CYAN,11)
		return
	if not is_instance_valid(boss): return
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
		if boss.cycle>0. and boss.cycle<2.63:
			# This stays visible even when the windscreen hides the floor stencil.
			canvas.draw_set_transform(Vector2(size.x*.5,size.y*.32),0.,Vector2.ONE*fit)
			var danger := g.RED if boss.in_zone else g.CYAN
			g.polygon([-123,-18,123,-18,111,15,-111,15],g.INK,2,danger)
			var label := "ПОД КЛИНКОМ" if boss.in_zone else "ВНЕ УДАРА"
			g.text(-110,5,label,18,danger,220,g.CENTER,g.heavy)
			g.box(-104,10,208*(1.-boss.pulse),4,danger)
		canvas.draw_set_transform(Vector2(size.x*.5,99.*fit),0.,Vector2.ONE*fit)
		g.polygon([-138,-10,138,-10,125,24,-125,24],g.INK)
		g.text(-118,13,"МОТОР  /  СЛЫШНО" if boss.noise else "НАКАТ  /  ТИХО",16,g.RED if boss.noise else g.CYAN,236,g.CENTER,g.heavy)
