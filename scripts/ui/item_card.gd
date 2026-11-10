class_name ItemCard
extends PanelContainer
## One shelf item: icon, asking price, and a badge when it has been verified
## or is known to have a defect.

signal tapped(uid: String)

const TEXT_DEFECT: String = "Defect"
const TEXT_VERIFIED: String = "Verified"

var _uid: String = ""

@onready var _icon: TextureRect = %Icon
@onready var _price: PesoLabel = %Price
@onready var _badge: Label = %Badge
@onready var _button: Button = %TapArea


func _ready() -> void:
	_button.pressed.connect(_on_pressed)


func set_item(item: ItemInstance) -> void:
	_uid = item.uid
	_icon.texture = load(item.def.icon) as Texture2D if ResourceLoader.exists(item.def.icon) else null
	_price.set_amount(item.asking_price)
	if item.defect_known:
		_badge.text = TEXT_DEFECT
	elif item.inspected:
		_badge.text = TEXT_VERIFIED
	else:
		_badge.text = ""
	_badge.visible = not _badge.text.is_empty()
	tooltip_text = item.def.name


func uid() -> String:
	return _uid


func _on_pressed() -> void:
	SoundService.play_click()
	tapped.emit(_uid)
