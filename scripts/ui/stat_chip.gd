class_name StatChip
extends PanelContainer
## Icon plus value on dark wood (Day, Cash). The icon is hidden until one is set.

@onready var _icon: TextureRect = %Icon
@onready var _value: Label = %Value


func set_icon(texture: Texture2D) -> void:
	_icon.texture = texture
	_icon.visible = texture != null


func set_text(value_text: String) -> void:
	_value.text = value_text
