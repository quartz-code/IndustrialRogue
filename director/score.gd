extends "res://director/phase_score.gd"
## Never restart a loop if phase I already reached the pursuit cue naturally.
const OPENING := preload("res://assets/audio/director.mp3")
const HUNT := preload("res://assets/audio/pursuit.ogg")
const RUSH := preload("res://assets/audio/overdrive.ogg")

func _ready() -> void:
	super._ready()
	for voice: AudioStreamPlayer in [current,outgoing]:
		voice.finished.connect(_finished.bind(voice))

func duel() -> void:
	active = true
	_change(HUNT,-6.)

func start() -> void:
	active = true
	_change(OPENING,-11.)

func _finished(voice: AudioStreamPlayer) -> void:
	if active and voice==current and voice.stream==OPENING:
		_change(HUNT,-6.)

func _select_stage(stage: int) -> void:
	if stage==3: _change(RUSH,-11.5)
	elif stage==2: _change(HUNT,-6.)
