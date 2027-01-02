extends Node

const Spec=preload("res://net/spec.gd")
const Driver=preload("res://net/driver.gd")
const Run=Driver.Run
const Targeting=preload("res://targeting.gd")
enum Phase { WORKSHOP, PREPARING, LOADING, COUNTDOWN, COMBAT, RESULTS, RETURNING }
var phase:=Phase.WORKSHOP
var uid:=""
var s
var game
var host:=false
var me:int
var deadline:=0
var loaded:Dictionary={}
var crew:Dictionary={}
var own:Driver
var countdown:=0.
const Yard=preload("res://models/scrapyard.gd")
var arena:Node3D
var tick:=0
var input_seq:=0
var ack:=0
var last_keys:=-1
var sent_at:=0.
var override_keys:=-1
var saved:=false
var summary:Dictionary={}
var confirmed:Dictionary={}
var watching:=0
var overlay:Control

func setup(session,owner_game) -> void:
	s=session
	game=owner_game
	me=s.local_id
	host=me==1
	s.changed.connect(roster_changed)

func roster_changed() -> void:
	if not host or phase==Phase.WORKSHOP: return
	if phase in [Phase.PREPARING,Phase.LOADING,Phase.COUNTDOWN]:
		if s.members.size()!=expected: return_home(true)
		return
	if phase==Phase.RESULTS:
		show_results()
		return
	for d:Driver in crew.values():
		if not s.members.has(d.id) and not d.left:
			d.left=true
			d.body.hide()
			d.command=0
			d.run.guns.cancel_requests()
			if d.run.guns.has_module(): d.run.guns.clear_lock()
			d.run.guns.rockets.clear()
			d.picking=0.
			d.run.offers.clear()
			d.run.pending=0
			send("departed",[uid,d.id])
	check_choices()

func send(method:String,args:Array) -> void:
	if not host or s.stopping: return
	for id in s.members:
		if id!=1 and s.connected(id): callv("rpc_id",[id,method]+args)

@rpc("authority","reliable")
func departed(key:String,id:int) -> void:
	if key==uid and crew.has(id):
		crew[id].left=true
		crew[id].body.hide()

var expected:=0
func start() -> void:
	if not host or phase!=Phase.WORKSHOP or not game.cooperative.all_ready() or s.stopping: return
	for member:Dictionary in s.members.values():
		if member.busy or not Spec.available(member.car): return
	expected=s.members.size()
	var key:=Crypto.new().generate_random_bytes(16).hex_encode()
	send("prepare",[key])
	prepare(key)

@rpc("authority","reliable")
func prepare(key:String) -> void:
	if phase!=Phase.WORKSHOP or key.length()!=32 or not key.is_valid_hex_number(): return
	var w=game.cooperative
	var m:Dictionary=s.members[me]
	var allowed:bool=m.ready and m.rev==s.sequence and m.car==Spec.snapshot(game.profile,w.cabin) and not game.assembly.busy() and not game.hood_busy and not game.lift.busy() and game.mode in [game.Mode.LOBBY,game.Mode.SHOP,game.Mode.SEATED]
	uid=key
	if not allowed:
		if host: return_home(true)
		else: loaded_peer.rpc_id(1,key,false)
		return
	phase=Phase.PREPARING
	deadline=Time.get_ticks_msec()+15000
	loaded.clear()
	confirmed.clear()
	summary.clear()
	saved=false
	input_seq=0
	ack=0
	tick=0
	last_keys=-1
	sent_at=0.
	w.set_process(false)
	w.banner.hide()
	game.hud.menu("ПОДГОТОВКА   /   ЭКИПАЖ В СБОРЕ")
	game.mode=game.Mode.LOBBY
	print("COOP preparing ",me)
	build.call_deferred(key)

func build(key:String) -> void:
	if phase!=Phase.PREPARING or uid!=key or s.stopping: return
	phase=Phase.LOADING
	game.cooperative.banner.queue_free()
	game.cooperative.free()
	game.cooperative=null
	game.clear_world()
	game.hud.menu("ЗАГРУЗКА   /   СВАЛКА 07")
	game.sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	game.sun.directional_shadow_max_distance=68
	game.sun.light_color=Color("ffe6be")
	game.sun.light_energy=.78
	arena=game.world
	game.art.arena(arena)
	await get_tree().process_frame
	if phase!=Phase.LOADING or uid!=key or s.stopping: return
	for id in s.members:
		var d:=Driver.new()
		d.setup(arena,id,s.members[id],id==me)
		d.run.yard=true
		crew[id]=d
	own=crew[me]
	game.actor=own.body
	game.run=own.run
	game.handling=own.drive
	game.camera=Camera3D.new()
	game.actor.add_child(game.camera)
	game.camera.fov=game.prefs.values.fov
	game.camera.set_cull_mask_value(2,false)
	game.camera.position=own.drive.eye
	game.art.cockpit(game.camera)
	Spec.Coat.apply(game.camera,own.model,own.paint)
	game.fx=game.Fx.new()
	arena.add_child(game.fx)
	game.sound.start()
	game.hud.menu("СВЯЗЬ   /   ОЖИДАНИЕ СОЮЗНИКОВ")
	init_battle()
	if host: acknowledge(1,true)
	else: loaded_peer.rpc_id(1,key,true)

@rpc("any_peer","reliable")
func loaded_peer(key:String,ok:bool) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if host and uid==key and s.allowed(id,"load",4): acknowledge(id,ok)

func acknowledge(id:int,ok:bool) -> void:
	if phase not in [Phase.PREPARING,Phase.LOADING]: return
	if not ok:
		return_home(true)
		return
	loaded[id]=true
	if loaded.size()==expected:
		send("launch_count",[uid])
		launch_count(uid)

@rpc("authority","reliable")
func launch_count(key:String) -> void:
	if uid!=key or phase!=Phase.LOADING or not own: return
	phase=Phase.COUNTDOWN
	countdown=3.
	game.resume(game.Mode.FIGHT)
	print("COOP countdown ",crew.size())

func return_home(failed:=false) -> void:
	if not host: return
	send("home",[uid,failed])
	home(uid,failed)

@rpc("authority","reliable")
func home(key:String,failed:bool) -> void:
	if uid!=key or (not failed and phase!=Phase.RESULTS): return
	var untouched:=phase==Phase.WORKSHOP
	phase=Phase.RETURNING
	if is_instance_valid(overlay): overlay.free()
	overlay=null
	if not untouched:
		game.hud.menu("")
		game.hud.hide_battle()
	game.run=null
	crew.clear()
	own=null
	arena=null
	watching=0
	reset_battle()
	for m:Dictionary in s.members.values():
		m.ready=false
		m.busy=false
		if not failed: m.car.cabin=false
		m.pos=Vector3(2.44,0,4.35)
		m.velocity=Vector3.ZERO
		m.look=Vector2(.568,-.113)
	s.last_pose.clear()
	phase=Phase.WORKSHOP
	if not game.cooperative:
		game.garage()
		game.cooperative.toggle()
	else:
		game.cooperative.set_process(true)
		if not untouched:
			game.cooperative.panel=false
			game.resume(game.Mode.SEATED if game.cooperative.cabin else game.Mode.SHOP)
		game.cooperative.sync()
	if failed: game.hud.note("Выезд отменён   /   Проверьте готовность и соединение")
	print("COOP workshop ",me)

var drafting:=false

func check_choices() -> void:
	if drafting and not crew.values().any(func(d): return d.active() and d.picking>0):
		freeze_cards(false)

func freeze_cards(value:bool) -> void:
	if drafting==value: return
	send("card_pause",[uid,value])
	card_pause(uid,value)

@rpc("authority","reliable")
func card_pause(key:String,value:bool) -> void:
	if key!=uid or phase!=Phase.COMBAT: return
	drafting=value
	own.run.guns.taps=0
	last_keys=-1
	for d:Driver in crew.values():
		d.command=0
		d.fire_edges=0
		d.run.guns.cancel_requests()
	if paused and value:
		paused=false
		game.resume(game.Mode.FIGHT)
	if overlay: overlay.queue_redraw()

func _physics_process(dt:float) -> void:
	if not s or s.stopping or phase==Phase.WORKSHOP: return
	if phase in [Phase.PREPARING,Phase.LOADING]:
		if host and Time.get_ticks_msec()>deadline: return_home(true)
		return
	if phase==Phase.COUNTDOWN:
		countdown=maxf(0.,countdown-dt)
		if host and countdown<=0:
			send("go",[uid])
			go(uid)
	elif phase==Phase.COMBAT and not drafting:
		controls(dt)
		if host: simulate(dt)
		if phase!=Phase.COMBAT or drafting: return
		visuals(dt)
	if overlay: overlay.queue_redraw()

@rpc("authority","reliable")
func go(key:String) -> void:
	if key!=uid or phase!=Phase.COUNTDOWN: return
	phase=Phase.COMBAT
	countdown=0.
	game.view.center(own.run.guns)
	game.hud.note("V   Вид камеры    •    C   Вперёд")
	print("COOP combat ",me)

func controls(dt:float) -> void:
	var keys:=0
	if game.mode==game.Mode.FIGHT and own.active() and own.picking<=0:
		var bit:=1
		for key in [KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE,KEY_E]:
			if Input.is_physical_key_pressed(key): keys|=bit
			bit<<=1
		var mortar:=own.run.guns.mortar
		if not host and mortar and mortar.aiming:
			mortar.place(mortar.cursor,own.body,own.run.yard)
			cursor_delay-=dt
			if cursor_delay<=0. and not mortar.cursor.is_equal_approx(sent_cursor):
				cursor_delay=.09
				sent_cursor=mortar.cursor
				mortar_command(Mortar.Action.MOVE,sent_cursor)
		keys|=game.buttons()<<6
		if override_keys>=0: keys=override_keys
	else: keys=16
	own.command=keys
	own.stale=0.
	if host: return
	sent_at-=dt
	if keys!=last_keys or sent_at<=0:
		input_seq+=1
		last_keys=keys
		sent_at=.05
		steer.rpc_id(1,uid,input_seq,keys,own.run.guns.look,own.run.guns.boom)
	own.move(dt,true)

@rpc("any_peer","call_remote","unreliable_ordered",2)
func steer(key:String,seq:int,keys:int,aim:Vector2,boom:float) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if not host or phase!=Phase.COMBAT or key!=uid or not crew.has(id) or not s.allowed(id,"drive",60): return
	var d:Driver=crew[id]
	if drafting or seq<=d.seq or seq>d.seq+1024 or keys<0 or keys>511 or not valid_aim(aim,boom): return
	if (keys&256)!=0 and not d.run.guns.special_roof(): return
	# The press and release of a quick click can arrive within the same host step.
	if d.active(): d.fire_edges|=((keys & ~d.command)>>6)&7
	d.run.guns.look=aim
	d.run.guns.boom=boom
	d.seq=seq
	d.command=keys
	d.stale=0.

static func valid_aim(aim:Vector2,boom:float) -> bool:
	return aim.is_finite() and absf(aim.x)<=PI+.001 and absf(aim.y)<=.93 and is_finite(boom) and boom>=0 and boom<=12.01

# A press acknowledges only a ready lock actually seen by this driver.
# An early second tap must not become a launch while its packet is in flight.
func atgm_command(cancel:bool) -> void:
	if phase!=Phase.COMBAT or drafting or paused or not own.active() or own.picking>0: return
	var guns:=own.run.guns
	if not guns.has_module(): return
	if host:
		guns.atgm_command(cancel)
		return
	var roof:=guns.stations[0]
	var seen:int=roof.lock_id if roof.lock_state==Targeting.State.READY else 0
	request_atgm.rpc_id(1,uid,-1 if cancel else seen,input_seq,guns.look,guns.boom)

@rpc("any_peer","reliable")
func request_atgm(key:String,seen:int,seq:int,aim:Vector2,boom:float) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if not host or key!=uid or phase!=Phase.COMBAT or drafting or not crew.has(id) or not s.allowed(id,"atgm",10): return
	var d:Driver=crew[id]
	if not d.active() or d.picking>0 or not d.run.guns.has_module(): return
	if seen < -1 or seq<0 or seq>d.seq+1024 or not valid_aim(aim,boom): return
	var roof:=d.run.guns.stations[0]
	if seen>=0:
		if seen>0 and (roof.lock_state!=Targeting.State.READY or roof.lock_id!=seen): return
		if seen==0 and roof.lock_state==Targeting.State.READY: return
		# Don't rewind a more recent camera update received on channel 2.
		if seq>=d.seq:
			d.run.guns.look=aim
			d.run.guns.boom=boom
	d.run.guns.atgm_command(seen<0)

func visuals(dt:float) -> void:
	if not host:
		replicas.animate(dt,own.body.position)
		replicas.advance_rounds(dt,crew)
		for bot in replicas.bots.values():
			for vehicle:Driver in crew.values():
				if not vehicle.left: bot.separate(vehicle.body)
	for d:Driver in crew.values():
		if d.left: continue
		if not host and d!=own: d.interpolate(dt)
		d.model.generator.animate(d.body,dt,d.drive.speed,d.drive.steer)
		d.run.guns.pose(d.body,dt)
		if d.run.guns.special_roof(): game.fx.projectiles(d.run.guns.rockets)
		if d.run.guns.mortar: game.mortar_effects(d.run,d.body,d==own)
		d.show_damage()
	var r:=own.run
	game.weapon_audio(dt)
	game.hud.battle(r,own.body)
	game.sound.drive(dt,own.drive.speed,own.command&16!=0,own.drive.bump)
	game.fx.tick(dt,own.body,own.drive.speed)
	if watching:
		if not crew[watching].active(): watch_next()
		var target:Node3D=crew[watching].body
		game.camera.position=(target.position+target.basis.z*6.).clampf(-Yard.EDGE,Yard.EDGE)+Vector3.UP*4.
		game.camera.look_at(target.position+Vector3.UP*.9-target.basis.z*3.)
	else:
		own.drive.view(dt,game.camera,game.prefs.values.shake)
		game.view.update(dt,own.body,game.camera,r.guns,game.prefs.values.shake)
	game.Vehicle.instruments(game.camera,dt,own.drive.speed,float(r.hp)/r.max_hp,float(r.xp)/r.need,r.safe_drive>0,r.reloads[1]>r.durations[1]-.5,r.safe>r.immunity-.24)

var snapshot_count:=0
var max_payload:=0
var last_frame:=-1
func broadcast() -> void:
	var r:=own.run
	var f:=PackedFloat32Array([tick,r.seconds,r.xp,r.need,r.level,r.team_credits])
	for d:Driver in crew.values(): f.append_array(d.pack())
	snapshot_count+=1
	max_payload=maxi(max_payload,f.size()*4)
	send("frame",[uid,f])

@rpc("authority","call_remote","unreliable_ordered",3)
func frame(key:String,f:PackedFloat32Array) -> void:
	if drafting or phase!=Phase.COMBAT or key!=uid or f.size()!=6+crew.size()*Driver.STRIDE or f[0]<=last_frame: return
	for v in f:
		if not is_finite(v) or absf(v)>1.e15: return
	if f[1]<0 or f[3]<1 or f[4]<1: return
	for i in range(6,f.size(),Driver.STRIDE):
		if f[i+11]<0 or f[i+11]>4 or f[i+8]<1 or absf(f[i+2])>Yard.LIMIT or absf(f[i+3])>Yard.LIMIT: return
		if f[i+46]<0 or f[i+46]>Targeting.State.EMPTY or f[i+47]<0 or f[i+47]>1: return
	last_frame=int(f[0])
	snapshot_count+=1
	var lag:=clampf(s.peer.get_peer(1).get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)*.0005,0,.12)
	for i in range(6,f.size(),Driver.STRIDE):
		for d:Driver in crew.values():
			if d.slot!=int(f[i]): continue
			d.unpack(f,i,d==own,lag)
			if d==own: ack=d.seq
			d.run.seconds=f[1]
			d.run.xp=int(f[2])
			d.run.need=int(f[3])
			d.run.level=int(f[4])
			d.run.team_credits=int(f[5])

const Battle=preload("res://net/battle.gd")
const Replicas=preload("res://net/replicas.gd")
var sim:Battle
var replicas:Replicas
var field:Run
var displayed:=0
var paused:=false
var next_pick:=0

func init_battle() -> void:
	bursts.clear()
	last_frame=-1
	snapshot_count=0
	displayed=0
	paused=false
	drafting=false
	overlay=preload("res://ui/crew.gd").new()
	game.hud.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	overlay.battle=self
	field=Run.new()
	arena.add_child(field)
	field.yard=true
	field.supplies(false,0)
	replicas=Replicas.new(field)
	field.warning.connect(game.enemy_warning)
	game.watch_boss(field)
	field.spark.connect(game.weapon_hit)
	if host:
		sim=Battle.new()
		arena.add_child(sim)
		sim.setup(self)

func reset_battle() -> void:
	sim=null
	field=null
	replicas=null
	override_keys=-1

func simulate(dt:float) -> void:
	tick+=1
	sim.step(dt)
	if phase==Phase.COMBAT and tick%3==0:
		broadcast()
		if not bursts.is_empty():
			for offset in range(0,bursts.size(),96):
				send("salvo",[uid,bursts.slice(offset,offset+96)])
			bursts=PackedFloat32Array()
		replicas.sync(self)

@rpc("authority","reliable")
func inventory(key:String,state:int,changes:PackedInt32Array) -> void:
	if key==uid and phase==Phase.COMBAT: replicas.change(state,changes)

@rpc("authority","call_remote","unreliable_ordered",4)
func positions(key:String,bots:PackedInt32Array,gears:PackedInt32Array) -> void:
	if key==uid and phase==Phase.COMBAT and not drafting: replicas.update(bots,gears)

@rpc("authority","call_remote","unreliable_ordered",5)
func projectiles(key:String,stamp:int,data:PackedFloat32Array) -> void:
	if key==uid and phase==Phase.COMBAT and not drafting: replicas.receive_rounds(stamp,data,crew)

func effect(kind:int,id:int,a:Vector3,b:Vector3) -> void:
	send("show_effect",[uid,kind,id,a,b])
	show_effect(uid,kind,id,a,b)

@rpc("authority","reliable")
func show_effect(key:String,kind:int,id:int,a:Vector3,b:Vector3) -> void:
	if key!=uid or phase!=Phase.COMBAT or not crew.has(id) or not a.is_finite() or not b.is_finite(): return
	match kind:
		0:
			game.fx.strike(a,b)
			game.sound.at("pulse",b,-20)
		1:
			game.fx.blast(a)
			game.sound.at("burst",a)
		2,3:
			game.fx.ability(kind-2,a,id==me)
			game.sound.at("shield" if kind==2 else "wave",a,-13)
		4: game.enemy_hit(a,id==me)
		5: game.sound.cue("xp",-22)
		6: game.detonate(a)

func notice(id:int,text:String) -> void:
	if id==0: send("note",[uid,text])
	elif id!=1: note.rpc_id(id,uid,text)
	if id in [0,1]: game.hud.note(text)

@rpc("authority","reliable")
func note(key:String,text:String) -> void:
	if key==uid and phase==Phase.COMBAT and text.length()<=80: game.hud.note(text)

func key_pressed(key:int) -> void:
	if phase!=Phase.COMBAT: return
	if drafting and own.picking<=0: return
	if key==KEY_ESCAPE and not drafting:
		if not paused and own.run.guns.mortar and own.run.guns.mortar.aiming:
			mortar_command(Mortar.Action.CANCEL,Vector3.ZERO)
		paused=not paused
		if paused:
			own.run.guns.cancel_requests()
			own.fire_edges=0
			game.mode=game.Mode.PAUSE
			Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
			game.hud.menu("ПАУЗА   /   СЕТЕВОЙ БОЙ ПРОДОЛЖАЕТСЯ")
			if host: game.hud.button("Эвакуация экипажа",-166,85,332,evacuate)
			game.hud.button("Продолжить",-166,-55,332,key_pressed.bind(KEY_ESCAPE))
			game.hud.button("Завершить сессию" if host else "Покинуть комнату",-166,15,332,game.leave_session.emit)
		else:
			displayed=0
			game.resume(game.Mode.FIGHT)
			present()
		return
	if paused: return
	if not own.active():
		if key in [KEY_TAB,KEY_SPACE]: watch_next()
		return
	if own.picking<=0 and game.weapon_key(key): return
	if own.picking>0:
		if key==KEY_R: pick(-1,own.run.generation)
		elif key>=KEY_1 and key<=KEY_3: pick(key-KEY_1,own.run.generation)
	elif key in [KEY_Q,KEY_F]:
		request(3 if key==KEY_Q else 4,0)

func pick(index:int,token:int) -> void:
	if index in [-1,0,1,2] and Time.get_ticks_msec()>=next_pick and own.picking>0:
		next_pick=Time.get_ticks_msec()+180
		request(index,token)

func request(index:int,token:int) -> void:
	if host: act(1,index,token)
	else: action.rpc_id(1,uid,index,token)

@rpc("any_peer","reliable")
func action(key:String,index:int,token:int) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if host and uid==key and s.allowed(id,"action",12): act(id,index,token)

func act(id:int,index:int,token:int) -> void:
	if phase!=Phase.COMBAT or not crew.has(id): return
	var d:Driver=crew[id]
	if not d.active(): return
	if index in [3,4]:
		if not drafting and d.run.use_ability(index-3,d.body.position):
			effect(index-1,id,d.body.position,d.body.position)
	elif index in [-1,0,1,2]: sim.choose(d,index,token)

func cards_changed(d:Driver) -> void:
	var r:=d.run
	if d==own:
		present()
		return
	deal.rpc_id(d.id,uid,r.generation,r.pending,r.level,r.rerolls,d.picking,r.offers,r.rarities,r.ranks,[r.power,r.cooldown,r.radius,r.max_hp,r.reach,r.immunity,r.salvage,r.recovery,r.bonus_xp])

@rpc("authority","reliable")
func deal(key:String,token:int,pending:int,level:int,rerolls:int,time:float,offers:Array,tiers:Array,ranks:Array,stats:Array) -> void:
	if key!=uid or phase!=Phase.COMBAT or not own or token<own.run.generation or pending<0 or level<1 or time<0 or time>10 or not is_finite(time): return
	if offers.size() not in [0,3] or tiers.size()!=3 or ranks.size()!=own.run.ranks.size() or stats.size()!=9: return
	for v in offers:
		if not v is int or v<0 or v>=ranks.size(): return
	for v in tiers:
		if not v is int or v<0 or v>=Run.RARITY.size(): return
	for v in ranks:
		if not v is int or v<0 or v>level: return
	for v in stats:
		if typeof(v) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(v) or v<0 or v>10000+level*100: return
	if stats[1]<=0 or stats[3]<=0: return
	var r:=own.run
	r.generation=token
	r.pending=pending
	r.level=level
	r.rerolls=rerolls
	own.picking=time
	r.offers.assign(offers)
	r.rarities.assign(tiers)
	r.ranks.assign(ranks)
	var names:=["power","cooldown","radius","max_hp","reach","immunity","salvage","recovery","bonus_xp"]
	for i in names.size(): r.set(names[i],stats[i])
	present()

func present() -> void:
	if paused: return
	if own.run.offers.is_empty():
		displayed=0
		game.resume(game.Mode.FIGHT)
	elif displayed!=own.run.generation:
		displayed=own.run.generation
		next_pick=Time.get_ticks_msec()+180
		game.mode=game.Mode.CARDS
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		game.sound.cue("level")
		game.hud.cards(own.run,pick,pick.bind(-1,displayed))
		game.hud.move_child(overlay,-1)

func condition(d:Driver) -> void:
	send("health",[uid,d.id,d.run.hp,d.down])
	health(uid,d.id,d.run.hp,d.down)

@rpc("authority","reliable")
func health(key:String,id:int,hp:int,time:float) -> void:
	if key!=uid or phase!=Phase.COMBAT or not crew.has(id) or hp<0 or hp>10000 or not is_finite(time) or time<0 or time>35: return
	var d:Driver=crew[id]
	d.run.hp=hp
	d.down=time
	if hp==0: game.fx.blast(d.body.position)
	if id==me:
		own.picking=0.
		own.run.offers.clear()
		if not paused: present()
		if hp<=0: watch_next()
		else: watch(0)

func watch_next() -> void:
	var ids:=[]
	for d:Driver in crew.values():
		if d.active() and d!=own: ids.append(d.id)
	if not ids.is_empty(): watch(ids[(ids.find(watching)+1)%ids.size()])

func watch(id:int) -> void:
	watching=id
	var cockpit=game.camera.get_node("InstrumentBinnacle")
	cockpit.visible=id==0
	game.camera.set_cull_mask_value(2,id!=0)
	if id==0:
		game.camera.reparent(own.body,false)
		game.camera.position=own.drive.eye
		game.camera.rotation=Vector3.ZERO
		cockpit.basis=Basis.IDENTITY
	else:
		if game.camera.get_parent()!=arena: game.camera.reparent(arena)



func evacuate() -> void:
	if host and paused and not drafting and phase==Phase.COMBAT and not sim.active().is_empty():
		finish(true)

func finish(win:bool) -> void:
	if phase!=Phase.COMBAT or not host: return
	var rows:=[]
	for d:Driver in crew.values():
		rows.append([d.id,d.run.kills,d.inflicted,d.received,d.rescues,d.distance,roundi(sim.pool) if not d.left else 0,not d.left])
	var data:={win=win,time=field.seconds,level=field.level,kills=sim.kills,rescues=sim.rescues,plan=field.found,rows=rows}
	send("result",[uid,data])
	result(uid,data)

func valid_result(data:Dictionary) -> bool:
	if data.size()!=7 or not data.get("win") is bool or not data.get("plan") is bool or not data.get("time") is float or not is_finite(data.time) or data.time<0: return false
	if not data.get("rows") is Array or data.rows.size()!=crew.size(): return false
	for k in ["kills","level","rescues"]:
		if not data.get(k) is int or data[k]<0 or data[k]>100+int(data.time*60.): return false
	var seen:={}
	var kills:=0
	var rescues:=0
	for row in data.rows:
		if not row is Array or row.size()!=8 or not row[7] is bool: return false
		for i in [0,1,2,3,4,6]:
			if not row[i] is int or row[i]<0 or (i>0 and row[i]>100000+int(data.time*20000.)): return false
		if not row[5] is float or not is_finite(row[5]) or row[5]<0 or row[5]>15000+data.time*100.: return false
		if not crew.has(row[0]) or seen.has(row[0]) or row[6]>data.kills*3: return false
		seen[row[0]]=true
		kills+=row[1]
		rescues+=row[4]
	return data.kills==kills and data.rescues==rescues

@rpc("authority","reliable")
func result(key:String,data:Dictionary) -> void:
	if key!=uid or phase!=Phase.COMBAT or not valid_result(data): return
	phase=Phase.RESULTS
	summary=data
	if host:
		for row in data.rows:
			if row[7] and s.hull_orders.accounts.has(row[0]): s.hull_orders.accounts[row[0]].balance+=row[6]
	game.hud.hide_battle()
	game.sound.garage()
	game.sound.cue("success" if data.win else "evac",-14,"Music")
	overlay.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	print("COOP results ",data.win," seconds=",data.time," kills=",data.kills," level=",data.level)
	save_result()

func save_result() -> void:
	if phase!=Phase.RESULTS: return
	for row in summary.rows:
		if row[0]!=me or not row[7]: continue
		var previous:Dictionary=game.profile.automatic.duplicate()
		game.profile.remember_modes(own.run.guns)
		saved=game.profile.settle(uid,summary.win,row[1],row[6],summary.time,row[5],summary.plan)
		if not saved: game.profile.automatic=previous
		if saved:
			if host: confirmed[1]=true
			else: receipt.rpc_id(1,uid)
	show_results()

@rpc("any_peer","reliable")
func receipt(key:String) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if host and phase==Phase.RESULTS and uid==key and s.members.has(id) and not confirmed.has(id):
		confirmed[id]=true
		show_results()

func can_return() -> bool:
	return host and saved and s.members.keys().all(func(id): return confirmed.has(id))

func leave_results() -> void:
	if phase==Phase.RESULTS and can_return(): return_home()

func show_results() -> void:
	var h=game.hud
	h.menu("")
	var sheet:=preload("res://ui/crew.gd").new()
	sheet.results=true
	sheet.battle=self
	h.place(sheet,-550,-300,1100,600)
	if not saved: h.button("Повторить запись",-351,206,337,save_result)
	elif can_return(): h.button("В мастерскую",-351,206,337,leave_results)
	else: h.button("Ждём экипаж" if host else "Ждём хоста",-351,206,337,func(): pass).disabled=true
	h.button("Завершить сессию" if host else "Покинуть комнату",12,206,337,game.leave_session.emit)

var bursts:=PackedFloat32Array()

func fire_event(slot:int,a:Vector3,b:Vector3,id:int) -> void:
	var d:Driver=crew[id]
	game.fire_visual(slot,a,b,d.run,id==me)
	if slot==0 and d.run.guns.mortar:
		send("mine_flash",[uid,id,d.run.guns.mortar.fired,a,b])
		return
	if slot in [3,4] or (slot==0 and d.run.guns.stations[0].code==21):
		send("launch_projectile",[uid,id,slot,a,b])
		return
	bursts.append_array(PackedFloat32Array([d.slot,slot,a.x,a.y,a.z,b.x,b.y,b.z]))

@rpc("authority","reliable")
func launch_projectile(key:String,id:int,slot:int,a:Vector3,b:Vector3) -> void:
	if key!=uid or phase!=Phase.COMBAT or not crew.has(id) or not a.is_finite() or not b.is_finite(): return
	var d:Driver=crew[id]
	if d.left: return
	if (slot==0 and d.run.guns.stations[0].code==21) or (slot in [3,4] and d.run.guns.has_module()):
		game.fire_visual(slot,a,b,d.run,id==me)

@rpc("authority","call_remote","unreliable_ordered",6)
func salvo(key:String,data:PackedFloat32Array) -> void:
	if key!=uid or phase!=Phase.COMBAT or data.size()>96 or data.size()%8: return
	for val in data:
		if not is_finite(val) or absf(val)>180: return
	for i in range(0,data.size(),8):
		var slot:=int(data[i+1])
		if slot<0 or slot>2: return
		for d:Driver in crew.values():
			if d.slot==int(data[i]) and not d.left and not (slot==0 and d.run.guns.mortar):
				game.fire_visual(slot,Vector3(data[i+2],data[i+3],data[i+4]),Vector3(data[i+5],data[i+6],data[i+7]),d.run,d==own)

@rpc("any_peer","reliable")
func switch_mode(key:String,slot:int) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if not host or key!=uid or phase!=Phase.COMBAT or not crew.has(id) or not s.allowed(id,"switch",5): return
	var d:Driver=crew[id]
	if d.active() and not drafting: d.run.guns.toggle(slot)

const Mortar=preload("res://mortar.gd")
var cursor_delay:=0.
var sent_cursor:=Vector3.INF

func mortar_command(action:int,point:Vector3) -> bool:
	if phase!=Phase.COMBAT or paused or drafting or not own.active() or own.picking>0.: return false
	var m:=own.run.guns.mortar
	if not m or not m.command(action,point,own.run,own.body,host): return false
	if not host:
		m.sequence+=1
		request_mortar.rpc_id(1,uid,m.sequence,action,point)
	return true

@rpc("any_peer","reliable")
func request_mortar(key:String,serial:int,action:int,point:Vector3) -> void:
	var id:=multiplayer.get_remote_sender_id()
	if not host or key!=uid or phase!=Phase.COMBAT or drafting or not crew.has(id): return
	var d:Driver=crew[id]
	var m:=d.run.guns.mortar
	if not m or not d.active() or d.picking>0 or serial<=m.sequence or not s.allowed(id,"mortar",25): return
	m.sequence=serial
	if not m.command(action,point,d.run,d.body) and action==Mortar.Action.FIRE:
		m.aiming=false
		notice(id,"Миномёт • выстрел отклонён. Проверьте дальность и готовность.")

@rpc("authority","reliable")
func mine_flash(key:String,id:int,serial:int,a:Vector3,b:Vector3) -> void:
	if key!=uid or phase!=Phase.COMBAT or not crew.has(id) or not a.is_finite() or not b.is_finite(): return
	var d:Driver=crew[id]
	var m:=d.run.guns.mortar
	if d.left or not m or serial<=m.last_fx: return
	m.last_fx=serial
	game.fire_visual(0,a,b,d.run,id==me)
