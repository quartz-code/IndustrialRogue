extends "res://director/phase_score.gd"
## Workshop 13 stays in reserve. The encounter, not playback time, selects the cue.
const TRACKS := [
	preload("res://assets/audio/workshop13/steps.ogg"),
	preload("res://assets/audio/workshop13/rails.ogg"),
	preload("res://assets/audio/workshop13/blackout.ogg"),
	preload("res://assets/audio/workshop13/runaway.ogg")
]
# Leave space for positional blade sounds during the blackout.
const LEVELS := [-10.,-12.,-14.,-11.]

func start() -> void:
	active = true
	_select_stage(1)

func _select_stage(stage: int) -> void:
	if stage>=1 and stage<=TRACKS.size():
		_change(TRACKS[stage-1],LEVELS[stage-1])
