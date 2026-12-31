extends Node
## Crossfade the two existing voices on simulation time. Never restart a loop
## if a long phase I already reached the pursuit cue naturally.
const OPENING := preload("res://assets/audio/director.mp3")
const HUNT := preload("res://assets/audio/pursuit.ogg")
const RUSH := preload("res://assets/audio/overdrive.ogg")
const VECTOR := [preload("res://assets/audio/kv_roll.ogg"),preload("res://assets/audio/kv_flight.ogg"),
	preload("res://assets/audio/kv_touch.ogg")]
const LIGHTNING := [preload("res://assets/audio/sh_step.ogg"),preload("res://assets/audio/sh_sling.ogg"),
	preload("res://assets/audio/sh_bolt.ogg")]
const LIGHTNING_DB := [-9.5,-10.5,-11.2]
enum Setlist { STANDARD, VECTOR, LIGHTNING }
var setlist := Setlist.STANDARD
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
		voice.finished.connect(_finished.bind(voice))

func runway() -> void:
	setlist = Setlist.VECTOR
	active = true
	_change(VECTOR[0],-10.)

func sprint() -> void:
	setlist = Setlist.LIGHTNING
	active = true
	_change(LIGHTNING[0],LIGHTNING_DB[0])

func duel() -> void:
	setlist = Setlist.STANDARD
	active = true
	_change(HUNT,-6.)

func start() -> void:
	setlist = Setlist.STANDARD
	active = true
	_change(OPENING,-11.)

func _finished(voice: AudioStreamPlayer) -> void:
	if active and voice==current and voice.stream==OPENING:
		_change(HUNT,-6.)

func _change(track: AudioStream, db: float, start_at := 0.) -> void:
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
	current.play(start_at)

func advance(dt: float, stage: int, paused: bool) -> void:
	if not active: return
	current.stream_paused = paused
	outgoing.stream_paused = paused
	if paused: return
	if setlist==Setlist.LIGHTNING:
		if current.stream!=LIGHTNING[stage-1]:
			# Keep both drum parts on the same beat during the crossfade.
			var source := current.stream as AudioStreamOggVorbis
			var elapsed := maxf(0.,current.get_playback_position()-source.loop_offset)
			var bar := source.bar_beats*60./source.bpm
			_change(LIGHTNING[stage-1],LIGHTNING_DB[stage-1],fmod(elapsed,bar))
	elif setlist==Setlist.VECTOR:
		_change(VECTOR[stage-1],[-10.,-11.,-12.][stage-1])
	elif stage==3: _change(RUSH,-11.5)
	elif stage==2: _change(HUNT,-6.)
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

func runway_win() -> void:
	# A single coda. The loop controller is already stopped at settlement.
	_change(preload("res://assets/audio/kv_win.ogg"),-12.)

func sprint_win() -> void:
	_change(preload("res://assets/audio/sh_stop.ogg"),-9.)
