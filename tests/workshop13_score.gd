extends SceneTree

const Sound = preload("res://sound.gd")
const Score = preload("res://director/workshop13_score.gd")
var checks := 0
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func exercise() -> void:
	var sound := Sound.new()
	root.add_child(sound)
	var score := Score.new()
	root.add_child(score)
	score.start()
	check(score.current.bus=="Music" and score.outgoing.bus=="Music","both voices on Music")
	check(score.current.playing and not score.outgoing.playing,"single opening voice")
	for i in 4:
		var stage := i+1
		var old := score.current
		score.advance(.05,stage,false)
		var clip := score.current.stream as AudioStreamOggVorbis
		check(clip==Score.TRACKS[i] and clip.loop,"loop for stage %d"%stage)
		check(absf(clip.get_length()-(26.25 if stage==3 else 30.))<.01,"loop length")
		if stage>1:
			check(score.outgoing==old and old.playing and score.fade>0.,"overlap")
			var remaining := score.fade
			score.advance(2.,stage,true)
			check(old.stream_paused and score.current.stream_paused and score.fade==remaining,"hold both voices")
			score.advance(.6,stage,false)
			check(not old.playing and not score.current.stream_paused,"complete fade")
		check(absf(score.current.volume_db-Score.LEVELS[i])<.01,"target gain")
		var voice := score.current
		voice.seek(clip.get_length()-.06)
		await create_timer(.25).timeout
		check(voice.playing and voice.get_playback_position()<1.,"wrap without changing phase")
		score.advance(.1,stage,false)
		check(voice==score.current and score.fade==0.,"no restart")
	score.stop()
	score.start()
	score.advance(.02,4,false)
	check(score.current.stream==Score.TRACKS[3] and score.outgoing.playing,"skip straight to finale")
	score.stop()
	score.advance(.1,2,false)
	check(not score.current.playing and not score.outgoing.playing,"stop during transition")
	score.queue_free()
	sound.queue_free()
	# Let the mixer retire stopped Ogg playbacks before freeing the audio server.
	await create_timer(.48).timeout
	print("WORKSHOP13_SCORE checks=",checks," failed=",failures)
	quit(int(failures>0))
