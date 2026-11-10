class_name Toast
extends PanelContainer
## A short refusal or confirmation message that hides itself.

const SHOW_SECONDS: float = 2.5

@onready var _text: Label = %Text
@onready var _timer: Timer = %Timer


func _ready() -> void:
	visible = false
	_timer.one_shot = true
	_timer.timeout.connect(_on_timeout)


func show_message(text: String) -> void:
	_text.text = text
	visible = true
	_timer.start(SHOW_SECONDS)


func _on_timeout() -> void:
	visible = false
