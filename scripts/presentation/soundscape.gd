extends Node

const MUSIC: AudioStreamOggVorbis = preload("res://assets/audio/waterside.ogg")
const CONFIRM: AudioStreamWAV = preload("res://assets/audio/confirm.wav")

var enabled := false
var _music := AudioStreamPlayer.new()
var _confirm := AudioStreamPlayer.new()

func _ready() -> void:
	_music.stream = MUSIC
	_music.volume_db = -13.0
	_confirm.stream = CONFIRM
	_confirm.volume_db = -12.0
	add_child(_music)
	add_child(_confirm)
	set_enabled(enabled)

func set_enabled(value: bool) -> void:
	enabled = value
	if not is_node_ready():
		return
	if not enabled:
		_music.stop()
		_confirm.stop()
	elif not _music.playing:
		_music.play()

func cue() -> void:
	if enabled and is_node_ready() and not _confirm.playing:
		_confirm.play()
