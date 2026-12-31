extends "res://models/mesh_builder.gd"
## Fabricated steel around the central turntable and two independently aimed guns.
const INK := Color("0d1320")
const RIM := Color("192538")
const NAVY := Color("283a55")
const BLUE := Color("476183")
const LIGHT := Color("829db3")
const EDGE := Color("c2d8e6")
const JADE := Color("49baa8")
const SIDES := [-1.,1.]

func ring(at: Vector3, r: float, width: float, depth: float, color: Color, n := 12) -> void:
	for i in n:
		var a := TAU*i/n
		plate(at+Vector3(sin(a),cos(a),0)*r,Vector3(2.*r*tan(PI/n)*1.01,width,depth),color,minf(.085,width*.25),Vector3(0,0,-a))

func rivet(at: Vector3, r := .105) -> void:
	rod(at,at+Vector3.BACK*.06,r*1.35,INK,8)
	rod(at,at+Vector3.BACK*.095,r,LIGHT,6)

func hose(a: Vector3,mid: Vector3,b: Vector3,size: float) -> void:
	var p := a
	for i in 16:
		var t := (i+1)/16.
		var q := a.lerp(mid,t).lerp(mid.lerp(b,t),t)
		rod(p,q+(q-p)*.08,size,INK,10)
		if i%3==0: rod(p,p.lerp(q,.35),size*1.15,BLUE,10)
		p = q

func chassis() -> ArrayMesh:
	plate(Vector3(0,-.46,-1.34),Vector3(11.9,5.25,10.15),INK,1.56)
	plate(Vector3(0,.69,-1.66),Vector3(11.42,4.62,9.73),NAVY,1.44)
	plate(Vector3(0,-1.86,.52),Vector3(10.3,1.24,9.6),RIM,.51)
	plate(Vector3(0,-2.61,.12),Vector3(7.84,1.76,8.36),NAVY,.72)
	for i in 7: plate(Vector3(0,-3.49,2.9-i*.91),Vector3(4.14,.16,.29),INK)
	# Chisel-shaped apron in front of the turret bearing.
	plate(Vector3(0,-1.38,4.55),Vector3(6.6,2.11,2.6),RIM,.86)
	plate(Vector3(0,-2.32,5.68),Vector3(4.24,2.68,1.47),BLUE,.58)
	plate(Vector3(0,-2.33,6.45),Vector3(3.43,2.09,.34),INK,.16)
	plate(Vector3(0,-2.33,6.62),Vector3(3.16,1.88,.18),NAVY,.08)
	plate(Vector3(0,-3.57,5.14),Vector3(3.89,.57,2.07),INK,.21)
	plate(Vector3(0,-3.56,6.19),Vector3(2.27,.14,.12),JADE)
	for s: float in SIDES:
		for t: float in SIDES: rivet(Vector3(s*1.34,-2.33+t*.69,6.71),.085)
		# Belt of overlapping plates, intake louvers, inset striping and belly skids.
		var slant := Vector3(0,0,.37*s)
		plate(Vector3(3.39*s,-1.26,4.12),Vector3(3.71,2.59,2.86),NAVY,.43,slant)
		plate(Vector3(3.42*s,-1.22,5.24),Vector3(2.26,1.44,.84),INK,.19,slant)
		for i in 5:
			plate(Vector3(s*(2.78+.32*i),-1.42+.135*i,5.69),Vector3(.158,.97,.16),BLUE,.055,Vector3(0,0,-.3*s))
		plate(Vector3(4.21*s,-2.15,3.54),Vector3(4.05,.48,2.69),BLUE,.16,slant)
		for j in 3:
			plate(Vector3(s*(4.83+.24*j),-.67,4.59),Vector3(.16,.76,.14),LIGHT,.036,Vector3(0,0,-s*.52))
		# Broad gimbal cheeks, trunnion bearing and flexible power feeds.
		plate(Vector3(s*5.63,-1.45,2.98),Vector3(3.65,2.59,4.46),RIM,.51,Vector3(.19,0,s*.14))
		plate(Vector3(s*5.73,-1.89,4.61),Vector3(3.19,1.64,1.89),BLUE,.32,Vector3(0,0,s*.31))
		for y in 4:
			plate(Vector3(s*5.65,-2.36+y*.26,5.54),Vector3(1.84,.15,.17),INK,.05,Vector3(0,0,s*.31))
		plate(Vector3(s*4.85,.54,.31),Vector3(3.7,4.17,7.56),RIM,1.)
		plate(Vector3(s*4.18,1.77,.8),Vector3(2.46,4.04,5.95),BLUE,.72,Vector3(0,0,s*.19))
		plate(Vector3(s*4.05,1.22,3.41),Vector3(1.33,2.74,.94),NAVY,.38,Vector3(0,0,s*.21))
		for y in 4:
			plate(Vector3(s*(4.16-.07*y),1.52+y*.22,3.89),Vector3(.77,.12,.17),INK,.04)
		rod(Vector3(s*4.,1.61,.81),Vector3(s*7.,1.61,.81),1.46,INK,16)
		rod(Vector3(s*5.,1.61,.81),Vector3(s*5.42,1.61,.81),1.58,LIGHT,16)
		plate(Vector3(s*4.71,2.49,-3.24),Vector3(2.75,2.99,5.18),NAVY,.64,Vector3(-.29,0,0))
		for j in 6:
			plate(Vector3(s*4.77,3.56+.16*j,-4.25+.5*j),Vector3(1.98,.37,.31),RIM,.09,Vector3(-.3,0,0))
		# Drum supports and top-mounted cable guides.
		plate(Vector3(s*3.13,4.28,-.48),Vector3(1.,5.98,5.07),RIM,.43,Vector3(.38,0,0))
		plate(Vector3(s*3.14,5.17,1.08),Vector3(1.,4.18,2.46),BLUE,.31,Vector3(.38,0,0))
		plate(Vector3(s*3.14,7.19,.46),Vector3(.99,.33,1.8),LIGHT,.12)
		for j in 2:
			hose(Vector3(s*(3.11+.32*j),5.45,.26),Vector3(s*(5.+.45*j),7.74,.19),Vector3(s*(5.32+.49*j),2.16,-1.91),.22)
		for i in 3:
			var x := s*(4.94+.54*i)
			rod(Vector3(x,.66,-4.2),Vector3(x,2.5,-6.8),.32,INK)
			rod(Vector3(x,2.4,-6.65),Vector3(x,2.63,-6.98),.38,LIGHT)
		plate(Vector3(s*5.82,-1.14,-1.4),Vector3(1.69,2.12,6.54),NAVY,.64)
		for i in 4:
			var z := 2.45-i*2.34
			rod(Vector3(s*4.4,-1.68,z),Vector3(s*6.19,-1.68,z),1.02,INK,12)
			rod(Vector3(s*6.18,-1.68,z),Vector3(s*6.55,-1.68,z),.84,BLUE,12)
	return bake()

# The sliding journal nests inside the armoured cheek when the gun is parked.
func gun_slide() -> ArrayMesh:
	rod(Vector3.FORWARD*2.85,Vector3.ZERO,1.02,INK,16)
	rod(Vector3.FORWARD*2.84,Vector3.FORWARD*2.56,1.18,RIM,16)
	rod(Vector3.FORWARD*2.51,Vector3.FORWARD*2.39,1.04,JADE,16)
	for s: float in SIDES:
		plate(Vector3(0,s*.98,-1.47),Vector3(.64,.22,2.4),LIGHT,.06)
	return bake()

func siege_gun() -> ArrayMesh:
	# Block breech, armoured recoil cylinders, eight vents on both sides.
	plate(Vector3(0,0,-.51),Vector3(3.41,3.51,5.16),RIM,.72)
	plate(Vector3(0,.37,.23),Vector3(3.68,3.26,4.48),NAVY,.61)
	plate(Vector3(0,1.86,.22),Vector3(2.67,.66,3.67),BLUE,.23)
	for i in 5: plate(Vector3(0,2.21,-.91+i*.49),Vector3(1.71,.12,.23),INK)
	rod(Vector3.BACK*1.24,Vector3.BACK*8.01,1.25,INK,12)
	for i in 10:
		var z := 2.3+.49*i
		rod(Vector3.BACK*z,Vector3.BACK*(z+.29),1.32,RIM,12)
	for s: float in SIDES:
		plate(Vector3(1.79*s,.19,.16),Vector3(.58,2.19,3.32),BLUE,.21)
		rod(Vector3(1.03*s,-1.15,.88),Vector3(1.03*s,-1.15,6.82),.31,LIGHT,10)
		rod(Vector3(1.03*s,-1.15,1.1),Vector3(1.03*s,-1.15,3.17),.45,RIM,10)
		rod(Vector3(1.03*s,-1.15,3.12),Vector3(1.03*s,-1.15,3.48),.43,JADE,10)
		plate(Vector3(1.18*s,.25,4.62),Vector3(.52,1.93,5.19),BLUE,.23)
		plate(Vector3(.97*s,1.14,4.59),Vector3(.83,.45,5.11),BLUE,.16,Vector3(0,0,.76*s))
		for j in 7:
			plate(Vector3(1.446*s,.39,2.84+j*.584),Vector3(.09,.81,.36),INK,.04,Vector3(.22,0,0))
		plate(Vector3(1.43*s,-.37,4.58),Vector3(.14,.14,4.58),RIM)
	plate(Vector3(0,1.32,4.51),Vector3(1.8,.47,5.29),NAVY,.17)
	for i in 6:
		plate(Vector3(0,1.54,3.21+i*.49),Vector3(1.27,.14,.18),LIGHT,.054)
	# Recessed red bore behind a heavy, open, octagonal brake.
	rod(Vector3.BACK*6.68,Vector3.BACK*7.3,1.59,INK,8)
	rod(Vector3.BACK*7.12,Vector3.BACK*7.54,1.68,BLUE,8)
	ring(Vector3.BACK*8.38,1.48,.89,2.33,RIM,8)
	ring(Vector3.BACK*8.61,1.91,.16,1.31,NAVY,8)
	ring(Vector3.BACK*9.49,1.53,.81,.31,BLUE,8)
	ring(Vector3.BACK*9.67,1.52,.62,.11,RIM,8)
	ring(Vector3.BACK*9.69,1.18,.105,.15,LIGHT,8)
	for i in 8:
		var a := TAU*i/8.
		rivet(Vector3(1.55*sin(a),1.55*cos(a),9.74),.082)
	return bake()

# The two heat exchangers hinge on the back of the gun carriages. Local +Y
# follows the moving blade, +Z faces the driver when the grille stands up.
func radiator(side: float) -> ArrayMesh:
	rod(Vector3.LEFT*1.35,Vector3.RIGHT*1.35,.49,INK,12)
	for s: float in SIDES:
		rod(Vector3.RIGHT*(s*1.15),Vector3.RIGHT*(s*1.53),.53,NAVY,12)
		rod(Vector3.RIGHT*(s*1.53),Vector3.RIGHT*(s*1.57),.32,LIGHT,10)
		rod(Vector3.RIGHT*(s*1.57),Vector3.RIGHT*(s*1.61),.18,INK,8)
	plate(Vector3(0,1.98,-.21),Vector3(2.42,3.98,.83),RIM,.32)
	plate(Vector3(0,2.1,.22),Vector3(1.91,3.18,.24),INK,.1)
	for s: float in SIDES:
		var rail := Vector3(s*1.07,2.04,.17)
		plate(rail,Vector3(.34,3.87,.74),BLUE,.12)
		for end in [-1,1]:
			rivet(rail+Vector3(0,end*1.55,.37),.075)
	plate(Vector3(0,3.99,.04),Vector3(2.47,.76,1.32),BLUE,.19,Vector3(0,0,.18*side))
	plate(Vector3(0,4.36,.06),Vector3(2.06,.12,.87),LIGHT,.045,Vector3(0,0,.18*side))
	for row in 5:
		plate(Vector3(0,.82+row*.57,.53),Vector3(1.83,.24,.46),NAVY,.06,Vector3(-.44,0,0))
		plate(Vector3(0,.91+row*.57,.73),Vector3(1.8,.064,.073),LIGHT,.021)
	return bake()

func radiator_glow() -> ArrayMesh:
	for row in 5:
		plate(Vector3(0,1.09+row*.57,.37),Vector3(1.7,.26,.08),JADE)
	return bake()

# Both halves have fixed dimensions. The polished rod slides inside the barrel.
func ram_barrel() -> ArrayMesh:
	rod(Vector3.ZERO,Vector3.BACK*4.38,.43,INK,12)
	rod(Vector3.BACK*.42,Vector3.BACK*3.85,.49,NAVY,12)
	for z: float in [.42,1.08,3.54,4.14]:
		rod(Vector3.BACK*z,Vector3.BACK*(z+.17),.54,LIGHT if z>4. else BLUE,12)
	rod(Vector3.BACK*3.88,Vector3.BACK*4.06,.5,JADE,12)
	for s: float in SIDES:
		plate(Vector3(.45*s,0,2.25),Vector3(.1,.24,2.27),RIM)
		rod(Vector3(s*.32,.4,.69),Vector3(s*.32,.4,3.67),.076,LIGHT,6)
	rod(Vector3.LEFT*.72,Vector3.RIGHT*.72,.58,RIM,12)
	rod(Vector3.LEFT*.78,Vector3.RIGHT*.78,.31,LIGHT,12)
	return bake()

func ram_rod() -> ArrayMesh:
	rod(Vector3.FORWARD*4.29,Vector3.ZERO,.248,EDGE,12)
	rod(Vector3.FORWARD*.65,Vector3.ZERO,.345,BLUE,10)
	rod(Vector3.LEFT*.61,Vector3.RIGHT*.61,.48,INK,12)
	rod(Vector3.LEFT*.66,Vector3.RIGHT*.66,.32,LIGHT,12)
	return bake()
