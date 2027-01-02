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

# Same opaque panel codes as tools/blender/cook.gd.
const BODY := Color(PAINT,.875)
const WING := Color(PAINT,.75)
const ACCENT := Color(TRIM,.625)

func rover() -> void:
	for s in [-1,1]:
		for i in 3:
			plate(Vector3((.41+i*.071)*s,.425,-1.993),Vector3(.039,.118,.025),TRIM,.004,Vector3(0,0,s*.32))
	plate(Vector3(0,.61,0),Vector3(1.82,.53,3.54),DARK,.11)
	plate(Vector3(0,.93,0),Vector3(1.96,.28,3.42),BODY,.09)
	plate(Vector3(0,1.06,1.02),Vector3(1.86,.13,1.38),IRON)
	for z in [-1.15,1.1]:
		rod(Vector3(-1.04,.565,z),Vector3(1.04,.565,z),.085,IRON,14)
		rod(Vector3(-.25,.565,z),Vector3(.25,.565,z),.172,RUBBER,12)
	plate(Vector3(0,.405,.26),Vector3(1.145,.215,2.25),IRON,.063)
	for n in 4:
		plate(Vector3((n-1.5)*.212,.296,.26),Vector3(.065,.049,1.61),DARK)
	plate(Vector3(0,.48,1.806),Vector3(1.95,.21,.19),IRON,.045)
	plate(Vector3(0,.72,1.78),Vector3(1.45,.34,.1),BODY)
	plate(Vector3(0,.72,1.842),Vector3(.62,.235,.04),DARK)
	for j in 9:
		plate(Vector3(0,1.308+j*.027,.34),Vector3(1.36,.018,.062),DARK,.006)
	for s: float in [-1.0,1.0]:
		for z in [-1.15,1.1]:
			plate(Vector3(1.11*s,1.214,z),Vector3(.66,.119,1.025),WING)
			for t in [-1,1]:
				plate(Vector3(1.11*s,1.106,z+.648*t),Vector3(.653,.12,.38),WING,.025,Vector3(.615*t,0,0))
				var p := Vector3(1.44*s,1.204,z+.397*t)
				rod(p,p+Vector3.RIGHT*.016*s,.026,DARK,6)
				plate(Vector3(1.45*s,1.106,z+.648*t),Vector3(.019,.069,.165),VERMILION if t>0 else TRIM,.009,Vector3(.615*t,0,0))
			plate(Vector3(1.11*s,.733,z+.795),Vector3(.572,.517,.068),RUBBER,.021,Vector3(-.127,0,0))
			plate(Vector3(1.11*s,.792,z+.823),Vector3(.562,.092,.032),IRON,.012,Vector3(-.127,0,0))
			for j in 3:
				plate(Vector3(1.441*s,1.214,z-.127+.131*j),Vector3(.012,.065,.078),RUST,.003,Vector3(.4,0,0))
			plate(Vector3(1.13*s,1.292,z),Vector3(.33,.04,.7),ACCENT)
		plate(Vector3(1.06*s,.8,-.04),Vector3(.44,.55,.86),WING,.06)
		for j in 4:
			plate(Vector3(1.293*s,.8,-.35+j*.21),Vector3(.044,.43,.09),DARK)
		# Recessed fleet tag across the side guard, clear of the arch.
		plate(Vector3(1.33*s,.803,-.04),Vector3(.034,.32,.646),RUBBER,.014)
		for edge in [-1,1]:
			plate(Vector3(1.35*s,.803,-.04+edge*.292),Vector3(.014,.25,.023),ACCENT,.005)
		for z in [-1.22,.19]:
			rod(Vector3(.93*s,1.27,z+.055),Vector3(.85*s,2.08,z),.063,BODY)
		rod(Vector3(1.02*s,.92,.44),Vector3(1.02*s,2.24,.44),.085,DARK)
		rod(Vector3(1.02*s,1.41,.44),Vector3(1.02*s,2.04,.44),.114,IRON)
		for j in 7:
			rod(Vector3(1.02*s,1.44+j*.09,.44),Vector3(1.02*s,1.46+j*.09,.44),.117,DARK)
		rod(Vector3(1.02*s,2.21,.44),Vector3(1.02*s,2.33,.59),.087,EDGE)
		plate(Vector3(1.151*s,.512,-.012),Vector3(.526,.089,.924),IRON)
		for j in 5:
			plate(Vector3(1.339*s,.56,-.334+j*.161),Vector3(.132,.022,.054),RUBBER,.007)
		plate(Vector3(.78*s,.76,1.781),Vector3(.34,.32,.195),RUBBER)
		for j in 2:
			var x_lamp := Vector3(s*(.708+j*.146),.78,1.87)
			rod(x_lamp,x_lamp+Vector3.BACK*.045,.066,VERMILION if not j else TRIM,12)
		for j in 4:
			plate(Vector3((.39+j*.144)*s,.48,1.91),Vector3(.07,.165,.014),TRIM,.004,Vector3(0,0,-.43*s))
		plate(Vector3(.5*s,1.143,1.1),Vector3(.858,.113,.84),DARK)
		plate(Vector3(.5*s,1.21,1.1),Vector3(.647,.04,.64),WING)
		for x in [-1,1]:
			for z in [-1,1]:
				var bolt := Vector3(.5*s+x*.346,1.197,1.1+z*.324)
				rod(bolt,bolt+Vector3.UP*.037,.047,TRIM,6)
	for j in 5:
		plate(Vector3((j-2)*.128,.946,1.739),Vector3(.079,.044,.032),RUBBER,.007)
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
		for z in [-.288,.265]:
			var bolt := Vector3(.316*s,.163,z)
			rod(bolt,bolt+Vector3.UP*.029,.032,BONE,6)
		rod(Vector3(.241*s,-.073,.377),Vector3(.241*s,-.073,.423),.044,COPPER,10)
	plate(Vector3(0,-.045,.361),Vector3(.241,.125,.024),RUBBER,.008)
	for code in id+1:
		plate(Vector3((code-id*.5)*.058,-.043,.375),Vector3(.035,.081,.017),TRIM,.005,Vector3(0,0,-.26))
	match id:
		0:
			for i in 5:
				var pos := Vector3(0,.384,i*.147-.33)
				rod(pos,pos+Vector3.BACK*.15,[.263,.29,.324,.297,.266][i],[IRON,PAINT,DARK,PAINT,RUBBER][i],20)
			for i in 14:
				var a := TAU*i/14
				var direction := Vector3(cos(a),sin(a),0)
				var p := Vector3(0,.384,.422)+direction*.251
				rod(p,p+Vector3.BACK*.024,.012,BONE,6)
				plate(Vector3(0,.384,.331)+direction*.267,Vector3(.038,.042,.18),IRON,.01,Vector3(0,0,a))
				plate(Vector3(.151*cos(a),.384+.151*sin(a),.424),Vector3(.159,.033,.059),EDGE if i%2 else IRON,.008,Vector3(0,0,a+.426))
			rod(Vector3(0,.384,.395),Vector3(0,.384,.505),.087,PAINT,12,.049)
		1:
			for s: float in [-1,1]:
				var p := Vector3(.218*s,.17,0)
				rod(p,p+Vector3.UP*.56,.142,IRON)
				for i in 7:
					rod(p+Vector3.UP*i*.055,p+Vector3.UP*(.042+i*.055),.169,COPPER,14)
				plate(p+Vector3.UP*.485,Vector3(.314,.186,.39),VERMILION)
				plate(p+Vector3.UP*.598,Vector3(.305,.065,.37),BONE)
				plate(p+Vector3.UP*.488+Vector3.BACK*.198,Vector3(.137,.024,.021),BONE,.006)
				if s>0:
					plate(p+Vector3.UP*.488+Vector3.BACK*.198,Vector3(.023,.126,.024),BONE,.006)
			plate(Vector3(0,.165,-.062),Vector3(.631,.174,.314),VERMILION,.045)
		2:
			for i in 6:
				rod(Vector3(0,.17+i*.077,0),Vector3(0,.248+i*.077,0),.362-i*.019,IRON if i%2 else BONE,12)
			rod(Vector3(0,.62,0),Vector3(0,.748,0),.288,PAINT,12,.142)
			for s: float in [-1,1]:
				rod(Vector3(.31*s,.16,.17),Vector3(.184*s,.67,.17),.042,DARK)
				plate(Vector3(.319*s,.367,-.013),Vector3(.087,.441,.306),IRON,.027,Vector3(0,0,.197*s))
			plate(Vector3(0,.393,.287),Vector3(.334,.367,.096),PAINT,.038)
			for k in 3:
				for s in [-1,1]:
					plate(Vector3(.057*s,.308+k*.088,.339),Vector3(.126,.04,.021),DARK,.007,Vector3(0,0,-s*.425))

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
			plate(Vector3(.42*s,.77,0),Vector3(.125,.693,.414),VERMILION,.038,Vector3(0,0,.4*s))

func dash() -> void:
	# Soft trim, stepped switch housings, heater grille and wiring inside the frame.
	for side: float in [-1,1]:
		plate(Vector3(.433*side,-.442,-.59),Vector3(.291,.187,.041),IRON,.017)
		plate(Vector3(.433*side,-.44,-.562),Vector3(.261,.16,.029),RUBBER,.012)
		for j in 6:
			plate(Vector3(.433*side,-.377-j*.014,-.543),Vector3(.237,.008,.031),IRON,.003,Vector3(.25,0,0))
		for j in 3:
			var p := Vector3((.269-.036*j)*side,-.334,-.541)
			plate(p,Vector3(.033,.063,.071),RUBBER,.008)
			plate(p+Vector3(0,.004,.036),Vector3(.024,.043,.012),TRIM if j==0 else IRON,.004,Vector3(.33,0,0))
			plate(p+Vector3(0,.006,.044),Vector3(.017,.005,.006),RUBBER,.002)
		for j in 2:
			var a := Vector3(side*(.784+j*.021),.244,-.623)
			var b := Vector3(side*(.835+j*.021),-.113,-.623)
			var c := Vector3(side*(.922+j*.021),-.332,-.618)
			rod(a,b,.011,COPPER if j else RUBBER)
			rod(b,c,.011,COPPER if j else RUBBER)
		for j in 3:
			plate(Vector3(side*(.802+.022*j),.174-j*.127,-.612),Vector3(.085,.028,.021),IRON,.005,Vector3(0,0,.165*side))
		for j in 4:
			plate(Vector3((.369+.045*j)*side,-.307,-.979),Vector3(.02,.012,.291),RUST,.004)
		plate(Vector3(.569*side,-.365,-.691),Vector3(.085,.059,.069),RUBBER,.014)
		rod(Vector3(.57*side,-.346,-.686),Vector3(.356*side,-.313,-.71),.009,DARK)
		plate(Vector3(.311*side,-.309,-.707),Vector3(.283,.014,.026),RUBBER,.005,Vector3(0,0,.13*side))

	plate(Vector3(0,-.55,-.77),Vector3(2,.42,.35),DARK,.057)
	plate(Vector3(0,-.411,-.737),Vector3(1.95,.104,.163),ACCENT,.019)
	plate(Vector3(0,-.32,-1),Vector3(1.41,.044,.481),BODY,.02)
	for s: float in [-1,1]:
		plate(Vector3(.225*s,-.297,-1),Vector3(.1,.004,.427),ACCENT,.001)
		for j in 5:
			plate(Vector3(.462*s,-.293,-.913-j*.047),Vector3(.167,.024,.021),DARK,.005)
		for j in 3:
			var cap := Vector3((.619+j*.081)*s,-.341,-.638)
			rod(cap,cap+Vector3.BACK*.027,.014,EDGE,6)
		plate(Vector3(.641*s,-.282,-.996),Vector3(.099,.106,.424),WING,.032)
		plate(Vector3(.866*s,.036,-.696),Vector3(.118,1.58,.114),DARK,.032,Vector3(0,0,.19*s))
		plate(Vector3(.822*s,.036,-.717),Vector3(.065,1.57,.097),WING,.02,Vector3(0,0,.19*s))
		for j in 6:
			var p := Vector3((.804+.021*j)*s,.341-.111*j,-.627)
			rod(p,p+Vector3.BACK*.015,.016,IRON,6)
	dials()

func armored_dash(model:String) -> void:
	var scout:=model=="br04"
	var tracked:=model=="gk06"
	var paint:=Color("596152") if scout else (Color("525b60") if tracked else Color("968667"))
	var sill:=-.224 if tracked else (-.271 if scout else -.307)
	var top:=.243 if tracked else (.325 if scout else .413)
	var width:=.524 if tracked else (.69 if scout else .817)
	var slope:=.026 if tracked else (.285 if scout else .14)
	plate(Vector3(0,-.55,-.75),Vector3(2.42,.51,.28),DARK,.03)
	plate(Vector3(0,sill-.067,-.856),Vector3(2.24,.134,.45),paint,.024)
	plate(Vector3(0,top+.128,-.742),Vector3(2.54,.257,.388),paint,.027)
	plate(Vector3(0,top,-.74),Vector3(2.27,.048,.193),RUBBER,.009)
	plate(Vector3(0,-.376,-.648),Vector3(.585,.253,.086),RUBBER,.024)
	for s:float in [-1,1]:
		var x:=s*width
		var thick:=.135 if tracked else .089
		plate(Vector3(x,.022,-.761),Vector3(thick,1.12,.127),paint,.019,Vector3(0,0,s*slope))
		plate(Vector3(x-s*.048,.022,-.739),Vector3(.033,1.12,.13),RUBBER,.008,Vector3(0,0,s*slope))
		for y in range(-2,3):
			var a:=Vector3(x-s*slope*y*.097,y*.097,-.694)
			rod(a,a+Vector3.BACK*.014,.012,EDGE,6)
		plate(Vector3(s*.503,-.408,-.62),Vector3(.416,.291,.071),paint,.024)
		plate(Vector3(s*.458,-.382,-.582),Vector3(.30,.107,.029),RUBBER,.009)
		for j in 5:
			var p:=Vector3((.357+j*.05)*s,-.388,-.561)
			if tracked:
				plate(p,Vector3(.031,.077,.028),IRON,.004)
				plate(p+Vector3(0,.01,.021),Vector3(.022,.037,.021),TRIM if j==2 else EDGE,.004)
			else:
				rod(p,p+Vector3.BACK*.022,.018,EDGE if j!=4 else VERMILION,10)
		if tracked:
			plate(Vector3(s*.856,.006,-.795),Vector3(.55,.727,.08),DARK,.027)
			plate(Vector3(s*.757,.015,-.736),Vector3(.285,.52,.094),paint,.032)
			for j in 6: plate(Vector3(s*.757,.145-j*.052,-.68),Vector3(.21,.024,.021),RUBBER,.005)
		elif scout:
			plate(Vector3(s*.88,.04,-.73),Vector3(.26,.884,.1),DARK,.028)
			plate(Vector3(s*.405,top-.026,-.668),Vector3(.35,.113,.11),IRON,.012)
			plate(Vector3(s*.405,top-.038,-.601),Vector3(.29,.061,.041),GLASS,.007)
		else:
			rod(Vector3(s*.747,.314,-.63),Vector3(s*.775,.12,-.63),.016,RUBBER)
			for k in 6: plate(Vector3(s*(.384+.036*k),-.275,-.86),Vector3(.02,.015,.187),DARK,.003)
	if tracked:
		plate(Vector3(0,top+.038,-.641),Vector3(.675,.078,.099),IRON,.013)
		for j in 3: plate(Vector3((j-1)*.193,top+.025,-.587),Vector3(.153,.043,.012),RUBBER,.005)
	elif scout:
		plate(Vector3(0,sill-.018,-.798),Vector3(1.43,.05,.22),DARK,.006)
	else:
		plate(Vector3(-.337,.302,-.6),Vector3(.318,.125,.061),RUBBER,.013)
		plate(Vector3(-.337,.302,-.565),Vector3(.284,.096,.011),GLASS,.005)
	dials()

func dials() -> void:
	for i in 3:
		var p := Vector3((i-1)*.178,-.374 if i!=1 else -.356,-.592)
		var r := .103 if i==1 else .068
		rod(p-Vector3.BACK*.12,p,r*1.123,RUBBER,40)
		rod(p-Vector3.BACK*.025,p-Vector3.BACK*.003,r*1.13,IRON,40,r*1.061)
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
			plate(Vector3(-3.696,.184+j*.224,z),Vector3(.08,.207,1.935),Color("39495a"))
			plate(Vector3(-3.628,.22+j*.224,z),Vector3(.07,.058,.761),EDGE,.014)
		for s in [-1,1]:
			plate(Vector3(-4.948,1.723,z+.957*s),Vector3(.25,3.32,.081),DARK)
		for k in 8:
			plate(Vector3(-4.99,1.14+k*.123,z),Vector3(.067,.041,1.88),IRON,.008)
	plate(Vector3(-4.92,2.86,0),Vector3(.19,.62,5.87),Color("233140"))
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
