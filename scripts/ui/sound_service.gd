class_name SoundService
extends Node
## Central audio player for tactile UI sound effects (button clicks, etc.).

const CLICK_STREAM: AudioStream = preload("res://assets/audio/ui_click.wav")

static var _instance: SoundService = null

var _player: AudioStreamPlayer = null


func _enter_tree() -> void:
	_instance = self


func _exit_tree() -> void:
	if _instance == self:
		_instance = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	_player.name = "ClickPlayer"
	_player.stream = CLICK_STREAM
	_player.volume_db = -4.0
	add_child(_player)


static func play_click() -> void:
	if _instance != null and _instance._player != null:
		_instance._player.play()
