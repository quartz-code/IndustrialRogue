extends RefCounted
## Once a shot leaves its bore, turning the gun cannot bend its flight.
const Pattern = preload("res://director/pattern.gd")
const FLIGHT := .153
var shots: Array[MeshInstance3D] = []
var marks: Array[MeshInstance3D] = []
var tails: Array[MeshInstance3D] = []
var cores: Array[MeshInstance3D] = []
var starts: Array[Vector3] = []
var ends: Array[Vector3] = []
var elapsed: Array[float] = []
var markers: Pattern

func build(source: Pattern, radius: float) -> void:
	markers = source
	for i in 4:
		shots.append(source.projectile(false))
		marks.append(source.disc(Vector3.ZERO,radius))
		Pattern.charge(marks[i],1.)
		tails.append(source.line(Color("ff5210")))
		cores.append(source.line(Color("fff5ad")))
		starts.append(Vector3.ZERO)
		ends.append(Vector3.ZERO)
		elapsed.append(0.)
		hide(i)

func hide(i: int) -> void:
	marks[i].hide()
	shots[i].hide()
	tails[i].hide()
	cores[i].hide()

func launch(i: int, from: Vector3, to: Vector3) -> void:
	starts[i] = from
	ends[i] = to
	elapsed[i] = 0.
	var shot := shots[i]
	marks[i].position = to+Vector3.UP*(.14+i*.004)
	marks[i].show()
	shot.position = from
	shot.basis = Basis(Quaternion(Vector3.UP,from.direction_to(to)))
	shot.show()

func arrive(i: int, dt: float) -> bool:
	elapsed[i] += dt
	if elapsed[i]>=FLIGHT:
		hide(i)
		return true
	var nose := starts[i].lerp(ends[i],elapsed[i]/FLIGHT)
	shots[i].position = nose
	var trail := (starts[i]-nose).limit_length(11.)
	markers.span(tails[i],nose+trail,nose,.28,.28)
	markers.span(cores[i],nose+trail*.8,nose,.37,.37)
	return false
