extends RefCounted
## Per-station cycle. Only the simulator starts shots, advances timers and deals damage.
const Parts=preload("res://parts.gd")
const Yard=preload("res://models/scrapyard.gd")
enum Phase { READY, PREPARE, SALVO, EJECT, RELOAD }
const LABELS:=["ГОТОВ","ПОДГОТОВКА","СЕРИЯ","СБРОС КАССЕТЫ","ЗАРЯДКА"]
const SHELL:=4
const SIZE:=1.5
const SOCKET:=Vector3(0,.43,0)*SIZE
const TRAY:=Vector3(.343,.484,.248)*SIZE
var spec:Dictionary
var heavy:=false
var phase:=Phase.READY
var slot:int
var destination:=Vector3.ZERO
var timer:=0.
var ammo:=0
var remaining:=0
var cycle:=0
var fired:=0
var recoil:=0.
var tray_origin:=Transform3D.IDENTITY
const RELEASE:=.68
var last_fx:=-1
var last_sound:=-1

func _init(code:int,index:int) -> void:
	slot=index
	spec=Parts.spec(code)
	heavy=code==25
	ammo=spec.magazine

func duration() -> float:
	match phase:
		Phase.PREPARE: return spec.prepare
		Phase.SALVO: return spec.gap
		Phase.EJECT: return spec.eject
		Phase.RELOAD: return spec.reload
	return 0.

func progress() -> float:
	return 1.-clampf(timer/maxf(.001,duration()),0.,1.)

func take_reload_sound() -> bool:
	if cycle<=last_sound or cycle==0: return false
	if phase!=(Phase.RELOAD if heavy else Phase.EJECT): return false
	last_sound=cycle
	return true

# The same camera ray as the guns. A distant horizon projects to the range limit.
func target(point:Vector3,body:Node3D,yard:bool) -> Vector3:
	var edge:=Yard.EDGE if yard else 40.
	var origin:=body.global_position
	var offset:=Vector3(point.x-origin.x,0,point.z-origin.z).limit_length(spec.reach)
	var goal:=origin+offset
	goal.x=clampf(goal.x,-edge,edge)
	goal.z=clampf(goal.z,-edge,edge)
	goal.y=0.
	return Yard.on_ground(goal) if yard else goal

func prepare(r,goal:Vector3) -> void:
	if r.hp<=0 or r.attack_delay>0. or r.systems.phase==4 or ammo<1: return
	var count:=mini(spec.volley,ammo)
	if not r.systems.weapon_load(spec.energy*count,spec.thermal*count): return
	destination=goal
	remaining=count
	cycle+=1
	phase=Phase.PREPARE
	timer=spec.prepare

# Stop pending launches on breakdown. Already airborne shells stay in Arsenal.
func interrupt() -> void:
	remaining=0
	if phase in [Phase.PREPARE,Phase.SALVO]:
		phase=Phase.READY
		timer=0.

func step(dt:float,guns,r,body:Node3D,g:Dictionary,aim:Vector3,pressed:bool) -> void:
	recoil=maxf(0.,recoil-dt)
	var mount:=Parts.mount_point(guns.layout[40+slot],g.code)
	var preparing:=phase in [Phase.PREPARE,Phase.SALVO]
	if preparing or guns.active_set==2:
		var goal:=destination if preparing else target(aim,body,r.yard)
		var offset:=body.to_local(goal)-mount
		var distance:=Vector2(goal.x-body.global_position.x,goal.z-body.global_position.z).length()
		var yaw:=atan2(-offset.x,-offset.z)
		var side:=signf(mount.x)
		var blocked:=slot!=0 and offset.x*side<-.51*absf(offset.z)
		if blocked: yaw=0.
		g.yaw=rotate_toward(g.yaw,yaw,dt*12.)
		g.pitch=lerpf(1.23,.81,clampf(distance/spec.reach,0.,1.))
		g.status=1 if blocked or distance<spec.minimum else 0
		if pressed and phase==Phase.READY and g.status==0: prepare(r,goal)
	if phase in [Phase.READY,Phase.RELOAD]: return
	var before:=progress()
	timer=maxf(0.,timer-dt)
	if phase==Phase.EJECT and before<RELEASE and progress()>=RELEASE:
		var origin:=tray_origin*(TRAY+tray_offset(RELEASE))
		var velocity:Vector3=tray_origin.basis*((tray_offset(RELEASE+.01)-tray_offset(RELEASE))/(.01*spec.eject))
		guns.supply.serial+=1
		guns.supply.discarded.emit(guns.supply.serial,5+slot,origin,velocity)
	if timer>.00001: return
	match phase:
		Phase.PREPARE,Phase.SALVO:
			# The point was committed once. Even a moving target or vehicle
			# cannot redirect the remainder of an already launched salvo.
			var axis:=Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3.FORWARD
			var start:Vector3=body.to_global(mount+SOCKET+axis*SIZE*(.89 if heavy else 1.04))
			fired+=1
			remaining-=1
			ammo-=1
			recoil=.19
			guns.launch_mine(slot,r,start,destination,spec)
			if remaining>0: phase=Phase.SALVO
			elif ammo>0: phase=Phase.READY
			else:
				phase=Phase.RELOAD if heavy else Phase.EJECT
				if not heavy: tray_origin=body.global_transform*Transform3D(Basis(Vector3.UP,g.yaw),mount)
		Phase.EJECT: phase=Phase.RELOAD
	timer=duration()

func tray_offset(t:float) -> Vector3:
	if slot==1: return Vector3(.34*t,7.2*t-8.5*t*t,3.1*t)
	return Vector3(2.85*t,4.7*t-6.5*t*t,1.15*t)

static func arc(start:Vector3,goal:Vector3,peak:float,t:float) -> Vector3:
	return start.lerp(goal,t)+Vector3.UP*(4.*peak*t*(1.-t))

# Pose directly from replicated time. Repeated packets never enqueue tweens.
func pose(node:Node3D,g:Dictionary) -> void:
	var head:=node.get_node("Traverse") as Node3D
	var pivot:=head.get_node("Cradle") as Node3D
	var tube:=pivot.get_node("Tube") as Node3D
	var t:=progress()
	head.rotation.y=g.yaw
	pivot.rotation.x=g.pitch
	tube.position.z=SIZE*.15*pow(recoil/.19,2.)
	if phase==Phase.PREPARE: tube.position.z-=SIZE*.076*sin(PI*t)
	if heavy:
		var open:=smoothstep(.04,.31,t)*(1.-smoothstep(.71,.96,t)) if phase==Phase.RELOAD else 0.
		var lift:=smoothstep(.17,.5,t)*(1.-smoothstep(.54,.84,t)) if phase==Phase.RELOAD else 0.
		for side in [-1,1]:
			var plate:=head.get_node("Port" if side<0 else "Starboard") as Node3D
			plate.rotation.z=-side*open*.63
			plate.position.x=SIZE*side*(.425+.127*open)
		head.get_node("Lift").position.y=SIZE*(.39+lift*.36)
		pivot.rotation.x+=open*(1.44-g.pitch)
		tube.position.z+=SIZE*.14*lift
		return
	var tray:=head.get_node("Cassette") as Node3D
	for i in 3:
		tray.get_node("Cell%d"%i).visible=i<ammo or phase==Phase.RELOAD
	if phase==Phase.EJECT:
		tray.visible=t<RELEASE
		if tray.get_meta("cycle",-1)!=cycle:
			tray.set_meta("cycle",cycle)
			tray.set_meta("origin",head.global_transform)
		var origin:Transform3D=tray.get_meta("origin")
		var separation:=tray_offset(t)
		tray.global_transform=origin*Transform3D(Basis.from_euler(Vector3(t*4.,t*2.,-t*7.)),TRAY+separation)
	else:
		var slide:=1.-smoothstep(.37,.95,t) if phase==Phase.RELOAD else 0.
		tray.position=TRAY+Vector3(.45,.3,0)*SIZE*slide
		tray.rotation=Vector3(0,0,-.42*slide)
		tray.scale=Vector3.ONE*maxf(.001,1.-slide)
		tray.visible=slide<1.

# No client aim commands. Position, pitch and yaw travel in the normal driver frame.
func pack(data:PackedFloat32Array,i:int) -> void:
	data[i]=ammo
	data[i+1]=phase
	data[i+2]=timer
	data[i+3]=cycle
	data[i+4]=fired

func valid_frame(data:PackedFloat32Array,i:int) -> bool:
	return data[i]>=0 and data[i]<=spec.magazine and data[i+1]>=0 and data[i+1]<=Phase.RELOAD and data[i+2]>=0 and data[i+3]>=0 and data[i+4]>=0

func unpack(data:PackedFloat32Array,i:int) -> void:
	var next_cycle:=int(data[i+3])
	var next_phase:=int(data[i+1])
	var shots:=int(data[i+4])
	if shots<fired or next_cycle<cycle or not valid_frame(data,i): return
	if next_cycle==cycle:
		if phase==Phase.READY and next_phase!=Phase.READY: return
		if next_phase!=Phase.READY and next_phase<phase: return
		if next_phase==phase and shots==fired and data[i+2]>timer+.0001: return
	ammo=int(data[i])
	phase=next_phase
	timer=data[i+2]
	cycle=next_cycle
	fired=shots
	remaining=ammo if phase in [Phase.PREPARE,Phase.SALVO] else 0
	recoil=0.
	if phase in [Phase.SALVO,Phase.EJECT] or (heavy and phase==Phase.RELOAD):
		recoil=maxf(0.,.19-(duration()-timer))
