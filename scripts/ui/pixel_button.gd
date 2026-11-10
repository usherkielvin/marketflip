class_name PixelButton
extends Button
## Big touch button with an icon, a label and an optional second line (a price).
## The look comes only from theme type variations: the kind picks the colour,
## busy swaps to the matching "...Busy" variation and locks the button.

enum Kind { POSITIVE, ACTION, NEGATIVE, TAB }

const VARIATIONS: Array[StringName] = [&"ButtonPositive", &"ButtonAction", &"ButtonNegative", &"ButtonTab"]
const BUSY_SUFFIX: String = "Busy"
const LIGHT_LABEL: StringName = &"LabelButton"
const LIGHT_SUB_LABEL: StringName = &"LabelButtonSub"
const DARK_LABEL: StringName = &"LabelButtonDark"
const DARK_SUB_LABEL: StringName = &"LabelButtonSubDark"

@export var kind: Kind = Kind.ACTION:
	set(value):
		kind = value
		_apply_look()

var _busy: bool = false
var _disabled_before_busy: bool = false

@onready var _icon: TextureRect = %Icon
@onready var _label: Label = %Label
@onready var _sub_label: Label = %SubLabel


func _ready() -> void:
	_apply_look()
	pressed.connect(_on_pixel_button_pressed)


func _on_pixel_button_pressed() -> void:
	SoundService.play_click()


func _notification(what: int) -> void:
	# Button has no signal for "disabled" or "toggled" changes, but both redraw it.
	if what == NOTIFICATION_DRAW and is_node_ready():
		_apply_label_style()


func set_kind(new_kind: Kind) -> void:
	kind = new_kind


func set_label(label_text: String) -> void:
	_label.text = label_text


## An empty string hides the second line.
func set_sub_label(sub_text: String) -> void:
	_sub_label.text = sub_text
	_sub_label.visible = sub_text != ""


func set_icon(texture: Texture2D) -> void:
	_icon.texture = texture
	_icon.visible = texture != null


## Locks the button while a settlement runs. A button that was already
## disabled stays disabled when busy ends.
func set_busy(on: bool) -> void:
	if on == _busy:
		return
	_busy = on
	if on:
		_disabled_before_busy = disabled
		disabled = true
	else:
		disabled = _disabled_before_busy
	_apply_look()


func _apply_look() -> void:
	var variation: StringName = VARIATIONS[kind]
	theme_type_variation = StringName(String(variation) + BUSY_SUFFIX) if _busy else variation
	if is_node_ready():
		_apply_label_style()


## Light text with a dark outline on the coloured fills; dark text where the
## fill is light (disabled, busy, selected tab).
func _apply_label_style() -> void:
	var dark: bool = disabled or _busy or (kind == Kind.TAB and button_pressed)
	var label_style: StringName = DARK_LABEL if dark else LIGHT_LABEL
	var sub_style: StringName = DARK_SUB_LABEL if dark else LIGHT_SUB_LABEL
	if _label.theme_type_variation != label_style:
		_label.theme_type_variation = label_style
	if _sub_label.theme_type_variation != sub_style:
		_sub_label.theme_type_variation = sub_style
