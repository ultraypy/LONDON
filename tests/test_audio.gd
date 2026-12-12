extends SceneTree

const Soundscape := preload("res://scripts/presentation/soundscape.gd")
var checks := 0
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failed += 1
		push_error(label)

func run() -> void:
	var sound := Soundscape.new()
	root.add_child(sound)
	sound.cue()
	check(not sound._music.playing and not sound._confirm.playing, "Silent on launch")
	check(Soundscape.MUSIC.loop and Soundscape.MUSIC.loop_offset == 0.0, "Seamless repeat")
	check(absf(Soundscape.MUSIC.get_length() - 36.0) < 0.02, "Full music phrase")
	check(absf(Soundscape.CONFIRM.get_length() - 0.26) < 0.02, "Short confirmation")
	check(Soundscape.CONFIRM.loop_mode == AudioStreamWAV.LOOP_DISABLED, "Single cue")
	sound.set_enabled(true)
	check(sound._music.playing and not sound._confirm.playing, "Opt in")
	sound.cue()
	check(sound._confirm.playing, "Cue starts")
	sound.set_enabled(false)
	check(not sound._music.playing and not sound._confirm.playing, "Mute both players")
	sound.set_enabled(true)
	check(sound._music.playing and not sound._confirm.playing, "Re-enable")
	sound.set_enabled(false)
	sound.free()
	# Let the audio mixer release its playback buffers before shutdown.
	await create_timer(0.25).timeout
	print("Audio: ", checks, " checks, ", failed, " failed")
	quit(failed)
