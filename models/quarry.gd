extends "res://models/mesh_builder.gd"

const CLAY := Color("bd603b")
const SAND := Color("d18a59")
const STEEL := Color("504943")
const WOOD := Color("9c653b")
const IVORY := Color("ebe1bd")
var rng := RandomNumberGenerator.new()

func mesa(pos: Vector3,r: float,h: float) -> void:
	var base := PackedVector3Array()
	var n := 11
	for j in n:
		var theta := TAU*j/n
		base.append(Vector3(cos(theta),0,sin(theta))*r*rng.randf_range(.82,1.14))
	var last := PackedVector3Array()
	var radii := [1.32,1.04,.89,.87,.83,.8,.78,.72,.69,.65]
	var heights := [-.1,.19,.35,.55,.57,.64,.65,.945,.98,1.]
	var bands := [CLAY,SAND,CLAY,Color("a64d32"),SAND,CLAY,WOOD,CLAY,SAND,Color("e9ac74")]
	for k in heights.size():
		var ring := PackedVector3Array()
		for j in n:
			ring.append(pos+base[j]*float(radii[k])+Vector3.UP*(h*float(heights[k])+sin(j*3.4)*.49))
		for j in n:
			if k:
				quad(last[j-1],ring[j-1],ring[j],last[j],bands[k])
			if k==heights.size()-1:
				face(pos+Vector3.UP*h,ring[j],ring[j-1],SAND)
		last = ring

func tower(pos: Vector3) -> void:
	for s in [-1,1]:
		for t in [-1,1]:
			var p := Vector3(1.6*s,0,1.6*t)
			rod(pos+p,pos+p+Vector3.UP*9,.14,STEEL,6)
			for j in 3:
				rod(pos+p+Vector3.UP*3*j,pos+Vector3(-p.x,3*j+3,p.z),.067,STEEL,5)
	rod(pos+Vector3.UP*8.75,pos+Vector3.UP*9.1,3.54,STEEL,18)
	rod(pos+Vector3.UP*9,pos+Vector3.UP*14.5,2.85,WOOD,24)
	for i in 4:
		rod(pos+Vector3.UP*(9.4+i*1.49),pos+Vector3.UP*(9.56+i*1.49),2.91,STEEL,24)
	rod(pos+Vector3.UP*14.5,pos+Vector3.UP*16.5,3.21,CLAY,18,.25)
	rod(pos+Vector3.UP*9.73,pos+Vector3.UP*11.35,2.89,IVORY,24)

func landscape() -> void:
	rng.seed = 751
	for i in 42:
		var theta := TAU*i/42
		var p := Vector3(sin(theta),0,cos(theta))
		mesa(p*rng.randf_range(92,128),rng.randf_range(9,24),rng.randf_range(10,46))
		if i%4==0:
			mesa(p*76,6,rng.randf_range(9,28))
	for j in 4:
		frame = Basis(Vector3.UP,j*PI/2)
		tower(Vector3(-21,0,-55))
		for i in range(-39,44,12):
			var p := Vector3(i,0,-49)
			rod(p,p+Vector3.UP*8,.123,WOOD,8)
			plate(p+Vector3.UP*7.6,Vector3(2,.17,.22),STEEL)
			for t in [-1,1]:
				for k in 6:
					var v := p+Vector3(.34*t,7.8,0)
					rod(v+Vector3(k*2,.08*(k-3)**2,0),v+Vector3((k+1)*2,.08*(k-2)**2,0),.035,STEEL,5)
		for i in 24:
			var p := Vector3(-43.125+3.75*i,0,-45)
			plate(p+Vector3.UP*.65,Vector3(3.71,1.3,1.1),Color("ae9474"),.12)
			plate(p+Vector3.UP*1.78,Vector3(3.71,1.42,.51),Color("cdb895"),.084)
			for t in [-1,1]:
				plate(p+Vector3(t,1.8,.26),Vector3(.34,1.19,.03),CLAY,.01,Vector3(0,0,-.44))
		for i in 14:
			var p := Vector3(rng.randf_range(-42,42),0,-rng.randf_range(53,66))
			mesa(p,rng.randf_range(2,7),rng.randf_range(2,6))
