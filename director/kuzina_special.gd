extends "res://director/pattern.gd"
## Recorded positions never follow the car after a print appears.
enum Move { NONE, PAWS, PULSE, HAND }
const RADIUS := 5.8
const STEP_TIME := .65
const BAND := 5.5
const WIND := 1.85
const SWEEP := 1.5
const ARC := .82
const BEAM := 1.65
var move := Move.NONE
var origin := Vector3.ZERO
var aim := Vector3.ZERO
var elapsed := 0.
var reverse := false
var marks: Array[MeshInstance3D] = []
var beams: Array[MeshInstance3D] = []
var crossed := false
var hint := ""
var power := 0.

func cancel() -> void:
	clear_parts()
	marks.clear()
	beams.clear()
	move = Move.NONE
	power = 0.
	hint = ""

func _mark(point: Vector3, radius: float, width := 0.) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE*(radius+width)*2.
	var mark := art.mesh(self,flat(point)+Vector3.UP*(.16+.01*marks.size()),plane,Color.WHITE)
	var shader := ShaderMaterial.new()
	shader.shader = preload("res://assets/shaders/kuzina_mark.gdshader")
	shader.set_shader_parameter("radius",radius)
	shader.set_shader_parameter("half_width",width)
	mark.material_override = shader
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marks.append(mark)

func begin(kind: Move, source: Vector3, target: Vector3, risen: bool) -> void:
	cancel()
	move = kind
	origin = flat(source)
	aim = flat(target)
	elapsed = 0.
	reverse = risen
	crossed = false
	match move:
		Move.PAWS:
			hint = "Обратный след   /   Не возвращайтесь на следы" if reverse else "Белые лапки   /   Не останавливайтесь"
			_mark(aim,RADIUS)
		Move.PULSE:
			hint = "Пульс   /   Ближе или дальше от Кузины"
			_mark(origin,origin.distance_to(aim),BAND)
		Move.HAND:
			hint = "Секундная стрелка   /   За укрытие или щит Q"
			beams = [line(HOT),line(Color("ff304364")),line(Color("ff974976"))]

func advance(dt: float, driver: Vector3) -> void:
	elapsed += dt
	power = minf(1.,elapsed/WIND)
	match move:
		Move.PAWS:
			_prints(flat(driver))
		Move.PULSE:
			charge(marks[0],power)
			if elapsed>=WIND:
				# The discharge travels through the tarmac, including behind cover.
				var distance := aim.distance_to(origin)
				if absf(flat(driver).distance_to(origin)-distance)<=BAND:
					harm.emit(44,origin)
				impact.emit(aim,BAND)
				cancel()
		Move.HAND:
			_sweep(flat(driver))

func _prints(driver: Vector3) -> void:
	if marks.size()<3 and elapsed>=marks.size()*STEP_TIME:
		_mark(driver,RADIUS)
	for i in marks.size():
		var mark := marks[i]
		if not mark.visible: continue
		var start := STEP_TIME*i
		# Even the last recorded print gives the driver time to get clear.
		var due := 2.85+(2-i)*.51 if reverse else start+1.65
		charge(mark,(elapsed-start)/(due-start))
		if elapsed>=due:
			mark.hide()
			var point := flat(mark.position)
			impact.emit(point,RADIUS)
			if driver.distance_to(point)<=RADIUS: harm.emit(32,point)
	if marks.size()==3 and not marks[0 if reverse else 2].visible: cancel()

func _sweep(driver: Vector3) -> void:
	var fraction := clampf((elapsed-WIND)/SWEEP,0.,1.)
	var angle := ARC*(-1. if reverse else 1.)
	var axis := origin.direction_to(aim)
	var tip := clip(origin,origin+axis.rotated(Vector3.UP,lerpf(-angle,angle,fraction))*90.)
	var end := clip(origin,origin+axis.rotated(Vector3.UP,angle)*90.)
	var floor_y := Vector3.UP*.19
	var y := Vector3.UP*1.52
	var firing := elapsed>=WIND
	var size := .38 if firing else .055
	span(beams[0],origin+y,tip+y,size,size)
	span(beams[1],origin+floor_y,tip+floor_y,2.*BEAM,.04)
	span(beams[2],origin+floor_y,end+floor_y,.26,.04)
	if firing and not crossed and on_line(driver,origin,tip,BEAM):
		crossed = true
		harm.emit(36,origin)
		impact.emit(driver,2.4)
	if fraction>=1.: cancel()
