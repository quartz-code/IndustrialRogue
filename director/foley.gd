extends Node3D
## Separate from garage and player voices. The whole yard fits inside earshot.
const CLIPS := {
	"claw": preload("res://assets/audio/trial/claw.wav"),
	"corridor": preload("res://assets/audio/trial/corridor.wav"),
	"dash": preload("res://assets/audio/trial/dash.wav"),
	"feint": preload("res://assets/audio/trial/feint.wav"),
	"howitzer": preload("res://assets/audio/trial/howitzer.wav"),
	"land": preload("res://assets/audio/trial/land.wav"),
	"march": preload("res://assets/audio/trial/march.wav"),
	"mine_blast": preload("res://assets/audio/trial/mine_blast.wav"),
	"mines": preload("res://assets/audio/trial/mines.wav"),
	"orb": preload("res://assets/audio/trial/orb.wav"),
	"plough": preload("res://assets/audio/trial/plough.wav"),
	"pounce": preload("res://assets/audio/trial/pounce.wav"),
	"press": preload("res://assets/audio/trial/press.wav"),
	"press_lock": preload("res://assets/audio/trial/press_lock.wav"),
	"quartz": preload("res://assets/audio/trial/quartz.wav"),
	"ram": preload("res://assets/audio/trial/ram.wav"),
	"relay": preload("res://assets/audio/trial/relay.wav"),
	"salvo": preload("res://assets/audio/trial/salvo.wav"),
	"scrap": preload("res://assets/audio/trial/scrap.wav"),
	"shear": preload("res://assets/audio/trial/shear.wav"),
	"shield": preload("res://assets/audio/trial/shield.wav"),
	"tail": preload("res://assets/audio/trial/tail.wav"),
	"wall": preload("res://assets/audio/trial/wall.wav"),
}
const LIMIT := 10
var voices: Array[AudioStreamPlayer3D] = []
signal played(id: String)
var paused := false
var next := 0

func _ready() -> void:
	for i in LIMIT:
		var voice := AudioStreamPlayer3D.new()
		add_child(voice)
		voice.bus = "SFX"
		voice.unit_size = 24.
		voice.max_distance = 152.
		voice.max_db = -6.
		voices.append(voice)

func at(id: String, point: Vector3, db: float) -> void:
	if paused: return
	var voice := voices[next]
	for i in LIMIT:
		var candidate := voices[(next+i)%LIMIT]
		if not candidate.playing:
			voice = candidate
			break
	next = (voice.get_index()+1)%LIMIT
	voice.stop()
	voice.global_position = point
	voice.stream = CLIPS[id]
	voice.volume_db = db
	voice.play()
	played.emit(id)

func pause(value: bool) -> void:
	if paused==value: return
	paused = value
	for voice in voices: voice.stream_paused = value

func stop() -> void:
	for voice in voices: voice.stop()
