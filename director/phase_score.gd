extends Node
## Two voices, with an equal-power crossfade driven by simulation time.
const BLEND := .48
var current := AudioStreamPlayer.new()
var outgoing := AudioStreamPlayer.new()
var fade := 0.
var previous_gain := 0.
var gain := 0.
var active := false

func _ready() -> void:
	for voice: AudioStreamPlayer in [current,outgoing]:
		add_child(voice)
		voice.bus = "Music"

func _change(track: AudioStream, db: float) -> void:
	if current.stream==track and current.playing: return
	outgoing.stop()
	var old := current
	current = outgoing
	outgoing = old
	previous_gain = outgoing.volume_linear
	gain = db_to_linear(db)
	fade = BLEND if outgoing.playing else 0.
	current.stream = track
	current.volume_linear = .001 if fade>0. else gain
	current.play()

func _select_stage(_stage: int) -> void:
	pass

func advance(dt: float, stage: int, paused: bool) -> void:
	if not active: return
	current.stream_paused = paused
	outgoing.stream_paused = paused
	if paused: return
	_select_stage(stage)
	if fade>0.:
		fade = maxf(0.,fade-dt)
		var angle := (1.-fade/BLEND)*PI*.5
		current.volume_linear = gain*sin(angle)
		outgoing.volume_linear = maxf(.001,previous_gain*cos(angle))
		if fade<=0.: outgoing.stop()

func stop() -> void:
	active = false
	fade = 0.
	current.stop()
	outgoing.stop()
