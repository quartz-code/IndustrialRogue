extends "res://models/mesh_builder.gd"
## Багги № 03. Один меш для неподвижной части рамы, отдельные оси для ходовой и оружия.
const BLACK := Color("141621")
const GRAPHITE := Color("282a36")
const STEEL := Color("747880")
const RIM := Color("b8bcc1")
const BLUE := Color("3542df")
const WHITE := Color("fff0d6")
const ORANGE := Color("ff711c")
const COPPER := Color("c95927")
const SIDES := [-1.,1.]

# Both panel edges can taper independently. Keep the outside facing the supplied normal.
func _skin(a: Vector3,b: Vector3,c: Vector3,d: Vector3,tint: Color,n: Vector3) -> void:
	if (b-a).cross(c-a).dot(n)>0.: quad(a,b,c,d,tint)
	else: quad(a,d,c,b,tint)

func _nose(s: float) -> void:
	var a := Vector3(.393*s,.35,-3.18)
	var b := Vector3(.596*s,1.26,-1.06)
	var c := Vector3(.933*s,1.26,-1.06)
	var d := Vector3(.647*s,.35,-3.18)
	_skin(Vector3(0,a.y,a.z),a,b,Vector3(0,b.y,b.z),BLUE,Vector3.UP)
	_skin(a,b,c,d,WHITE,Vector3.UP)
	_skin(a,a+Vector3.DOWN*.105,d+Vector3.DOWN*.105,d,ORANGE,Vector3.FORWARD)
	_skin(Vector3(0,a.y,a.z),a,a+Vector3.DOWN*.105,Vector3(0,a.y-.105,a.z),BLUE,Vector3.FORWARD)
	_skin(d,c,Vector3(c.x,.245,c.z),Vector3(d.x,.245,d.z),GRAPHITE,Vector3.RIGHT*s)
	_skin(d,c,Vector3(c.x,1.13,c.z),Vector3(d.x,.245,d.z),ORANGE,Vector3.RIGHT*s)
	rod(a,b,.012,BLACK,6)
	rod(d,c,.019,RIM,6)
	rod(Vector3(0,.226,-3.19),Vector3(.653*s,.226,-3.19),.04,BLACK,8)
	for k: float in [.15,.89]:
		var p := a.lerp(b,k)+Vector3.RIGHT*.077*s
		rod(p,p+Vector3.UP*.021,.029,STEEL,6)

func _side(s: float) -> void:
	var out := Vector3.RIGHT*s
	var a := Vector3(.94*s,.44,-1.27)
	var b := Vector3(1.33*s,.44,-.69)
	var c := Vector3(1.33*s,1.49,-.69)
	var d := Vector3(.94*s,1.24,-1.27)
	var e := Vector3(1.33*s,1.49,.95)
	var f := Vector3(1.33*s,.44,.95)
	_skin(a,b,c,d,WHITE,out)
	_skin(b,c,e,f,WHITE,out)
	_skin(d,c,c-.58*out,d-.22*out,BLUE,Vector3.UP)
	_skin(c,e,e-.73*out,c-.58*out,BLUE,Vector3.UP)
	_skin(f,e,e-.73*out,f-.73*out,GRAPHITE,Vector3.BACK)
	rod(d,c,.038,GRAPHITE,6)
	rod(b,f,.071,BLACK,8)
	rod(a,b,.069,BLACK,8)
	plate(Vector3(1.302*s,.56,.14),Vector3(.081,.24,1.69),GRAPHITE)
	plate(Vector3(1.31*s,.563,.51),Vector3(.09,.24,.64),ORANGE,.02)
	plate(Vector3(1.314*s,1.38,.13),Vector3(.056,.118,1.67),BLUE)
	# Racing numbers cut from the same surface, no fonts or transparent decals.
	for digit in 2:
		var center := Vector3(1.345*s,1.005,.13+.216*s*(1-2*digit))
		for y: float in [-.229,.229,0.]:
			if digit==0 and y==0.: continue
			plate(center+Vector3.UP*y,Vector3(.015,.089,.29),BLACK,.005)
		for edge: float in SIDES:
			if digit==1 and edge>0.: continue
			plate(center+Vector3.BACK*.13*edge*s,Vector3(.016,.453,.08),BLACK,.005)

func _suspension(s: float,z: float) -> void:
	var hub := Vector3(1.91*s,.76,z)
	for h: float in [-.194,.127]:
		var tip := hub+Vector3.UP*h
		for dz: float in [-.43,.43]:
			var p := Vector3(.66*s,h+.713,z+dz)
			rod(p,tip,.059,STEEL,8)
			rod(p,p.lerp(tip,.26),.086,BLACK,8)
		rod(tip,tip-Vector3.RIGHT*.25*s,.136,GRAPHITE,8)
	# Telescopic damper mounted inboard of the upright.
	var low := Vector3(1.456*s,.52,z)
	var high := Vector3(.666*s,1.041 if z<0. else 1.318,z)
	var u := low.direction_to(high)
	var lateral := u.cross(Vector3.BACK)
	rod(low,high,.069,RIM)
	rod(low.lerp(high,.21),low.lerp(high,.82),.103,BLACK)
	for k: float in [.21,.81]:
		var p := low.lerp(high,k)
		rod(p-u*.045,p+u*.045,.166,STEEL,12)
	var last := low.lerp(high,.21)+Vector3.BACK*.135
	for j in 40:
		var t := (j+1)/40.
		var ang := 10.*PI*t
		var point := low.lerp(high,.21+.6*t)+(Vector3.BACK*cos(ang)+lateral*sin(ang))*.135
		rod(last,point,.035,ORANGE,5)
		last = point

func _seat(s: float) -> void:
	var foot := Vector3(.82*s,1.34,1.49)
	var elbow := Vector3(.464*s,3.14,1.72)
	rod(foot,elbow,.089,GRAPHITE,10)
	rod(elbow,Vector3(0,elbow.y,elbow.z),.089,GRAPHITE,10)
	rod(foot,foot.lerp(elbow,.27),.119,ORANGE,10)
	rod(elbow,Vector3(.72*s,1.26,2.52),.06,STEEL)
	rod(elbow-Vector3.UP*.067,elbow+Vector3.UP*.058,.091,GRAPHITE,10)
	plate(Vector3(.596*s,1.85,1.043),Vector3(.28,1.38,.59),GRAPHITE,.099,Vector3(.21,0,.054*s))
	plate(Vector3(1.204*s,1.54,.627),Vector3(.346,.283,.659),BLACK,.045)
	# The paw curls round an insulated horizontal grip.
	var stick := Vector3(.396*s,1.814,-.38)
	rod(Vector3(.396*s,1.094,-.738),stick,.062,RIM)
	rod(stick-Vector3.RIGHT*.208,stick+Vector3.RIGHT*.208,.081,ORANGE,12)
	plate(Vector3(.606*s,1.444,3.019),Vector3(.612,.287,.251),GRAPHITE,.048)
	plate(Vector3(.606*s,1.444,3.15),Vector3(.435,.108,.036),ORANGE,.013)

func chassis() -> ArrayMesh:
	plate(Vector3(0,.56,.799),Vector3(1.742,.67,4.14),GRAPHITE,.164)
	plate(Vector3(0,.679,-1.89),Vector3(1.29,.333,1.462),BLACK,.086,Vector3(-.337,0,0))
	plate(Vector3(0,1.036,1.956),Vector3(1.98,.83,2.154),BLUE,.147)
	plate(Vector3(0,1.521,.973),Vector3(1.41,1.409,.581),BLACK,.13)
	plate(Vector3(0,2.284,1.31),Vector3(.988,.755,.384),GRAPHITE,.147,Vector3(.14,0,0))
	plate(Vector3(0,1.293,-.794),Vector3(1.47,.375,.767),BLACK,.136)
	plate(Vector3(0,1.142,2.866),Vector3(1.791,.476,.485),BLACK,.094)
	for i in 6:
		plate(Vector3((i-2.5)*.298,.768,2.91),Vector3(.074,1.029,.469),GRAPHITE,.024,Vector3(.28,0,0))
	for s: float in SIDES:
		_nose(s)
		_side(s)
		_seat(s)
		for z: float in [-2.03,2.03]: _suspension(s,z)
	# Lightning follows the slope of the blue bonnet.
	var o := Vector3(0,.362,-3.18)
	var u := Vector3(0,.91,2.12)
	var left := o+u*.48-Vector3.RIGHT*.239
	var right := o+u*.56+Vector3.RIGHT*.239
	face(o+u*.897+Vector3.RIGHT*.201,o+u*.494+Vector3.RIGHT*.008,left,WHITE)
	face(o+u*.119-Vector3.RIGHT*.198,o+u*.554-Vector3.RIGHT*.027,right,WHITE)
	_skin(left,o+u*.494+Vector3.RIGHT*.008,right,o+u*.554-Vector3.RIGHT*.027,WHITE,Vector3.UP)
	return bake()

func wheel() -> ArrayMesh:
	# Roll the shoulders into the contact patch. A paired groove splits the slick tread.
	for side: float in SIDES:
		var axis := Vector3.RIGHT*side
		rod(Vector3.ZERO,axis*.128,.76,BLACK,28)
		rod(axis*.128,axis*.152,.74,GRAPHITE,28)
		rod(axis*.152,axis*.303,.76,BLACK,28)
		rod(axis*.303,axis*.364,.76,BLACK,28,.724)
		rod(axis*.364,axis*.389,.724,GRAPHITE,28,.662)
		rod(axis*.389,axis*.396,.518,COPPER,28)
		rod(axis*.396,axis*.412,.487,ORANGE,28,.457)
		rod(axis*.412,axis*.415,.424,BLACK,28)
		rod(axis*.415,axis*.419,.352,STEEL,20)
		for i in 6:
			var ang := TAU*i/6.
			var p := Vector3(0,cos(ang),sin(ang))
			plate(axis*.43+p*.28,Vector3(.045,.332,.099),COPPER,.02,Vector3(ang,0,0))
			rod(axis*.46+p*.142,axis*.477+p*.142,.027,RIM,6)
		rod(axis*.38,axis*.453,.202,GRAPHITE,16)
		rod(axis*.45,axis*.48,.111,ORANGE,8)
	return bake()

func glass() -> ArrayMesh:
	# A shallow curved scuttle leaves the pilot's two control levers exposed.
	for s: float in SIDES:
		var low := Vector3(0,1.229,-1.141)
		var high := Vector3(0,1.658,-.871)
		for j in 8:
			var a := PI*.5*(j+1)/8.
			var p := Vector3(s*.771*sin(a),1.229,-1.141+.816*(1.-cos(a)))
			var q := Vector3(s*.74*sin(a),1.658-.156*(1.-cos(a)),-.871+.62*(1.-cos(a)))
			_skin(low,p,q,high,Color("26344a"),Vector3.FORWARD)
			rod(high,q,.021,ORANGE,6)
			rod(low,p,.037,GRAPHITE,6)
			low = p
			high = q
	return bake()

func gun() -> ArrayMesh:
	plate(Vector3(0,0,1.237),Vector3(.644,.603,1.071),GRAPHITE,.103)
	plate(Vector3(0,.098,1.28),Vector3(.666,.383,.761),ORANGE,.061)
	plate(Vector3(0,.244,1.28),Vector3(.346,.134,.82),STEEL,.045)
	plate(Vector3(0,0,1.626),Vector3(.695,.637,.176),BLACK,.048)
	plate(Vector3(0,0,.79),Vector3(.683,.644,.183),RIM,.045)
	rod(Vector3(0,0,.789),Vector3(0,0,-.116),.234,BLACK,14)
	for i in 6:
		var z := .02+i*.121
		rod(Vector3(0,0,z),Vector3(0,0,z+.086),.274,COPPER,14,.285)
		rod(Vector3(0,0,z+.086),Vector3(0,0,z+.104),.285,ORANGE,14,.265)
	plate(Vector3(0,0,-.145),Vector3(.573,.628,.2),BLACK,.039)
	plate(Vector3(0,0,-.243),Vector3(.537,.598,.096),STEEL,.025)
	for s: float in SIDES:
		plate(Vector3(0,.178*s,-.965),Vector3(.391,.141,1.471),GRAPHITE,.027)
		plate(Vector3(0,.224*s,-.965),Vector3(.298,.065,1.526),STEEL,.021)
		plate(Vector3(0,.198*s,-1.644),Vector3(.473,.165,.31),WHITE,.044)
		plate(Vector3(0,.121*s,-1.023),Vector3(.211,.046,1.468),BLUE,.012)
	return bake()

func accumulator() -> ArrayMesh:
	rod(Vector3(-.979,0,0),Vector3(.979,0,0),.322,BLACK,18)
	rod(Vector3(-.051,0,0),Vector3(.051,0,0),.425,STEEL,14)
	for s: float in SIDES:
		plate(Vector3(.875*s,0,0),Vector3(.241,.856,.843),GRAPHITE,.09)
		plate(Vector3(.806*s,0,0),Vector3(.113,.878,.846),STEEL,.048)
		rod(Vector3(.94*s,0,0),Vector3(1.043*s,0,0),.286,ORANGE,12)
		rod(Vector3(1.032*s,0,0),Vector3(1.087*s,0,0),.161,BLACK,8)
		for i in 4:
			var p := Vector3((.075+i*.17)*s,0,0)
			rod(p,p+Vector3.RIGHT*.131*s,.363,COPPER,18)
	return bake()

func winding() -> ArrayMesh:
	for i in 4:
		var p := Vector3(.078+i*.17,0,0)
		rod(p,p+Vector3.RIGHT*.098,.374,WHITE,18)
	return bake()
