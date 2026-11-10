class_name SpeechBubble
extends PanelContainer
## The customer's line above the scene. Hidden while there is nothing to say.

@onready var _text: Label = %Text


func _ready() -> void:
	visible = false


func say(text: String) -> void:
	_text.text = text
	visible = not text.is_empty()


func clear() -> void:
	say("")
