extends SceneTree

const Game = preload("res://main.gd")
const Cards = preload("res://upgrades.gd")
var failures := 0

func _initialize() -> void:
	call_deferred("verify")

func expect(ok: bool, label: String) -> void:
	if ok:
		print("OK  ",label)
	else:
		failures += 1
		push_error(label)

func verify() -> void:
	var game: Game = preload("res://main.tscn").instantiate()
	var prefix := "user://settings-test-%d"%Time.get_ticks_usec()
	game.profile.path = prefix+".save"
	game.prefs.path = prefix+".cfg"
	root.add_child(game)
	await process_frame
	game.change_setting("volume",0)
	game.change_setting("fov",120)
	game.change_setting("shake",-2)
	game.change_setting("sensitivity",1.3)
	game.change_setting("quality",0)
	expect(AudioServer.is_bus_mute(0) and not game.sun.shadow_enabled and not game.world.get_node("BayLight").shadow_enabled,"low quality and mute")
	var saved := Game.Preferences.new()
	saved.path = game.prefs.path
	saved.restore()
	expect(saved.values==game.prefs.values and saved.values.fov==90 and saved.values.shake==0,"settings roundtrip and bounds")
	for bus in ["Engine","Ambient","UI","SFX","Music"]:
		expect(AudioServer.get_bus_index(bus)>0,bus)
	var sound := game.sound
	expect(sound.clips.size()==37 and sound.clips.has_all(["hornet","hammer","blizzard","hail","detonate","servo","mount","chip","cutoff","selector"]) and sound.room.playing,"workshop audio")
	for clip: AudioStreamWAV in sound.clips.values():
		if clip.get_length()<=0:
			push_error("empty clip")
			failures += 1
	game.board()
	expect(sound.engine.playing and sound.engine.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"engine loop")
	var slots: Array[int] = [0,1]
	expect(is_equal_approx(Cards.improved(Cards.Kind.DRIVE,0,0,slots),.1875),"turbine synergy")
	expect(is_equal_approx(Cards.improved(Cards.Kind.EXPERIENCE,0,0,slots),.25),"magnet synergy")
	slots[0] = 2
	expect(Cards.improved(Cards.Kind.REPAIR,0,0,slots)==3,"shield synergy")
	await create_timer(.25).timeout
	game.queue_free()
	await create_timer(.17).timeout
	quit(int(failures>0))
