extends "res://models/mesh_builder.gd"
## Fixed machinery. All supports sit on the solid islands defined by Scrapyard.
const BLACK:=Color("182129")
const BEAM:=Color("374754")
const SILVER:=Color("8da1a7")
const TEAL:=Color("24777c")
const RUST:=Color("b74425")
const GOLD:=Color("f49e25")
const STRIPE:=Color("f3dfb2")

func railing(a:Vector3,b:Vector3) -> void:
	var spans:=ceili(a.distance_to(b)/2.8)
	for i in spans+1:
		var p:=a.lerp(b,float(i)/spans)
		rod(p,p+Vector3.UP,.055,BLACK,5)
	for h:float in [.48,1.]:
		rod(a+Vector3.UP*h,b+Vector3.UP*h,.045,GOLD,6)

func girder(a:Vector3,b:Vector3,h:float,spans:int) -> void:
	for d:float in [0.,h]:
		rod(a+Vector3.UP*d,b+Vector3.UP*d,.17,BLACK,6)
	for i in spans:
		var p:=a.lerp(b,float(i)/spans)
		var q:=a.lerp(b,float(i+1)/spans)
		rod(p,p+Vector3.UP*h,.095,BEAM,6)
		rod(p+Vector3.UP*h*(i%2),q+Vector3.UP*h*((i+1)%2),.12,GOLD,6)

func building(p:Vector3,width:float,tone:Color) -> void:
	plate(p,Vector3(width,2.54,3.8),tone,.17)
	plate(p+Vector3.UP*1.35,Vector3(width+.49,.28,4.27),BLACK,.08)
	plate(p+Vector3.DOWN*1.37,Vector3(width+.88,.37,4.6),BEAM,.06)
	for side:float in [-1,1]:
		var sill:=p+Vector3(0,.27,side*1.91)
		plate(sill,Vector3(width-.44,1.16,.11),BLACK)
		for j in 5:
			plate(sill+Vector3((j-2)*(width-.61)/5.,.04,side*.08),Vector3((width-.92)/5.,.9,.09),Color("5794a2"))
		plate(p+Vector3(side*width*.5,.07,0),Vector3(.14,1.1,3.1),BLACK)
		for j in 6:
			plate(p+Vector3(side*(width*.5+.09),.494-j*.16,0),Vector3(.15,.071,2.94),SILVER,.012,Vector3(.0,0,.24))
	for dx:float in [0.,1.3]:
		rod(p+Vector3(dx,1.41,0),p+Vector3(dx,3.4+dx,0),.046,BLACK,6)

func mill() -> void:
	# Two rival silhouettes on the main straight: a breaker flywheel and a glazed control cabin.
	for x:float in [-13.,15.]:
		for side:float in [-1.,1.]:
			var foot:=Vector3(x+side*2.6,-.95,-5)
			plate(foot+Vector3.UP*5.15,Vector3(.92,10.6,2.),BEAM,.11)
			plate(foot+Vector3(0,6.6,1.),Vector3(.62,6.65,.24),GOLD if x<0 else TEAL)
			rod(foot+Vector3.UP*3.1,foot+Vector3(-side*4.8,9.43,0),.23,BLACK,6)
			rod(foot+Vector3.UP*5.8,foot+Vector3(-signf(x)*3.2,9.43,0),.24,GOLD,6)
		plate(Vector3(x,8.48,-5),Vector3(7.5,.51,3.55),BLACK,.1)
	for z:float in [-6.25,-3.75]:
		girder(Vector3(-16.4,8.97,z),Vector3(18.4,8.97,z),1.85,18)
		railing(Vector3(-16.4,11,z),Vector3(18.4,11,z))
	plate(Vector3(1,10.97,-5),Vector3(35,.22,2.85),BEAM)
	plate(Vector3(1,8.89,-5),Vector3(35,.22,2.85),GOLD)
	# Suspended electromagnet and its cable drum leave the centre sight line open.
	plate(Vector3(-4.75,8.8,-5),Vector3(3.2,.83,3.4),RUST,.16)
	rod(Vector3(-4.75,9.45,-5),Vector3(-4.75,9.45,-3.19),.66,SILVER,16)
	for side:float in [-1,1]:
		rod(Vector3(-4.75+side*.62,8.6,-5),Vector3(-4.75+side*.36,6.81,-5),.061,BLACK,6)
	rod(Vector3(-4.75,6.2,-5),Vector3(-4.75,6.99,-5),1.21,GOLD,16,.55)
	rod(Vector3(-4.75,6.,-5),Vector3(-4.75,6.24,-5),1.27,BLACK,16)
	plate(Vector3(1,10.11,-3.47),Vector3(8.76,2.27,.23),BLACK,.10)
	plate(Vector3(1,11.23,-3.28),Vector3(8.76,.13,.22),GOLD)
	# Press housing with a bolted reduction wheel and toothed rim.
	plate(Vector3(-13,4.2,-.92),Vector3(6.52,4.84,5.63),RUST,.39)
	plate(Vector3(-13,6.7,-.92),Vector3(6.9,.42,5.74),BLACK,.08)
	for x:float in [-15.95,-10.05]:
		plate(Vector3(x,3.36,2.15),Vector3(.6,6.46,.79),GOLD,.08)
		for i in 4:
			plate(Vector3(x,1.04+i*.62,2.57),Vector3(.56,.28,.09),BLACK,.025,Vector3(0,0,.33))
	var hub:=Vector3(-13,4.32,2.04)
	rod(hub-Vector3.BACK*.3,hub+Vector3.BACK*.45,2.17,BLACK,28)
	rod(hub+Vector3.BACK*.47,hub+Vector3.BACK*.63,1.92,GOLD,28)
	rod(hub+Vector3.BACK*.64,hub+Vector3.BACK*.7,1.62,BEAM,28)
	for i in 16:
		var angle:=i*TAU/16.
		var dir:=Vector3(cos(angle),sin(angle),0)
		plate(hub+dir*2.23+Vector3.BACK*.18,Vector3(.42,.49,.5),BEAM,.052,Vector3(0,0,angle))
		if i%2==0:
			plate(hub+dir*1.09+Vector3.BACK*.76,Vector3(1.22,.29,.15),GOLD,.031,Vector3(0,0,angle))
	rod(hub+Vector3.BACK*.65,hub+Vector3.BACK*1.02,.68,GOLD,10)
	rod(hub+Vector3.BACK*1.02,hub+Vector3.BACK*1.15,.42,BLACK,8)
	railing(Vector3(-16.,6.9,1.7),Vector3(-10.,6.9,1.7))
	for side:float in [-1,1]:
		for k in 6:
			plate(Vector3(-13+side*3.26,3.8+.41*k,-.88),Vector3(.33,.19,4.27),BEAM,.045)
	for x:float in [-14.45,-11.55]:
		rod(Vector3(x,6.87,0),Vector3(x,7.88,0),1.19,BEAM,10,.93)
		rod(Vector3(x,7.88,0),Vector3(x,8.05,0),1.03,SILVER,10)
		rod(Vector3(x,8.05,0),Vector3(x,8.13,0),.87,BLACK,10)
	building(Vector3(15,6.58,-5.58),5.41,TEAL)
	for x:float in [13.45,16.55]:
		var p:=Vector3(x,3.36,-5.)
		rod(p-Vector3.UP*3.,p+Vector3.UP*1.92,1.36,TEAL,14)
		rod(p+Vector3.UP*1.12,p+Vector3.UP*1.65,1.38,STRIPE,14)
		for h:float in [-1.4,.15,1.67]:
			rod(p+Vector3.UP*h,p+Vector3.UP*(h+.16),1.42,BLACK,14)
	railing(Vector3(12,5.4,-3.25),Vector3(18,5.4,-3.25))

func refinery() -> void:
	# The pipe rack crosses the salt flats between the two tank farms.
	for z:float in [-16,15]:
		for x:float in [-54,-49]:
			plate(Vector3(x,2.65,z),Vector3(.63,9.16,.87),BEAM,.08)
			plate(Vector3(x,3.55,z),Vector3(.69,1.17,.92),TEAL)
		plate(Vector3(-51.5,6.38,z),Vector3(6.1,.55,2.),BLACK)
	for x:float in [-53.,-50.]:
		girder(Vector3(x,6.5,-16),Vector3(x,6.5,15),1.62,13)
		var a:=Vector3(x+.64,7.12,-16)
		rod(a,a+Vector3.BACK*31,.47,TEAL,12)
		for j in 8:
			var p:=a+Vector3.BACK*(j*4.+1.47)
			rod(p,p+Vector3.BACK*.24,.54,STRIPE,12)
		for z:float in [-16,15]:
			rod(Vector3(a.x,1,z),Vector3(a.x,7.12,z),.47,TEAL,12)
			rod(Vector3(a.x,7.12,z),Vector3(a.x,7.31,z),.54,SILVER,12)
	plate(Vector3(-48.96,7.3,-.5),Vector3(.24,2.33,9.32),TEAL,.08)
	plate(Vector3(-48.83,6.16,-.5),Vector3(.14,.14,9.32),STRIPE)

func breakers(p:Vector3,width:float,tone:Color) -> void:
	# Banded coils resting on steel cradles.
	plate(p+Vector3.UP*.2,Vector3(width,1.34,4.8),BLACK,.16)
	for i in 3:
		var c:=p+Vector3(width*(i-1)*.321,1.43,0)
		var r:=width*.14
		rod(c-Vector3.BACK*2.,c+Vector3.BACK*2.,r,tone,16)
		for s:float in [-1,1]:
			var face_pos:=c+Vector3.BACK*2.02*s
			rod(face_pos,face_pos+Vector3.BACK*.07*s,r,BEAM,16)
			rod(face_pos+Vector3.BACK*.08*s,face_pos+Vector3.BACK*.11*s,r*.53,BLACK,16)
			rod(face_pos+Vector3.BACK*.13*s,face_pos+Vector3.BACK*.17*s,r*.29,SILVER,8)
			var band:=c+Vector3.BACK*1.54*s
			rod(band,band+Vector3.BACK*.19*s,r+.06,GOLD,16)

func floodlights(p:Vector3) -> void:
	var top:=p+Vector3.UP*8.6
	rod(p,top,.18,BLACK,8,.094)
	plate(top,Vector3(3.25,1.27,.43),BEAM)
	for x in 4:
		for y in 2:
			plate(top+Vector3((x-1.5)*.8,(y-.5)*.62,.24),Vector3(.68,.49,.11),Color("fff0be"),.05)

func turbine(p:Vector3) -> void:
	# Cooling fans facing inwards on the two service towers.
	plate(p+Vector3.UP*1.95,Vector3(1.,4.1,1.26),BEAM,.17)
	var c:=p+Vector3.UP*4.44
	rod(c+Vector3.RIGHT*.5,c+Vector3.LEFT*.6,2.77,TEAL,24)
	rod(c+Vector3.LEFT*.59,c+Vector3.LEFT*.74,2.81,STRIPE,24)
	rod(c+Vector3.LEFT*.75,c+Vector3.LEFT*.8,2.5,BLACK,24)

func fan_blades() -> void:
	var c:=Vector3.ZERO
	for i in 9:
		var theta:=TAU*i/9.
		var dir:=Vector3(0,cos(theta),sin(theta))
		plate(c+dir*1.46+Vector3.LEFT*.91,Vector3(.17,1.83,.5),SILVER,.06,Vector3(theta+.19,.34,0))
	rod(c+Vector3.LEFT*.66,c+Vector3.LEFT*1.35,.76,GOLD,12,.54)
	rod(c+Vector3.LEFT*1.35,c+Vector3.LEFT*1.4,.29,BEAM,10)

func bunker(p:Vector3,tone:Color) -> void:
	plate(p+Vector3.UP*.66,Vector3(7.7,2.33,5.64),BEAM,.14)
	for i in 2:
		var center:=p+Vector3(0,2.23+i*1.35,0)
		plate(center,Vector3(7.55,1.26,5.31),tone,.12)
		for s:float in [-1,1]:
			for j in 8:
				plate(center+Vector3((j-3.5)*.89,0,s*2.7),Vector3(.21,1.16,.11),tone.darkened(.24))
			plate(center+Vector3(s*3.79,0,0),Vector3(.12,.75,3.8),BLACK)
			plate(center+Vector3(0,-.55,s*2.74),Vector3(7.62,.13,.17),BLACK)
	plate(p+Vector3.UP*4.46,Vector3(7.84,.24,5.5),BLACK)

func bumpers(b:Vector4,y:float) -> void:
	# Return stripes on the two ends of each island face approaching traffic.
	for side:float in [-1,1]:
		var start:=Vector3(b.x,y+.49,b.y+side*b.w*.5)
		plate(start,Vector3(b.z,.84,.16),BLACK,.05)
		for edge:float in [-1,1]:
			for i in 3:
				var p:=start+Vector3(edge*(b.z*.5-.51-i*.69),0,.13*side)
				plate(p,Vector3(.34,.75,.084),GOLD,.021,Vector3(0,0,-.43*edge))
		plate(start+Vector3(0,0,side*.13),Vector3(b.z*.21,.19,.09),STRIPE)

func sorting_hall() -> void:
	# South-facing wall at the foot of the furnace stacks, behind the perimeter.
	plate(Vector3(0,4.7,66.1),Vector3(31.,10.,4.7),BEAM,.36)
	plate(Vector3(0,9.69,66.1),Vector3(32.4,.51,5.63),BLACK,.11)
	plate(Vector3(0,8.06,63.47),Vector3(29.,2.8,.72),RUST,.13)
	for side:float in [-1,1]:
		for i in 3:
			plate(Vector3(side*(9.7+i*1.35),8.09,63.04),Vector3(.68,2.52,.23),STRIPE,.03,Vector3(0,0,.4))
		plate(Vector3(side*14.77,5.31,63.76),Vector3(1.,9.85,1.45),GOLD)
		for j in 5:
			plate(Vector3(side*(2.85+j*2.35),4.99,63.58),Vector3(2.07,1.5,.51),Color("7d9bb2"))
	railing(Vector3(-15.,9.89,63.55),Vector3(15.,9.89,63.55))
