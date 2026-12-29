extends Node3D
## Pooled targeting marks for the BM-09's two converging emitters.
const Bot = preload("res://models/bots.gd")
const Rig = preload("res://models/burmalda_rig.gd")
const RADIUS := 5.75
const HOT := Color("fff3bc")
const LASER := Color("ff3455")
const PINK := Color("ff248580")
var mark := Node3D.new()
var countdown: MeshInstance3D
var beams: Array[MeshInstance3D] = []
var halos: Array[MeshInstance3D] = []
var coils: Array[MeshInstance3D] = []
var flares: Array[MeshInstance3D] = []

func _mesh(parent: Node3D, shape: PrimitiveMesh, tint: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = shape
	part.material_override = Bot._glow(tint)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func build() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	add_child(mark)
	var ring := TorusMesh.new()
	ring.rings = 56
	ring.ring_segments = 6
	ring.inner_radius = RADIUS-.24
	ring.outer_radius = RADIUS
	_mesh(mark,ring,LASER)
	countdown = _mesh(mark,ring,HOT)
	countdown.position.y = .045
	var disc := CylinderMesh.new()
	disc.radial_segments = 48
	disc.top_radius = RADIUS
	disc.bottom_radius = RADIUS
	disc.height = .02
	_mesh(mark,disc,Color("ff393951"))
	var bar := BoxMesh.new()
	bar.size = Vector3(.21,.08,1.25)
	for i in 8:
		var tick := _mesh(mark,bar,LASER)
		tick.rotation.y = TAU*i/8.
		tick.position = tick.basis.z*(RADIUS-.67)
	var coil := TorusMesh.new()
	coil.rings = 28
	coil.ring_segments = 5
	coil.inner_radius = .9
	coil.outer_radius = 1.06
	var ray := CylinderMesh.new()
	ray.height = 1.
	ray.radial_segments = 8
	var spark := SphereMesh.new()
	spark.radial_segments = 12
	spark.rings = 6
	for i in 2:
		beams.append(_mesh(self,ray,LASER))
		halos.append(_mesh(self,ray,PINK))
		flares.append(_mesh(self,spark,HOT))
		coils.append(_mesh(self,coil,HOT))
		coils.append(_mesh(self,coil,PINK))
	hide()

func disable(index: int) -> void:
	for part in [beams[index],halos[index],coils[index*2],coils[index*2+1],flares[index]]:
		part.hide()

func display(rig: Rig, point: Vector3, charge: float, firing: bool) -> void:
	show()
	mark.global_position = point
	countdown.visible = not firing
	countdown.scale = Vector3.ONE*maxf(.04,1.-charge)
	for i in 2:
		if not rig.emitters[i].visible: continue
		var origin := rig.muzzle(i)
		var offset := point-origin
		var frame := Basis(Quaternion(Vector3.UP,offset.normalized()))
		var length := offset.length()
		for j in 2:
			var band := coils[2*i+j]
			var step := fposmod(charge*2.9+j*.5,1.)
			var radius := 1.65-step*.94 if not firing else 2.2-j*.57
			band.transform = Transform3D(frame.scaled_local(Vector3(radius,1.,radius)),origin+frame.y*(1.-step)*2.1)
		var width := .46 if firing else .035+.078*charge
		beams[i].visible = charge>=.46
		halos[i].visible = beams[i].visible
		var center := origin.lerp(point,.5)
		beams[i].material_override = Bot._glow(HOT if firing else LASER)
		beams[i].transform = Transform3D(frame.scaled_local(Vector3(width,length,width)),center)
		halos[i].transform = Transform3D(frame.scaled_local(Vector3(width*3.,length,width*3.)),center)
		flares[i].position = origin
		flares[i].scale = Vector3.ONE*(1.68 if firing else .14+.89*charge*charge)
