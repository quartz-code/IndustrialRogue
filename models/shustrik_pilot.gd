extends "res://models/kuzina_pilot.gd"
## Общий кошачий скелет. Высокие уши, тёмная буква М и узкая белая проточина.
var look_up := 0.
var tap := 0.
var steer := 0.

func _init() -> void:
	_fur = Color("514b4c")
	_tip = Color("b6a493")
	_muzzle = Color("fff3e4")
	_chin = _muzzle

func build(art: Art) -> void:
	super.build(art)
	_head.name = "Shustrik"
	_head.scale = Vector3(.94,1.,1.)
	for i in 2:
		_ears[i].scale = Vector3(1.,1.08,1.)
		_eyes[i].scale = Vector3.ONE*.97
		_upper[i].scale = _eyes[i].scale
		_lower[i].scale = _eyes[i].scale

func _markings(p: Vector3, n: Vector3, cheek: float, socket: float, bridge: float) -> Color:
	var x := absf(p.x)
	var front := smoothstep(.1,.8,-n.z)
	var col := _fur.lerp(_tip,.64*front+.21*cheek)
	var brow := x-.21*sin(4.6*p.y+.4)+.04*sin(8.*p.y)
	var stripe := smoothstep(.02,.84,cos(14.*brow))
	col = col.lerp(INK,stripe*smoothstep(.22,.6,p.y))
	var bands := smoothstep(-.23,.74,cos(18.*p.y-6.*x))
	col = col.lerp(INK,bands*smoothstep(.82,1.34,x)*.9)
	var bib := 1.-smoothstep(-.12,.1,p.y+.13+.52*x-.05*sin(7.*p.x))
	var blaze := 1.-smoothstep(.097,.31,x+.102*p.y)
	col = col.lerp(_muzzle,front*maxf(bib,maxf(blaze,bridge)))
	return col.lerp(INK,smoothstep(.32,.68,socket))

func _skull() -> ArrayMesh:
	# The nose shares the head's indexed surface. Tint only the projecting leather.
	var head := super._skull()
	var data := head.surface_get_arrays(0)
	var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	for i in points.size():
		if points[i].z< -1.405 and absf(points[i].x)<.208 and colors[i].a>.8 and colors[i]!=INK:
			colors[i] = Color("bd6564").lerp(Color("ffb29c"),smoothstep(-.45,-.22,points[i].y))
	data[Mesh.ARRAY_COLOR] = colors
	head.clear_surfaces()
	head.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return head

func _eye() -> ArrayMesh:
	var eye := super._eye()
	var data := eye.surface_get_arrays(0)
	var colors: PackedColorArray = data[Mesh.ARRAY_COLOR]
	for i in colors.size():
		var c := colors[i]
		if c.r>.22 and c.b<.85:
			colors[i] = Color(c.r*.71,c.g*.91+.08,.28+c.b*.46)
	data[Mesh.ARRAY_COLOR] = colors
	eye.clear_surfaces()
	eye.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return eye

func pose(time: float, stage: int, gait: float) -> void:
	super.pose(time,stage,gait)
	_head.rotation.x += .093+.55*look_up
	_head.rotation.y = .46*steer+.06*sin(time*2.7)
	_head.rotation.z = .12*sin(time*1.52)-.22*steer-.14*look_up
	for i in 2:
		var s: float = SIDES[i]
		_ears[i].rotation.z += s*(.135+.08*i)
		_paws[i].position = Vector3(.99*s,3.8,-8.07)
		_paws[i].rotation.x = .18
	_paws[1].position.y += .44*tap
	_paws[1].rotation.z = .28*tap
