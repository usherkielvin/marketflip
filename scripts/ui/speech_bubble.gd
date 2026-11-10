class_name SpeechBubble
extends PanelContainer
## The customer's line above the scene. Hidden while there is nothing to say.

signal speech_started()
signal speech_completed()

@onready var _text: Label = %Text

var _tween: Tween = null


func _ready() -> void:
	visible = false


func say(text: String) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	if text.is_empty():
		clear()
		return
	_text.text = text
	visible = true
	_text.visible_characters = 0
	speech_started.emit()
	var duration: float = clampf(float(text.length()) / 18.0, 0.6, 2.8)
	_tween = create_tween()
	_tween.tween_property(_text, "visible_characters", text.length(), duration)
	_tween.tween_callback(_on_speech_finished)


func clear() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	_text.text = ""
	visible = false
	speech_completed.emit()


func complete_immediately() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
		_tween = null
	_text.visible_characters = -1
	speech_completed.emit()


func _on_speech_finished() -> void:
	_tween = null
	_text.visible_characters = -1
	speech_completed.emit()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		complete_immediately()
