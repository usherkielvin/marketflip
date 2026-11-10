extends GutTest
## UIC-1 to UIC-8 (docs/TEST_PLAN.md). PesoLabel, PixelButton and StatChip
## (docs/DESIGN_SYSTEM.md section 6).

const PESO_LABEL_SCENE: String = "res://scenes/ui/peso_label.tscn"
const PIXEL_BUTTON_SCENE: String = "res://scenes/ui/pixel_button.tscn"
const STAT_CHIP_SCENE: String = "res://scenes/ui/stat_chip.tscn"
const MIN_TOUCH_SIZE: float = 88.0


func _make(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	add_child_autofree(node)
	return node


# UIC-1
func test_peso_label_formats_through_money() -> void:
	var label: Label = _make(PESO_LABEL_SCENE) as Label
	label.call("set_amount", 12000)
	assert_eq(label.text, Money.format(12000))
	label.call("set_amount", -1500)
	assert_eq(label.text, "-₱1,500")
	label.call("set_amount", 0)
	assert_eq(label.text, "₱0")


# UIC-2
func test_pixel_button_shows_label_and_optional_second_line() -> void:
	var button: Button = _make(PIXEL_BUTTON_SCENE) as Button
	var label: Label = button.get_node("%Label") as Label
	var sub_label: Label = button.get_node("%SubLabel") as Label
	button.call("set_label", "Buy")
	assert_eq(label.text, "Buy")
	assert_false(sub_label.visible, "no second line by default")
	button.call("set_sub_label", Money.format(1800))
	assert_true(sub_label.visible)
	assert_eq(sub_label.text, "₱1,800")
	button.call("set_sub_label", "")
	assert_false(sub_label.visible)


# UIC-3
func test_pixel_button_emits_pressed() -> void:
	var button: Button = _make(PIXEL_BUTTON_SCENE) as Button
	watch_signals(button)
	button.pressed.emit()
	assert_signal_emit_count(button, "pressed", 1)


# UIC-4
func test_busy_button_is_locked_and_unlocks() -> void:
	var button: Button = _make(PIXEL_BUTTON_SCENE) as Button
	button.call("set_kind", 0)
	var idle_variation: StringName = button.theme_type_variation
	button.call("set_busy", true)
	assert_true(button.disabled, "busy must block taps")
	assert_ne(button.theme_type_variation, idle_variation, "busy has its own look")
	button.call("set_busy", false)
	assert_false(button.disabled)
	assert_eq(button.theme_type_variation, idle_variation)


# UIC-5
func test_busy_does_not_enable_a_disabled_button() -> void:
	var button: Button = _make(PIXEL_BUTTON_SCENE) as Button
	button.disabled = true
	button.call("set_busy", true)
	button.call("set_busy", false)
	assert_true(button.disabled, "a button the caller disabled stays disabled")


# UIC-6
func test_pixel_button_kinds_pick_theme_variations() -> void:
	var button: Button = _make(PIXEL_BUTTON_SCENE) as Button
	var expected: Array[String] = ["ButtonPositive", "ButtonAction", "ButtonNegative", "ButtonTab"]
	for kind: int in expected.size():
		button.call("set_kind", kind)
		assert_eq(button.theme_type_variation, StringName(expected[kind]))


# UIC-7
func test_pixel_button_is_a_big_enough_touch_target() -> void:
	var button: Control = _make(PIXEL_BUTTON_SCENE) as Control
	assert_true(button.custom_minimum_size.y >= MIN_TOUCH_SIZE, "button height")


# UIC-8
func test_stat_chip_sets_text_and_icon() -> void:
	var chip: Control = _make(STAT_CHIP_SCENE) as Control
	var icon: TextureRect = chip.get_node("%Icon") as TextureRect
	assert_false(icon.visible, "no icon until one is set")
	chip.call("set_text", "Day 3")
	assert_eq((chip.get_node("%Value") as Label).text, "Day 3")
	var texture: Texture2D = PlaceholderTexture2D.new()
	chip.call("set_icon", texture)
	assert_true(icon.visible)
	assert_eq(icon.texture, texture)
	chip.call("set_icon", null)
	assert_false(icon.visible)
