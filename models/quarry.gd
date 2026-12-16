extends "res://models/mesh_builder.gd"

const CLAY := Color("bd603b")
const SAND := Color("d18a59")
const STEEL := Color("504943")
const WOOD := Color("9c653b")
const IVORY := Color("ebe1bd")
const AMBER := Color("ea982d")
const RUST := Color("b84926")
const DARK := Color("303640")
const BLUE := Color("4a7077")
var rng := RandomNumberGenerator.new()

func mesa(pos: Vector3,r: float,h: float) -> void:
	var base := PackedVector3Array()
	var n := 13 if r>8 else 7
	for j in n:
		var theta := TAU*j/n
		base.append(Vector3(cos(theta),0,sin(theta))*r*rng.randf_range(.74,1.16))
	var tilt := Vector3(rng.randf_range(-.23,.23),0,rng.randf_range(-.19,.19))*r
	var last := PackedVector3Array()
	var radii := [1.32,1.04,.89,.87,.83,.8,.78,.72,.69,.65]
	var heights := [-.1,.19,.35,.55,.57,.64,.65,.945,.98,1.]
	var bands := [CLAY,SAND,CLAY,Color("a64d32"),SAND,CLAY,WOOD,CLAY,SAND,Color("e9ac74")]
	for k in heights.size():
		var ring := PackedVector3Array()
		for j in n:
			ring.append(pos+base[j]*float(radii[k])+tilt*float(heights[k])+Vector3.UP*(h*float(heights[k])+sin(j*3.4)*minf(.86,h*.07)))
		for j in n:
			if k:
				quad(last[j-1],ring[j-1],ring[j],last[j],bands[k])
			if k==heights.size()-1:
				face(pos+tilt+Vector3.UP*h,ring[j],ring[j-1],SAND)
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
		match j:
			0:
				tower(Vector3(-22,0,-54))
				gantry()
			1: tank_farm()
			2: power_plant()
			3: freight_yard()
		billboard(j)
		for i in range(-39,44,12):
			var p := Vector3(i,0,-49)
			rod(p,p+Vector3.UP*8,.123,WOOD,8)
			plate(p+Vector3.UP*7.6,Vector3(2,.17,.22),STEEL)
			for t in [-1,1]:
				if i>=33: continue
				for k in 6:
					var v := p+Vector3(.34*t,7.8,0)
					rod(v+Vector3(k*2,.08*k*(k-6),0),v+Vector3((k+1)*2,.08*(k+1)*(k-5),0),.035,STEEL,5)
		for i in 24:
			var p := Vector3(-43.125+3.75*i,0,-45)
			plate(p+Vector3.UP*.65,Vector3(3.71,1.3,1.1),Color("ae9474"),.12)
			plate(p+Vector3.UP*1.78,Vector3(3.71,1.42,.51),Color("cdb895"),.084)
			for t in [-1,1]:
				plate(p+Vector3(t,1.8,.26),Vector3(.34,1.19,.03),CLAY,.01,Vector3(0,0,-.44))
		for i in 14:
			var p := Vector3(rng.randf_range(-42,42),0,-rng.randf_range(64,72))
			mesa(p,rng.randf_range(2,7),rng.randf_range(2,6))

# Все сооружения находятся за внутренней гранью бетонного отбойника.
func billboard(sector: int) -> void:
	var color: Color = [RUST,BLUE,DARK,AMBER][sector]
	for s in [-1,1]:
		var x: float = 36.0*s
		plate(Vector3(x,5.75,-46.1),Vector3(3.92,8.2,.19),DARK)
		plate(Vector3(x,6,-45.97),Vector3(3.68,7.44,.125),color)
		for j in 2:
			var y := 8.44-j*.79
			plate(Vector3(x,y,-45.86),Vector3(3.03,.453,.11),IVORY,.02,Vector3(0,0,.33))
		for t in [-1,1]:
			rod(Vector3(x+1.92*t,0,-46.17),Vector3(x+1.92*t,10.3,-46.17),.083,STEEL,6)

func gantry() -> void:
	# Северный сектор, оранжевый кран с грейфером.
	var center := Vector3(18,0,-57)
	for s in [-1,1]:
		for t in [-1,1]:
			var foot := center+Vector3(3*s,0,3*t)
			rod(foot,center+Vector3(.96*s,15,.96*t),.41,DARK,6)
		for i in 5:
			var w := 2.93-.393*i
			var foot := center+Vector3(w*s,3*i,w)
			rod(foot,center+Vector3((.393-w)*s,3*i+3,w-.393),.15,AMBER,6)
	plate(center+Vector3.UP*15,Vector3(6,1.4,5),AMBER,.21)
	plate(center+Vector3(1.43,17,1),Vector3(3.75,2.77,3.8),DARK,.3)
	plate(center+Vector3(1.43,18.48,1),Vector3(3.95,.36,3.93),AMBER)
	plate(center+Vector3(1.43,17.41,2.95),Vector3(3.27,1.2,.15),BLUE)
	for i in 2:
		var start := center+Vector3(-19,18.65+2.25*i,0)
		plate(start+Vector3.RIGHT*14,Vector3(28,.36,1.83),AMBER)
		rod(center+Vector3(0,26,0),start+Vector3.RIGHT*(23*i+2),.083,DARK,6)
	for i in 14:
		var p := center+Vector3(-19+i*2,18.65,.76)
		rod(p,p+Vector3(2,2.25,0),.18,AMBER,6)
		rod(p,p+Vector3.UP*2.25,.126,RUST,6)
	rod(center+Vector3.UP*21,center+Vector3.UP*26,.74,DARK,6,.24)
	plate(center+Vector3(7,17,0),Vector3(3.9,3.75,2.9),STEEL,.34)
	for s in [-1,1]:
		var p := center+Vector3(-15+s*.5,12,0)
		rod(p,p+Vector3.UP*6.6,.096,DARK,6)
		plate(p+Vector3(.17*s,-.82,0),Vector3(1.47,1.79,1.79),AMBER,.18,Vector3(0,0,.4*s))
		plate(p+Vector3(.18*s,-1.67,0),Vector3(1.67,.34,1.99),DARK)

func tank_farm() -> void:
	for i in 4:
		var p := Vector3(-23+i*13,0,-56)
		var h := 10.0+sin(i*1.6)*3.95
		rod(p,p+Vector3.UP*h,4.7,BLUE,20)
		rod(p+Vector3.UP*h,p+Vector3.UP*(h+1.26),4.9,STEEL,20,2.67)
		for j in 4:
			var band := p+Vector3.UP*(.88+j*h*.27)
			rod(band,band+Vector3.UP*(1.12 if j==2 else .25),4.75,IVORY if j==2 else DARK,20)
		rod(p+Vector3.UP*h,p+Vector3.UP*17,.45,STEEL,10)
	for j in 2:
		var corner := Vector3(-29,4+j*1.52,-47)
		rod(corner,corner+Vector3.RIGHT*58,.66,AMBER,10)
		for i in 10:
			var collar := corner+Vector3.RIGHT*(2+i*6)
			rod(collar,collar+Vector3.RIGHT*.372,.756,RUST,10)
	rod(Vector3(-23,17,-56),Vector3(16,17,-56),.48,DARK)

func power_plant() -> void:
	plate(Vector3(-4,5,-57),Vector3(42,10,9),STEEL,.252)
	for i in 3:
		var p := Vector3(i*8-14,10,-57)
		var h := 15.0+i*4
		for j in 8:
			var start := p+Vector3.UP*(j*h/8)
			rod(start,start+Vector3.UP*(h/8),2.1-.116*j,IVORY if j%2 else RUST,12,1.984-.116*j)
		rod(p+Vector3.UP*h,p+Vector3.UP*(h+.55),1.39,DARK,12)
	for i in 16:
		plate(Vector3(-23+i*2.56,6.45,-52.38),Vector3(2.24,2.77,.24),BLUE)
	for s in [-1,1]:
		rod(Vector3(29+s*2,0,-53),Vector3(29,20,-53),.14,DARK,6)
	for i in 6:
		rod(Vector3(29,10+1.5*i,-53),Vector3(29,11.5+1.5*i,-53),.36,IVORY if i%2 else RUST)
		for s in [-1,1]:
			plate(Vector3(29+s*1.92,10+1.34*i,-53),Vector3(4.2,.18,.18),DARK)

func freight_yard() -> void:
	for i in 6:
		for j in (2+i%3):
			var p := Vector3(-28+i*10.4,1.67+j*3.37,-54)
			var color: Color = [RUST,BLUE,AMBER,STEEL][(i*3+j)%4]
			plate(p,Vector3(10,3.28,4),color,.097)
			for k in 10:
				plate(p+Vector3(k-4.5,0,2.05),Vector3(.37,2.78,.169),color.darkened(.17))
			for s in [-1,1]:
				plate(p+Vector3(0,1.48*s,2.1),Vector3(10,.208,.21),DARK)
	# Полузасыпанная кабина старого погрузчика.
	var hull := Vector3(13,2.56,-47)
	plate(hull,Vector3(8.7,3.75,3.72),RUST,.26,Vector3(0,0,.29))
	plate(hull+Vector3(1.87,2.54,0),Vector3(3.37,2.7,3.1),DARK,.14,Vector3(0,0,.29))
	plate(hull+Vector3(1.6,3.96,0),Vector3(3.8,.33,3.5),AMBER,.102,Vector3(0,0,.29))
	rod(hull+Vector3(2.31,0,1.97),hull+Vector3(2.31,0,2.37),1.57,DARK,12)
