extends Node3D
## Two independent cuts, in world space. The cold part of each stencil is
## an escape warning. Only the segment already travelled by the torch burns.
const Pattern = preload("res://director/pattern.gd")
const Rig = preload("res://models/kuzma.gd")
const Mill = preload("res://models/mill_shell.gd")
const LOCK := .94
const FIRE := 1.88
const OFF := 3.54
const COLD := 5.1
const RESET := 5.8
const RADIUS := 2.25
var centre := Vector3.ZERO
var starts: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var ends: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var tips: Array[Vector3] = [Vector3.ZERO,Vector3.ZERO]
var tracks: Array[MeshInstance3D] = []
var core: Array[MeshInstance3D] = []
var halo: Array[MeshInstance3D] = []
var markers: Pattern
var burning := false
var striking := false
var grace := 0.
var sparks := 0.
var drawing := false
var touched := false
signal contact(a: Vector3,b: Vector3,index: int)

func build(parent: Pattern) -> void:
	markers = parent
	for i in 2:
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE*2.
		var strip := parent.art.mesh(self,Vector3.ZERO,plane,Color.WHITE)
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shader := ShaderMaterial.new()
		shader.shader = preload("res://assets/shaders/kuzma_cut.gdshader")
		strip.material_override = shader
		tracks.append(strip)
		core.append(parent.line(Color("fffbd3")))
		var sleeve := parent.art.drum(self,Vector3.ZERO,1.14,1.,Color.WHITE)
		var jacket := ShaderMaterial.new()
		jacket.shader = preload("res://assets/shaders/kuzma_arc.gdshader")
		sleeve.material_override = jacket
		sleeve.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tube := sleeve.mesh as CylinderMesh
		tube.cap_top = false
		tube.cap_bottom = false
		halo.append(sleeve)
	reset()

func reset() -> void:
	burning = false
	striking = false
	drawing = false
	touched = false
	grace = 0.
	sparks = 0.
	hide()
	for i in 2:
		core[i].hide()
		halo[i].hide()

# Clip each half of a diagonal independently, retaining the crossing even
# against a chamfer. The two heads arrive at the crossing simultaneously.
static func endpoint(p: Vector3, dir: Vector3) -> Vector3:
	var d := 14.
	d = minf(d, Mill.WIDTH-.25-p.x*dir.x)
	d = minf(d, Mill.LENGTH-.25-p.z*dir.z)
	d = minf(d, (Mill.WIDTH+Mill.LENGTH-Mill.CUT-.25-p.dot(dir))*.5)
	return p+dir*maxf(d,0.)

func plan(p: Vector3, towards: float) -> void:
	centre = p
	for i in 2:
		var dir := Vector3((-1. if i==0 else 1.)*towards,0.,-towards)
		starts[i] = endpoint(p,dir)
		ends[i] = endpoint(p,-dir)

func advance(dt: float, old: float, time: float, p: Vector3, rig: Rig) -> bool:
	if old<LOCK: plan(p,1. if p.z>=rig.global_position.z else -1.)
	if old==0.: markers.cue.emit("relay",rig.global_position,-7.)
	if old<LOCK and time>=LOCK: markers.cue.emit("press_lock",centre,-7.)
	if old<FIRE and time>=FIRE: markers.cue.emit("quartz",rig.global_position,-5.)
	if old<OFF and time>=OFF: markers.cue.emit("shear",centre,-10.)
	show()
	drawing = true
	striking = time>=FIRE and time<OFF
	burning = time>=FIRE and time<COLD
	grace = maxf(0.,grace-dt)
	sparks -= dt
	var u := clampf((time-FIRE)/(OFF-FIRE),0.,1.)
	var danger := false
	touched = false
	for i in 2:
		var strip := tracks[i]
		var a := starts[i]
		var b := ends[i]
		var length := a.distance_to(b)
		var head := a.lerp(centre,u*2.) if u<.5 else centre.lerp(b,2.*u-1.)
		tips[i] = head
		strip.visible = rig.guns[i].visible and time<COLD and length>.01
		if not strip.visible: continue
		strip.transform = Transform3D(Basis.looking_at(b-a).scaled_local(Vector3(RADIUS,1.,length*.5+RADIUS)),
			(a+b)*.5+Vector3.UP*(.20+.01*i))
		var paint := strip.material_override as ShaderMaterial
		paint.set_shader_parameter("length_m",length)
		paint.set_shader_parameter("radius",RADIUS)
		paint.set_shader_parameter("front",a.distance_to(head) if burning else -1.)
		paint.set_shader_parameter("clock",time)
		paint.set_shader_parameter("heat",1.-smoothstep(OFF,COLD,time))
		danger = danger or Geometry3D.get_closest_point_to_segment(p,a,b).distance_to(p)<=RADIUS
		if not burning: continue
		var nearest := a if head.is_equal_approx(a) else Geometry3D.get_closest_point_to_segment(p,a,head)
		touched = touched or nearest.distance_to(p)<=RADIUS
	# The two beams share one damage clock. The junction never double-hits.
	if touched and grace<=0.:
		grace = .68
		markers.harm.emit(35 if striking else 17,p+Vector3.UP)
		markers.cue.emit("scrap",p,-9.)
	return danger

func emit_beams(rig: Rig) -> void:
	for i in 2:
		if not tracks[i].visible or not striking:
			core[i].hide()
			halo[i].hide()
			continue
		var a := rig.muzzle(i)
		var b := tips[i]
		var axis := a.direction_to(b)
		var facing := Basis(Quaternion(Vector3.UP,axis))
		halo[i].transform = Transform3D(facing.scaled_local(Vector3(1.,a.distance_to(b),1.)),(a+b)*.5)
		halo[i].show()
		markers.span(core[i],a,b,.36,.36)
		if sparks<=0.: contact.emit(a,b,i)
	if sparks<=0.: sparks = .064
