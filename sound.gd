extends Node

const OPTICS := ["seek","tracking","locked","lost"]
const CUES := ["shop","wind","engine","step","pickup","lock","ignition","throttle","brake",
	"crash","damage","burst","pulse","xp","level","choose","menu","buy","success","evac","shield","wave","seat","lift_up","lift_down","hinge","latch","hornet","hammer","blizzard","hail","detonate","selector","servo","mount","chip","cutoff",
	"auto30","shell100","ags","atgm","dragonfire","vasilek","hydraulic","cassette"] + OPTICS
var clips := {}
var engine := AudioStreamPlayer.new()
var room := AudioStreamPlayer.new()
var voices: Array[AudioStreamPlayer3D] = []
var interface_voices: Array[AudioStreamPlayer] = []
var optic_voice:=AudioStreamPlayer.new()
var step_phase := 0.0
var last_speed := 0.0
var impact_delay := 0.0
var random := RandomNumberGenerator.new()

func _ready() -> void:
	for bus: String in ["SFX","Engine","UI","Ambient","Music"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			var index := AudioServer.bus_count-1
			AudioServer.set_bus_name(index,bus)
			AudioServer.set_bus_send(index,"Master")
	for id: String in CUES:
		var path := "res://assets/audio/"+id+".wav"
		var clip: AudioStreamWAV
		if FileAccess.file_exists(path):
			clip = AudioStreamWAV.load_from_buffer(FileAccess.get_file_as_bytes(path))
		else:
			clip = load(path)
		if id in ["shop","wind","engine"]:
			clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
			clip.loop_end = roundi(clip.get_length()*clip.mix_rate)
		clips[id] = clip
	for i in 12:
		var voice := AudioStreamPlayer3D.new()
		add_child(voice)
		voice.unit_size = 5
		voice.max_distance = 36
		voice.bus = "SFX"
		voices.append(voice)
	for i in 6:
		var ui := AudioStreamPlayer.new()
		add_child(ui)
		interface_voices.append(ui)
	add_child(optic_voice)
	optic_voice.bus="UI"
	add_child(room)
	add_child(engine)
	room.bus = "Ambient"
	room.volume_db = -26
	engine.bus = "Engine"
	engine.stream = clips.engine
	engine.volume_db = -23

func cue(id: String, db := -15.0, bus := "UI") -> void:
	# Critical optical state must remain audible during sustained fire.
	if id in OPTICS:
		optic_voice.stream=clips[id]
		optic_voice.volume_db=db
		optic_voice.play()
		return
	for voice in interface_voices:
		if not voice.playing:
			voice.bus = bus
			voice.pitch_scale = random.randf_range(.966,1.034) if bus=="SFX" else 1.
			voice.stream = clips[id]
			voice.volume_db = db+random.randf_range(-1.,.5)
			voice.play()
			return

func at(id: String, pos: Vector3, db := -13.0) -> void:
	for voice in voices:
		if not voice.playing:
			voice.global_position = pos+Vector3.UP*.8
			voice.stream = clips[id]
			voice.pitch_scale = random.randf_range(.91,1.08)
			voice.volume_db = db+random.randf_range(-1.,.5)
			voice.play()
			return

func garage() -> void:
	optic_voice.stop()
	engine.stop()
	for voice in voices:
		voice.stop()
	room.stream = clips.shop
	room.play()
	last_speed = 0

func start() -> void:
	room.stream = clips.wind
	room.play()
	cue("ignition",-13,"Engine")
	engine.play()

func walk(delta: float, actor: CharacterBody3D) -> void:
	step_phase += actor.get_real_velocity().length()*delta
	if step_phase>1.8:
		step_phase = 0
		at("step",actor.position,-25)

func drive(delta: float,speed: float,braking: bool,bump: float) -> void:
	var pace := absf(speed)
	var rpm := .79+pace*.046
	engine.pitch_scale = lerpf(engine.pitch_scale,rpm,1-exp(-delta*6))
	engine.volume_db = -24+pace*.33
	if braking and last_speed>=6 and pace<6:
		cue("brake",-21,"Engine")
	if last_speed<4 and pace>=4:
		cue("throttle",-21,"Engine")
	impact_delay -= delta
	if bump>3 and impact_delay<=0:
		impact_delay = .45
		cue("crash",-12,"SFX")
	last_speed = pace
