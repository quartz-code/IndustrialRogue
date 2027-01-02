extends RefCounted
## One state per roof station. Only the simulator advances the cycle.
## Clients can edit a preview, but never start a cycle or deal damage.
const Parts=preload("res://parts.gd")
const Yard=preload("res://models/scrapyard.gd")
enum Phase { READY, PREPARE, SALVO, EJECT, RELOAD }
enum Action { AIM, MOVE, CANCEL, FIRE }
const LABELS:=["ГОТОВ","ПОДГОТОВКА","СЕРИЯ","СБРОС КАССЕТЫ","ЗАРЯДКА"]
const SHELL:=4
const SOCKET:=Vector3(0,.43,0)
const TRAY:=Vector3(.343,.484,.248)
var spec:Dictionary
var heavy:=false
var phase:=Phase.READY
var aiming:=false
var valid:=false
var cursor:=Vector3.ZERO
var destination:=Vector3.ZERO
var timer:=0.
var ammo:=0
var remaining:=0
var cycle:=0
var fired:=0
var recoil:=0.
var warning:=0.
var sequence:=0
var last_fx:=-1
var last_sound:=-1

func _init(code:int) -> void:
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

func place(point:Vector3,body:Node3D,yard:bool) -> void:
	var edge:=Yard.EDGE if yard else 40.
	cursor=Vector3(clampf(point.x,-edge,edge),0.,clampf(point.z,-edge,edge))
	if yard: cursor=Yard.on_ground(cursor)
	var distance:=Vector2(cursor.x-body.position.x,cursor.z-body.position.z).length()
	valid=distance>=spec.minimum and distance<=spec.reach and (not yard or Yard.clear(Vector2(cursor.x,cursor.z),.1))

func command(action:int,point:Vector3,r,body:Node3D,authority:=true) -> bool:
	if not point.is_finite() or absf(point.x)>128 or absf(point.z)>128 or r.hp<=0: return false
	if action==Action.CANCEL:
		aiming=false
		return true
	if action==Action.AIM: aiming=true
	if not aiming or action not in [Action.AIM,Action.MOVE,Action.FIRE]: return false
	place(point,body,r.yard)
	if action!=Action.FIRE: return true
	if phase!=Phase.READY or not valid or ammo<1: return false
	var count:=mini(spec.volley,ammo)
	if r.systems.phase==4 or r.attack_delay>0.: return false
	if authority and not r.systems.weapon_load(spec.energy*count,spec.thermal*count): return false
	aiming=false
	if authority:
		destination=cursor
		remaining=count
		cycle+=1
		phase=Phase.PREPARE
		timer=spec.prepare
	return true

# Stop pending launches on breakdown. Already airborne shells stay in Arsenal.
func interrupt() -> void:
	aiming=false
	remaining=0
	if phase in [Phase.PREPARE,Phase.SALVO]:
		phase=Phase.READY
		timer=0.

func step(dt:float,guns,r,body:Node3D,g:Dictionary) -> void:
	if aiming: place(cursor,body,r.yard)
	warning=maxf(0.,warning-dt)
	recoil=maxf(0.,recoil-dt)
	var preparing:=phase in [Phase.PREPARE,Phase.SALVO]
	if preparing or aiming:
		var offset:=body.to_local(destination if preparing else cursor)-Vector3(guns.layout[40].pos)
		g.yaw=rotate_toward(g.yaw,atan2(-offset.x,-offset.z),dt*12.)
		g.pitch=lerpf(1.23,.81,clampf(offset.length()/spec.reach,0.,1.))
	if phase==Phase.READY: return
	timer=maxf(0.,timer-dt)
	if timer>.00001: return
	match phase:
		Phase.PREPARE,Phase.SALVO:
			# The point was committed once. Even a moving target or vehicle
			# cannot redirect the remainder of an already launched salvo.
			var axis:=Basis.from_euler(Vector3(g.pitch,g.yaw,0))*Vector3.FORWARD
			var start:Vector3=body.to_global(guns.layout[40].pos+SOCKET+axis*(.89 if heavy else 1.04))
			fired+=1
			remaining-=1
			ammo-=1
			recoil=.19
			warning=spec.flight
			guns.launch_mine(r,start,destination,spec)
			if remaining>0: phase=Phase.SALVO
			elif ammo>0: phase=Phase.READY
			else: phase=Phase.RELOAD if heavy else Phase.EJECT
		Phase.EJECT: phase=Phase.RELOAD
		Phase.RELOAD:
			ammo=spec.magazine
			phase=Phase.READY
	timer=duration()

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
	tube.position.z=.15*pow(recoil/.19,2.)
	if phase==Phase.PREPARE: tube.position.z-=.076*sin(PI*t)
	if heavy:
		var open:=smoothstep(.04,.31,t)*(1.-smoothstep(.71,.96,t)) if phase==Phase.RELOAD else 0.
		var lift:=smoothstep(.17,.5,t)*(1.-smoothstep(.54,.84,t)) if phase==Phase.RELOAD else 0.
		for side in [-1,1]:
			var plate:=head.get_node("Port" if side<0 else "Starboard") as Node3D
			plate.rotation.z=-side*open*.63
			plate.position.x=side*(.425+.127*open)
		head.get_node("Lift").position.y=.39+lift*.36
		pivot.rotation.x+=open*(1.44-g.pitch)
		tube.position.z+=.14*lift
		return
	var tray:=head.get_node("Cassette") as Node3D
	for i in 3:
		tray.get_child(i).visible=i<ammo or phase==Phase.RELOAD
	if phase==Phase.EJECT:
		if tray.get_meta("cycle",-1)!=cycle:
			tray.set_meta("cycle",cycle)
			tray.set_meta("origin",head.global_transform)
		var origin:Transform3D=tray.get_meta("origin")
		var separation:=Vector3(2.28*t,3.8*t-5.7*t*t,.84*t)
		tray.global_transform=origin*Transform3D(Basis.from_euler(Vector3(t*4.,t*2.,-t*7.)),TRAY+separation)
	else:
		var slide:=1.-smoothstep(.37,.95,t) if phase==Phase.RELOAD else 0.
		tray.position=TRAY+Vector3(.45,.3,0)*slide
		tray.rotation=Vector3(0,0,-.42*slide)
		tray.scale=Vector3.ONE*maxf(.001,1.-slide)
		tray.visible=slide<1.

# Reuse the fifteen extension words allocated to the mutually exclusive roof.
func pack() -> PackedFloat32Array:
	return PackedFloat32Array([ammo,phase,timer,cycle,remaining,int(aiming),int(valid),
		cursor.x,cursor.y,cursor.z,destination.x,destination.y,destination.z,fired,warning])

func unpack(data:PackedFloat32Array,i:int,local:bool) -> void:
	var next_cycle:=int(data[i+3])
	var next_phase:=int(data[i+1])
	if int(data[i+13])<fired or next_cycle<cycle or next_phase<0 or next_phase>Phase.RELOAD: return
	if next_cycle==cycle:
		if phase==Phase.READY and next_phase!=Phase.READY: return
		if next_phase!=Phase.READY and next_phase<phase: return
		if next_phase==phase and int(data[i+13])==fired and data[i+2]>timer+.0001: return
	ammo=int(data[i])
	phase=next_phase
	timer=data[i+2]
	cycle=next_cycle
	remaining=int(data[i+4])
	if not local:
		aiming=data[i+5]>0.
		valid=data[i+6]>0.
		cursor=Vector3(data[i+7],data[i+8],data[i+9])
	destination=Vector3(data[i+10],data[i+11],data[i+12])
	fired=int(data[i+13])
	warning=data[i+14]
	recoil=maxf(0.,.19-(spec.flight-warning))
