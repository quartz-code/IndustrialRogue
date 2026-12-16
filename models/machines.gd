extends "res://models/mesh_builder.gd"

const RUBBER := Color("242627")
const DARK := Color("333a39")
const IRON := Color("57625f")
const EDGE := Color("a09e87")
const PAINT := Color("db8728")
const TRIM := Color("f5cc7e")
const BONE := Color("e4debf")
const RUST := Color("9b4524")
const VERMILION := Color("c64326")
const GLASS := Color("244348")
const COPPER := Color("af6339")

func wheel(pos: Vector3,s: float) -> void:
	var side := Vector3.RIGHT*s
	rod(pos-side*.26,pos+side*.26,.505,RUBBER,24)
	for i in 22:
		var angle := TAU*i/22
		var radial := Vector3(0,cos(angle),sin(angle))
		for t in [-1,1]:
			plate(pos+radial*.524+Vector3.RIGHT*.138*t,Vector3(.286,.085,.12),DARK,.014,Vector3(angle,0,0))
	for i in 5:
		var radii := [.466,.358,.3,.232,.119]
		rod(pos+side*(.252+i*.018),pos+side*(.272+i*.018),radii[i],[DARK,RUBBER,PAINT,IRON,PAINT][i],18)
	for i in 8:
		var center := pos+side*.325+Vector3(0,cos(i*PI/4),sin(i*PI/4))*.173
		rod(center,center+side*.024,.026,BONE,6)

func rover() -> void:
	plate(Vector3(0,.61,0),Vector3(1.82,.53,3.54),DARK,.11)
	plate(Vector3(0,.93,0),Vector3(1.96,.28,3.42),PAINT,.09)
	plate(Vector3(0,1.06,1.02),Vector3(1.86,.13,1.38),IRON)
	plate(Vector3(0,1.39,-.5),Vector3(1.87,.58,1.65),PAINT,.1)
	plate(Vector3(0,1.78,-.52),Vector3(1.77,.67,1.52),DARK,.14)
	plate(Vector3(0,1.81,-.52),Vector3(1.795,.49,1.55),GLASS,.09)
	plate(Vector3(0,2.1,-.52),Vector3(1.96,.145,1.74),PAINT,.055)
	plate(Vector3(0,2.19,-.55),Vector3(1.37,.06,1.27),TRIM)
	plate(Vector3(0,1.83,.26),Vector3(.065,.55,.062),DARK)
	plate(Vector3(0,.48,1.806),Vector3(1.95,.21,.19),IRON,.045)
	plate(Vector3(0,.72,1.78),Vector3(1.45,.34,.1),PAINT)
	plate(Vector3(0,.72,1.842),Vector3(.62,.235,.04),DARK)
	for j in 9:
		plate(Vector3(0,1.308+j*.027,.34),Vector3(1.36,.018,.062),DARK,.006)
	for s: float in [-1.0,1.0]:
		for z in [-1.15,1.1]:
			wheel(Vector3(1.09*s,.565,z),s)
			plate(Vector3(1.11*s,1.17,z),Vector3(.61,.125,1.025),PAINT)
			for t in [-1,1]:
				plate(Vector3(1.11*s,1.065,z+.648*t),Vector3(.605,.12,.38),PAINT,.025,Vector3(.615*t,0,0))
			plate(Vector3(1.13*s,1.245,z),Vector3(.33,.04,.7),TRIM)
		plate(Vector3(1.06*s,.8,-.04),Vector3(.44,.55,.86),IRON,.06)
		for j in 4:
			plate(Vector3(1.293*s,.8,-.35+j*.21),Vector3(.044,.43,.09),DARK)
		for z in [-1.22,.19]:
			rod(Vector3(.93*s,1.27,z+.055),Vector3(.85*s,2.08,z),.063,PAINT)
		rod(Vector3(1.02*s,.92,.44),Vector3(1.02*s,2.24,.44),.085,DARK)
		rod(Vector3(1.02*s,1.41,.44),Vector3(1.02*s,2.04,.44),.114,IRON)
		for j in 7:
			rod(Vector3(1.02*s,1.44+j*.09,.44),Vector3(1.02*s,1.46+j*.09,.44),.117,DARK)
		rod(Vector3(1.02*s,2.21,.44),Vector3(1.02*s,2.33,.59),.087,EDGE)
		rod(Vector3(.88*s,1.84,-1),Vector3(1.22*s,1.84,-1),.027,IRON)
		plate(Vector3(1.22*s,1.87,-1),Vector3(.2,.34,.1),DARK)
		plate(Vector3(.78*s,.76,1.781),Vector3(.34,.32,.195),RUBBER)
		for j in 2:
			var x_lamp := Vector3(s*(.708+j*.146),.78,1.87)
			rod(x_lamp,x_lamp+Vector3.BACK*.045,.066,VERMILION if not j else TRIM,12)
		for j in 4:
			plate(Vector3((.39+j*.144)*s,.48,1.91),Vector3(.07,.165,.014),TRIM,.004,Vector3(0,0,-.43*s))
		plate(Vector3(.5*s,1.143,1.1),Vector3(.858,.113,.84),DARK)
		plate(Vector3(.5*s,1.21,1.1),Vector3(.647,.04,.64),EDGE)
		for x in [-1,1]:
			for z in [-1,1]:
				var bolt := Vector3(.5*s+x*.346,1.197,1.1+z*.324)
				rod(bolt,bolt+Vector3.UP*.037,.047,TRIM,6)
	rod(Vector3(.71,2.15,-.43),Vector3(.71,2.75,-.4),.016,DARK)
	rod(Vector3(-.61,2.16,-.42),Vector3(-.61,2.22,-.42),.125,DARK)
	rod(Vector3(-.61,2.22,-.42),Vector3(-.61,2.37,-.42),.101,VERMILION,12,.079)

func module(id: int) -> void:
	plate(Vector3.ZERO,Vector3(.735,.306,.7),DARK)
	plate(Vector3(0,.085,0),Vector3(.77,.18,.72),[PAINT,RUST,IRON][id])
	for s: float in [-1,1]:
		plate(Vector3(s*.242,-.084,.34),Vector3(.145,.149,.08),EDGE)
		for j in 3:
			plate(Vector3(.382*s,.092,.146*j-.168),Vector3(.043,.13,.048),RUBBER)
	match id:
		0:
			for i in 5:
				var pos := Vector3(0,.384,i*.147-.33)
				rod(pos,pos+Vector3.BACK*.15,[.263,.29,.324,.297,.266][i],[IRON,PAINT,DARK,PAINT,RUBBER][i],20)
			for i in 10:
				var a := TAU*i/10
				plate(Vector3(.151*cos(a),.384+.151*sin(a),.424),Vector3(.193,.047,.046),EDGE,.009,Vector3(0,0,a+.28))
			rod(Vector3(0,.384,.395),Vector3(0,.384,.505),.087,PAINT,12,.049)
		1:
			for s: float in [-1,1]:
				var p := Vector3(.218*s,.17,0)
				rod(p,p+Vector3.UP*.56,.142,IRON)
				for i in 7:
					rod(p+Vector3.UP*i*.055,p+Vector3.UP*(.042+i*.055),.169,COPPER,14)
				plate(p+Vector3.UP*.485,Vector3(.314,.186,.39),VERMILION)
				plate(p+Vector3.UP*.598,Vector3(.305,.065,.37),BONE)
		2:
			for i in 6:
				rod(Vector3(0,.17+i*.077,0),Vector3(0,.248+i*.077,0),.362-i*.019,IRON if i%2 else BONE,12)
			rod(Vector3(0,.62,0),Vector3(0,.748,0),.288,PAINT,12,.142)
			for s: float in [-1,1]:
				rod(Vector3(.31*s,.16,.17),Vector3(.184*s,.67,.17),.042,DARK)

func robot(heavy: bool) -> void:
	if heavy:
		plate(Vector3(0,.76,0),Vector3(1.67,.88,1.76),IRON,.19)
		plate(Vector3(0,1.23,-.13),Vector3(1.64,.682,1.5),VERMILION,.157)
		plate(Vector3(0,1.56,-.1),Vector3(1.3,.16,1.14),BONE)
		plate(Vector3(0,1.16,.63),Vector3(1.26,.34,.16),RUBBER)
		for i in 7:
			plate(Vector3((i-3)*.153,1.16,.724),Vector3(.089,.165,.033),TRIM)
		for s: float in [-1,1]:
			plate(Vector3(s*.893,.493,0),Vector3(.541,.954,1.984),RUBBER,.18)
			for i in 6:
				plate(Vector3(s*.893,.26+i*.102,.996),Vector3(.49,.046,.054),IRON,.009)
			plate(Vector3(s*.91,1.07,0),Vector3(.66,.283,2.081),RUST,.081)
			rod(Vector3(s*.58,1.4,-.54),Vector3(s*.58,1.94,-.54),.109,DARK)
			plate(Vector3(s*.59,.516,1.01),Vector3(1.079,.795,.125),PAINT,.056,Vector3(.24,-s*.16,0))
			for j in 3:
				plate(Vector3(s*(.33+j*.24),.536,1.095),Vector3(.096,.55,.04),DARK,.014,Vector3(.24,-s*.16,.41*s))
	else:
		rod(Vector3(0,.71,0),Vector3(0,1.42,0),.371,IRON,10,.604)
		rod(Vector3(0,1.38,0),Vector3(0,1.684,0),.63,VERMILION,12,.387)
		rod(Vector3(0,1.12,.32),Vector3(0,1.12,.674),.354,RUBBER,16,.246)
		rod(Vector3(0,1.12,.674),Vector3(0,1.12,.725),.178,TRIM,12)
		for s: float in [-1,1]:
			rod(Vector3(.32*s,1.14,0),Vector3(.846*s,1.41,0),.087,DARK)
			var p := Vector3(.815*s,1.37,0)
			rod(p-Vector3.UP*.44,p+Vector3.UP*.096,.162,RUST,10,.311)
			rod(p+Vector3.UP*.09,p+Vector3.UP*.17,.326,BONE)
			rod(p+Vector3.UP*.17,p+Vector3.UP*.22,.276,RUBBER)
			plate(p+Vector3(.049*s,.209,0),Vector3(.764,.04,.071),IRON)
			plate(Vector3(.42*s,.77,0),Vector3(.125,.693,.414),VERMILION,.038,Vector3(0,0,.4*s))

func dash() -> void:
	plate(Vector3(0,-.55,-.77),Vector3(2,.42,.35),DARK,.057)
	plate(Vector3(0,-.411,-.737),Vector3(1.95,.104,.163),PAINT,.019)
	plate(Vector3(0,-.32,-1),Vector3(1.41,.044,.481),PAINT,.02)
	for s: float in [-1,1]:
		plate(Vector3(.225*s,-.297,-1),Vector3(.1,.004,.427),BONE,.001)
		for j in 5:
			plate(Vector3(.462*s,-.293,-.913-j*.047),Vector3(.167,.024,.021),DARK,.005)
		for j in 3:
			var cap := Vector3((.619+j*.081)*s,-.341,-.638)
			rod(cap,cap+Vector3.BACK*.027,.014,EDGE,6)
		plate(Vector3(.641*s,-.282,-.996),Vector3(.099,.106,.424),RUST,.032)
		plate(Vector3(.866*s,.036,-.696),Vector3(.118,1.58,.114),DARK,.032,Vector3(0,0,.19*s))
		plate(Vector3(.822*s,.036,-.717),Vector3(.065,1.57,.097),PAINT,.02,Vector3(0,0,.19*s))
		for j in 6:
			var p := Vector3((.804+.021*j)*s,.341-.111*j,-.627)
			rod(p,p+Vector3.BACK*.015,.016,IRON,6)
		for j in 7:
			plate(Vector3((.347+.031*j)*s,-.423,-.583),Vector3(.019,.085,.025),RUBBER,.004)
		for j in 3:
			var p := Vector3((.278+j*.032)*s,-.392,-.628)
			rod(p,p+Vector3.BACK*.027,.013,TRIM if j<2 else VERMILION)
	for i in 3:
		var p := Vector3((i-1)*.178,-.374 if i!=1 else -.356,-.592)
		var r := .103 if i==1 else .068
		rod(p-Vector3.BACK*.12,p,r*1.14,RUBBER,32)
		rod(p,p+Vector3.BACK*.012,r*1.025,EDGE,32)
		rod(p,p+Vector3.BACK*.014,r*.926,BONE if i==1 else DARK,32)
		rod(p,p+Vector3.BACK*.024,.012,RUST,12)
		for j in 25:
			var a := lerpf(-2.2,2.2,j/24.0)
			var col := VERMILION if j>20 else (DARK if i==1 else BONE)
			plate(p+Vector3(sin(a)*r*.77,cos(a)*r*.77,.016),Vector3(.003,.018 if j%3==0 else .008,.002),col,.00035,Vector3(0,0,-a))

func workshop() -> void:
	for i in 3:
		var z := 2.0-i*2.0
		plate(Vector3(-4.38,.994,z),Vector3(1.39,.084,1.965),WOOD_COLOR)
		for j in 4:
			plate(Vector3(-3.696,.184+j*.224,z),Vector3(.08,.207,1.935),RUST)
			plate(Vector3(-3.628,.22+j*.224,z),Vector3(.07,.058,.761),EDGE,.014)
		for s in [-1,1]:
			plate(Vector3(-4.948,1.723,z+.957*s),Vector3(.25,3.32,.081),DARK)
		for k in 8:
			plate(Vector3(-4.99,1.14+k*.123,z),Vector3(.067,.041,1.88),IRON,.008)
	plate(Vector3(-4.92,2.86,0),Vector3(.19,.62,5.87),RUST)
	for s: float in [-1,1]:
		for i in 16:
			plate(Vector3(s*(3.46+i*.34),2.69,-8.66),Vector3(.281,5.36,.1),IRON,.042)
		for j in 7:
			var pos := Vector3(s*3,.343+j*.631,-8.35)
			plate(pos,Vector3(.342,.249,.174),RUBBER,.012,Vector3(0,0,s*.422))
		for i in 3:
			rod(Vector3(s*8.01,2.96+i*.273,8.75),Vector3(s*8.01,2.96+i*.273,-8.75),.101,COPPER)
			rod(Vector3(s*(5.68+i*.287),5.0,8.75),Vector3(s*(5.68+i*.287),5.0,-8.75),.095,RUST)
		for z in [-6,-2,2,6]:
			rod(Vector3(s*8.32,2.87,z),Vector3(s*6.14,5.45,z),.114,IRON,6)
			var loc := Vector3(3.42*s,4.52,z)
			rod(loc,loc+Vector3.UP*1.43,.031,RUBBER)
			rod(loc,loc+Vector3.UP*.352,.512,DARK,14,.123)
			rod(loc,loc-Vector3.UP*.028,.449,BONE,16)
		for j in 3:
			var pos := Vector3((4.36+j*1.221)*s,0,-7.97)
			rod(pos,pos+Vector3.UP*1.46,.545,RUST if j!=1 else IRON,18)
			for k in 4:
				rod(pos+Vector3.UP*(.047+k*.449),pos+Vector3.UP*(.107+k*.449),.577,DARK,18)
	for i in 6:
		plate(Vector3(4.5,.143+i*.126,1.659),Vector3(1.14,.056,.061),DARK)
	for s in [-1,1]:
		plate(Vector3(4.5+.597*s,1.394,1.738),Vector3(.091,.851,.086),EDGE)
	plate(Vector3(4.5,1.951,1),Vector3(1.6,.126,1.56),RUST)

const WOOD_COLOR := Color("9b734d")

func supply(id: int) -> void:
	var color: Color = [VERMILION,PAINT,Color("48765e"),IRON][id]
	plate(Vector3(0,.39,0),Vector3(1.34,.73,.92),color,.077)
	plate(Vector3(0,.797,0),Vector3(1.36,.137,.95),BONE,.036)
	for s in [-1,1]:
		plate(Vector3(.46*s,.46,0),Vector3(.126,.882,.978),DARK)
		plate(Vector3(.46*s,.65,.496),Vector3(.138,.18,.041),EDGE)
		plate(Vector3(0,.394,.47*s),Vector3(.44,.108,.043),BONE)
		if id==0:
			plate(Vector3(0,.394,.47*s),Vector3(.108,.44,.049),BONE)
		else:
			for i in id:
				plate(Vector3(0,.488+.099*i,.47*s),Vector3(.373-.077*i,.061,.043),BONE)
	rod(Vector3(-.564,0,0),Vector3(-.564,2.597,0),.029,DARK)
	plate(Vector3(-.265,2.33,0),Vector3(.636,.412,.035),color,.012)
	plate(Vector3(-.087,2.33,0),Vector3(.061,.411,.04),BONE,.005)

func cog() -> void:
	rod(Vector3(0,0,-.078),Vector3(0,0,.078),.221,PAINT,12)
	for i in 8:
		var a := i*PI/4
		plate(Vector3(sin(a),cos(a),0)*.226,Vector3(.088,.125,.129),TRIM,.012,Vector3(0,0,-a))
	rod(Vector3(0,0,-.081),Vector3(0,0,.081),.114,DARK,6)
