extends Node3D
## Бурмалда в увеличивающем фонаре. Координаты пульта и головы заданы относительно корпуса.
const Art = preload("res://art.gd")
const Builder = preload("res://models/mesh_builder.gd")
const SMOKE := Color("56535c")
const ASH := Color("8e8482")
const CHARCOAL := Color("322f39")
const CREAM := Color("f3e9dc")
const PINK := Color("ff277f")
const GOLD := Color("f3ad46")
const INK := Color("161321")
const SIDES := [-1.,1.]
const EYE := Vector3(.641,.041,-.925)
const RADIUS := .412
const ORIGIN := Vector3(0,5.08,-6.25)

# Vertex colour carries the charcoal markings. A fixed soft key inside the cockpit
# keeps the pupils readable even when the canopy is turned away from the sun.
const COAT := """
shader_type spatial;
render_mode unshaded, cull_disabled;
varying vec3 pos;
void vertex() { pos = VERTEX; }
float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * .1031);
	p3 += dot(p3,p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
float fiber(vec2 uv) {
	vec2 i = floor(uv);
	vec2 f = smoothstep(vec2(0.0),vec2(1.0),fract(uv));
	return mix(mix(hash21(i),hash21(i+vec2(1.,0.)),f.x),
		mix(hash21(i+vec2(0.,1.)),hash21(i+vec2(1.)),f.x),f.y);
}
void fragment() {
	vec3 n = normalize(NORMAL) * (FRONT_FACING ? 1.0 : -1.0);
	float key = dot(normalize(vec3(-0.43,0.63,0.66)), n);
	float rim = pow(1.0-abs(dot(n,VIEW)),3.0);
	float glow = smoothstep(-0.6,0.85,key);
	float light = mix(0.52,1.16,glow) + .065*smoothstep(0.28,0.38,key);
	vec3 tint = COLOR.rgb;
	if (COLOR.a < .8) {
		vec2 uv = pos.xy + vec2(.09,.21)*pos.z;
		uv.x *= 1.0 - .23*uv.y;
		uv.y += .25*uv.x*uv.x;
		uv.x += .013*sin(uv.y*7.0+uv.x*8.);
		float fibers = fiber(uv*vec2(89.,15.))*.6+fiber(uv*vec2(167.,36.))*.4;
		tint *= .83 + fibers*.36;
		tint += vec3(.75,.56,.4)*rim*(.13+.15*fibers);
	}
	float shape = smoothstep(.04,.32,abs(dot(n,VIEW)));
	ALBEDO = tint * light * mix(.55,1.,shape) + vec3(.93,.82,.68)*rim*.065;
	if (COLOR.a > .95 && tint.g > .97) { ALBEDO = vec3(1.0); }
}
"""

# Indexed strips are shared by the face, curved eyelids, ears and irises.
class CoatSurface:
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var triangles := PackedInt32Array()

	func start() -> int:
		return points.size()

	func put(p: Vector3, normal: Vector3, color: Color, fur := false) -> void:
		points.append(p)
		normals.append(normal.normalized())
		colors.append(Color(color,.5 if fur else 1.))

	func join(first: int, n: int) -> void:
		var i := first
		while i+n+1 < points.size():
			for x in n:
				triangles.append(i)
				triangles.append(i+1)
				triangles.append(i+n+1)
				triangles.append(i+1)
				triangles.append(i+n+2)
				triangles.append(i+n+1)
				i += 1
			i += 1

	func oval(p: Vector3, radius: Vector3, tint: Color, n := 14, fur := false) -> void:
		var first := start()
		var rings := n >> 1
		for j in rings+1:
			var angle := PI*(float(j)/rings-.5)
			for i in n+1:
				var longitude := TAU*i/n
				var d := Vector3(cos(longitude)*cos(angle),sin(angle),sin(longitude)*cos(angle))
				put(p+d*radius,d/radius,tint,fur)
		join(first,n)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = triangles
		var result := ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		return result

var _coat := ShaderMaterial.new()
var _head: Node3D
var _chest: MeshInstance3D
var _tag: MeshInstance3D
var _ears: Array[MeshInstance3D] = []
var _paws: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _upper: Array[MeshInstance3D] = []
var _lower: Array[MeshInstance3D] = []

func _attach(parent: Node3D, mesh: ArrayMesh, label: String, p := Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.position = p
	part.mesh = mesh
	part.material_override = _coat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	return part

func build(art: Art) -> void:
	if _head: return
	_coat.shader = Shader.new()
	_coat.shader.code = COAT
	_head = art.group(self,ORIGIN)
	_head.name = "Burmalda"
	_attach(_head,_skull(),"Smoke")
	_attach(_head,_details(),"Whiskers")
	_chest = _attach(self,_body(),"Chest",Vector3(0,3.04,-5.98))
	_tag = _attach(self,_medal(),"Tag",Vector3(0,3.55,-7.148))
	var paw := _paw()
	var eye := _eye()
	var top := _lid(1.)
	var bottom := _lid(-1.)
	for s: float in SIDES:
		var side := "Left" if s < 0 else "Right"
		var p := Vector3(EYE.x*s,EYE.y,EYE.z)
		_eyes.append(_attach(_head,eye,side+"Eye",p))
		_upper.append(_attach(_head,top,side+"Top",p))
		_lower.append(_attach(_head,bottom,side+"Bottom",p))
		_ears.append(_attach(_head,_ear(s),side+"Ear",Vector3(.99*s,.52,-.03)))
		_paws.append(_attach(self,paw,side+"Sock",Vector3(.95*s,2.55,-6.775)))
	pose(0.,1,0.)

# The brow and cheeks follow the skull. Markings change continuously around the face.
func _skull() -> ArrayMesh:
	var b := CoatSurface.new()
	for j in 49:
		var a := PI*(j/48.-.5)
		var y := sin(a)
		for i in 97:
			var lon := TAU*i/96.
			var n := Vector3(sin(lon)*cos(a),y,-cos(lon)*cos(a))
			var p := n*Vector3(1.585,1.245,1.21)
			p.x *= 1.-.31*smoothstep(.27,1.,-y)
			var x := absf(p.x)
			var front := maxf(-n.z,0.)
			var cheek := exp(-pow((p.y+.42)*3.,2.))
			var socket := exp(-pow((x-.65)*2.36,2.)-pow(p.y*2.32,2.))
			var bridge := exp(-x*x*18.-pow((p.y+.17)*3.75,2.))
			var nose_pad := exp(-pow((x-.28)*2.73,2.)-pow((p.y+.47)*3.5,2.))
			p.z += front*(socket*.121-.143*cheek-.19*bridge-.23*nose_pad)
			var tone := SMOKE.lerp(ASH,.45*cheek+.19*y)
			var bars := x+.17*sin(y*5.+x*.6)+.08*sin(y*9.)
			var stripe := smoothstep(.2,.93,cos(bars*15.3))
			tone = tone.lerp(CHARCOAL,stripe*smoothstep(.31,.77,y)*.97)
			var mask := smoothstep(.03,.78,cos(16.*p.y+4.*x))*smoothstep(.98,1.51,x)
			tone = tone.lerp(CHARCOAL,mask*cheek*.69)
			tone = tone.lerp(Color("c2b7ae"),cheek*front*.68)
			tone = tone.lerp(Color("9c918b"),bridge*.68)
			var brow := exp(-pow((x-.65)*4.5,2.)-pow((p.y-.53-.09*x)*12.,2.))
			tone = tone.lerp(ASH,brow*.93)
			tone = tone.lerp(Color("39363d"),socket*.92)
			tone = tone.lerp(ASH,exp(-x*x*44.)*front*.61)
			b.put(p,n/Vector3(1.585,1.245,1.21),tone,true)
	b.join(0,96)
	b.oval(Vector3(0,-.73,-1.04),Vector3(.512,.275,.34),Color("aca4a1"),20,true)
	for s: float in SIDES:
		b.oval(Vector3(s*.303,-.49,-1.184),Vector3(.414,.278,.305),Color("a69c97"),24,true)
	# A short, rounded inverted triangle with a dusky top plane.
	var first := b.start()
	for j in 13:
		var a := PI*(j/12.-.5)
		var y := sin(a)
		for i in 21:
			var lon := TAU*i/20.
			var n := Vector3(sin(lon)*cos(a),y,-cos(lon)*cos(a))
			var p := n*Vector3(.195*(1.+y*.52),.146,.128)
			b.put(Vector3(0,-.335,-1.451)+p,n,Color("231f27").lerp(Color("62545b"),maxf(y,0.)))
	b.join(first,20)
	for s: float in SIDES:
		b.oval(Vector3(s*.116,-.334,-1.551),Vector3(.047,.027,.025),INK,10)
	return b.mesh()

func _details() -> ArrayMesh:
	var b := Builder.new()
	b.rod(Vector3(0,-.43,-1.41),Vector3(0,-.625,-1.369),.02,INK,6)
	for s: float in SIDES:
		var last := Vector3(0,-.61,-1.365)
		for j in 7:
			var t := float(j+1)/7.
			var p := Vector3(s*.345*t,-.61-.099*sin(t*PI)-.048*t,-1.376-.072*sin(t*PI*.82))
			b.rod(last,p,.02,INK,5,.019)
			last = p
		for j in 3:
			var p := Vector3(s*(.41+j*.071),-.48-j*.041,-1.474+j*.017)
			b.rod(p,p+Vector3.FORWARD*.018,.019,CHARCOAL,6)
		for j in 4:
			last = Vector3(s*(.41+.07*j),-.432-.06*j,-1.44+j*.032)
			var start := last
			for k in 6:
				var t := (k+1)/6.
				var p := start+Vector3(s*t*(1.62-.082*j),(.38-.126*j)*t-.217*t*t,.65*t*t)
				b.rod(last,p,.012*(1.-k/7.),CREAM,4,.012*(1.-t))
				last = p
		# Silhouette tufts are short clusters attached to the cheeks.
		for j in 17:
			var a := -.57+j*.046
			var p := Vector3(s*(1.49-.54*a*a),a,-.21)
			var q := p+Vector3(s*(.145+.05*cos(7.5*j)),-.112-.064*sin(j*4.),-.038)
			b.rod(p,q,.087,SMOKE.lerp(ASH,j*.015),5,.006)
		for j in 4:
			var p := Vector3((.68+.089*j)*s,.44,-.99+.061*j)
			var tip := p+Vector3(s*(.21+.05*j),.51-.052*j,.028)
			b.rod(p,tip,.006,ASH,4,0.)
		for j in 26:
			var x := j*.03
			var p := Vector3(s*x,1.16-x*x*.28,-.126)
			var q := p+Vector3(.093*s,.113+.045*sin(j*2.07+s),-.08)
			b.rod(p,q,.058,SMOKE,5,.002)
	return b.bake()

func _ear(s: float) -> ArrayMesh:
	var b := CoatSurface.new()
	# A cupped pinna with a rolled rim, rounded apex and dark shell.
	for j in 25:
		var v := j/24.
		var width := .646*pow(1.-v,.62)*(.58+.54*smoothstep(0.,.29,v))
		for i in 33:
			var a := s*TAU*i/32.
			var u := sin(a)
			var f := cos(a)
			var inner := smoothstep(.53,.72,f)*smoothstep(.13,.33,v)*(1.-smoothstep(.69,.9,v))
			var p := Vector3(s*(u*width+v*.445),1.828*v-.36-.12*u*(1.-v),
				-.169+v*.34-.6*f*(1.-v)+.425*inner*(1.-v))
			var n := Vector3(s*u*(1.-inner*1.3),.31,-f-.16)
			var col := SMOKE.lerp(ASH,smoothstep(.27,.62,f)*.56)
			col = col.lerp(Color("4c353e").lerp(Color("e5998c"),v),inner)
			b.put(p,n,col,true)
	b.join(0,32)
	# Comb the fine ear furnishings towards the tip.
	for i in 22:
		var v := .26+.015*i+.015*sin(i*2.91)
		var x := .485*pow(1.-v,.62)
		var p := Vector3(s*(x+.445*v),1.828*v-.39,-.16+.34*v-.454*(1.-v))
		var apex := p+Vector3(-s*(.12+.064*cos(i*4.2)),.217+.031*sin(i*2.1),.095)
		var first := b.start()
		for j in 2:
			b.put(p+Vector3(.023*s*j,.011*j,0),Vector3.FORWARD,SMOKE,true)
			b.put(apex+Vector3(0,.002*j,0),Vector3.FORWARD,Color("d5b6a8"),true)
		b.join(first,1)
	return b.mesh()

func _eye() -> ArrayMesh:
	var b := CoatSurface.new()
	# Radial colour striations under a domed cornea. The pupil moves with the globe.
	for j in 33:
		var a := .61*PI*j/32.
		for i in 65:
			var angle := -TAU*i/64.
			var n := Vector3(cos(angle)*sin(a),sin(angle)*sin(a),-cos(a))
			var fleck := sin(41.*angle)+cos(23.*angle)
			var shade := smoothstep(-.72,.86,-n.y)
			var col := Color("393d30").lerp(Color("e8bc68"),shade)
			col = col.lerp(Color("f4d696"),(.36+.14*fleck)*(1.-smoothstep(.79,1.25,a)))
			col = col.lerp(INK,smoothstep(1.02,1.18,a))
			var pupil := n.x*n.x*1.26+n.y*n.y
			col = INK.lerp(col,smoothstep(.416,.459,pupil))
			col = col.lerp(Color("434756"),.73*smoothstep(.18,.43,n.y))
			b.put(n*RADIUS,n,col)
	b.join(0,64)
	for glint: Vector3 in [Vector3(.088,.141,.068),Vector3(.176,.074,.026),Vector3(-.14,-.188,.018)]:
		var first := b.start()
		for j in 3:
			for i in 17:
				var uv := Vector2(glint.x,glint.y)+Vector2.from_angle(TAU*i/16.)*glint.z*j*.5
				var p := Vector3(uv.x,uv.y,-sqrt(RADIUS*RADIUS-uv.length_squared()))
				b.put(p+Vector3.FORWARD*.006,Vector3.FORWARD,Color.WHITE)
		b.join(first,16)
	return b.mesh()

func _lid(sign_y: float) -> ArrayMesh:
	var b := CoatSurface.new()
	for j in 19:
		var a := PI*.5*j/18.
		for i in 33:
			var t := PI*(i/32.-.5)
			var n := Vector3(sin(t),cos(t)*sin(a)*sign_y,-cos(t)*cos(a))
			var col := INK if j == 0 else SMOKE.lerp(ASH,.17*cos(t))
			b.put(n*(RADIUS+.011),n,col,true)
	b.join(0,32)
	return b.mesh()

func _body() -> ArrayMesh:
	var b := CoatSurface.new()
	b.oval(Vector3.ZERO,Vector3(1.166,1.58,1.045),SMOKE,28,true)
	b.oval(Vector3(0,-.17,-.73),Vector3(.702,.86,.4),Color("a19897"),24,true)
	for i in 36:
		var a := TAU*i/36.
		var start := Vector3(.599*cos(a),-.17+.746*sin(a),-.86)
		var end := start+Vector3(.141*cos(a),-.07+.117*sin(a),.001)
		var first := b.start()
		for j in 2:
			b.put(start+Vector3(.099*sin(a)*j,.165*cos(a)*j,0),Vector3.FORWARD,ASH,true)
			b.put(end+Vector3(.001*j,0,0),Vector3.FORWARD,Color("afa498"),true)
		b.join(first,1)
	for s: float in SIDES:
		b.oval(Vector3(.903*s,-.13,-.415),Vector3(.52,.75,.788),SMOKE,18,true)
	var first := b.start()
	for j in 7:
		var f := j/6.
		for i in 49:
			var a := TAU*i/48.
			var n := Vector3(sin(a),.17,-cos(a))
			var p := Vector3(n.x*(1.142-f*.086),.42+.271*f+.119*n.x*n.x,(1.031-f*.039)*n.z-.079)
			var edge := .74+.24*sin(f*PI)
			b.put(p,n,PINK*edge)
	b.join(first,48)
	return b.mesh()

func _medal() -> ArrayMesh:
	var b := Builder.new()
	for i in 14:
		var a := TAU*i/14.
		var c := TAU*(i+1)/14.
		b.rod(Vector3(sin(a)*.094,cos(a)*.104,0.),Vector3(sin(c)*.094,cos(c)*.104,0.),.026,GOLD,6)
	var p := Vector3(0,-.255,0)
	b.rod(p,p+Vector3.FORWARD*.076,.214,GOLD,24)
	b.rod(p+Vector3.FORWARD*.076,p+Vector3.FORWARD*.095,.17,Color("713338"),24)
	b.rod(p+Vector3(0,-.035,-.096),p+Vector3(0,-.035,-.123),.073,GOLD,12)
	for i in [-1,0,1]:
		var toe := p+Vector3(i*.08,.087-.041*absf(i),-.095)
		b.rod(toe,toe+Vector3.FORWARD*.02,.035,GOLD,10)
	return b.bake()

func _paw() -> ArrayMesh:
	var b := CoatSurface.new()
	b.oval(Vector3(0,.1,.32),Vector3(.423,.422,.65),SMOKE,20,true)
	b.oval(Vector3(0,0,-.103),Vector3(.446,.317,.422),Color("d7cfc6"),20,true)
	for i in 4:
		var x := i-1.5
		var p := Vector3(x*.222,-.088+.044*cos(x),-.417+.051*x*x)
		b.oval(p,Vector3(.138,.19,.181),CREAM,14,true)
	return b.mesh()

func pose(time: float, stage: int, gait: float) -> void:
	var breath := sin(time*2.54)
	var focus := smoothstep(5.,6.17,time)*(1.-smoothstep(7.45,8.2,time)) if stage == 1 else 0.
	var beat := sin(time*5.1)*gait
	var blink := 1.-smoothstep(.027,.146,absf(fposmod(time,4.89)-3.43))
	_head.position.y = ORIGIN.y + breath*.032 + beat*.036
	_head.rotation = Vector3(-.147+.038*sin(time*1.8)-.04*(stage-1),
		lerpf(.153*sin(time*1.241),.225,focus),.054*sin(time*1.68)+.164*focus)
	_chest.scale = Vector3(1.+breath*.014,1.+breath*.022,1.+breath*.014)
	_tag.rotation.z = .13*sin(time*3.8)+.17*beat
	_tag.position.y = 3.51+breath*.025
	for i in 2:
		var s: float = SIDES[i]
		var twitch := exp(-pow((fposmod(time+i*.29,3.94)-1.8)*9.,2.))
		_ears[i].rotation.z = -s*(.024*sin(time*3.)+.17*twitch+.079*(stage-1))
		_ears[i].rotation.y = -s*(.157*sin(time*1.2+i)+.21*twitch)
		_eyes[i].rotation = Vector3(-.057,.059*s+.091*sin(time*1.512)*(1.-focus),0)
		_upper[i].rotation.x = lerpf(1.02-.09*(stage-1),-.073,blink)
		_lower[i].rotation.x = lerpf(-.93,-.066,blink)
		var tap := exp(-pow((fposmod(time+i*1.17,3.5)-1.5)*5.,2.))
		_paws[i].position.y = 2.55+.164*tap
		_paws[i].rotation.x = .046+.18*tap

# The pilot slaps the release with her white paw, braces, then looks up.
# Called after pose(), so no offset accumulates if the shot is held.
func eject(t: float) -> void:
	var slap := smoothstep(.02,.29,t)-smoothstep(.3,.43,t)
	var brace := smoothstep(.29,.49,t)-smoothstep(.58,1.09,t)
	_paws[1].position.y += slap*.62
	_paws[1].rotation.x += slap*.68
	_head.position.y -= .23*brace
	_head.rotation.x += -.23*slap+.32*smoothstep(.57,1.28,t)
	_head.rotation.z = .14*slap
	for i in 2:
		_ears[i].rotation.z -= SIDES[i]*.32*brace
		_upper[i].rotation.x = lerpf(1.02,-.073,brace)
		_lower[i].rotation.x = lerpf(-.93,-.066,brace)
