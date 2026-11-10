class_name TrendBadge
extends HBoxContainer
## Arrow, percent and a word for a category's demand trend. The meaning is
## carried by the arrow and the word, never by colour alone.

const ICON_UP: Texture2D = preload("res://assets/ui/icons/icon_trend_up.png")
const ICON_DOWN: Texture2D = preload("res://assets/ui/icons/icon_trend_down.png")
const ICON_FLAT: Texture2D = preload("res://assets/ui/icons/icon_trend_flat.png")
const TEXT_HIGH: String = "High Demand"
const TEXT_LOW: String = "Low Demand"
const TEXT_STEADY: String = "Steady"
const PERCENT_FORMAT: String = "%+d%%"
const PERCENT_PER_UNIT: float = 100.0

@onready var _icon: TextureRect = %Icon
@onready var _percent: Label = %Percent
@onready var _word: Label = %Word


## `percent` is the change in demand, where 12.0 means +12%.
func set_trend(percent: float) -> void:
	var market: Dictionary = DataLoader.shared().balance["market"]
	_percent.text = PERCENT_FORMAT % roundi(percent)
	if percent >= float(market["trend_high"]) * PERCENT_PER_UNIT:
		_icon.texture = ICON_UP
		_word.text = TEXT_HIGH
	elif percent <= float(market["trend_low"]) * PERCENT_PER_UNIT:
		_icon.texture = ICON_DOWN
		_word.text = TEXT_LOW
	else:
		_icon.texture = ICON_FLAT
		_word.text = TEXT_STEADY
