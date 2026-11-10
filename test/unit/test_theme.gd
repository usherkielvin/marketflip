extends GutTest
## THM-1 to THM-6 (docs/TEST_PLAN.md). The shared Theme resource, its pixel font
## and the text contrast of its colour pairs (docs/DESIGN_SYSTEM.md sections 3 to 5).

const THEME_PATH: String = "res://assets/ui/theme.tres"
const PESO_SIGN: int = 0x20B1
const MIN_FONT_SIZE: int = 24
const MIN_CONTRAST: float = 4.5

const PANEL_VARIATIONS: Array[String] = ["PanelCream", "PanelWood"]
const BUTTON_VARIATIONS: Array[String] = [
	"ButtonPositive", "ButtonAction", "ButtonNegative", "ButtonTab",
	"ButtonPositiveBusy", "ButtonActionBusy", "ButtonNegativeBusy", "ButtonTabBusy",
]
const LABEL_SIZES: Dictionary = {
	"LabelTitle": 48, "LabelHeading": 36, "LabelPrice": 40, "LabelBody": 28, "LabelCaption": 24,
}
const BUTTON_STATES: Array[String] = ["normal", "pressed", "disabled", "focus"]
const CONTRAST_BUTTONS: Array[String] = [
	"ButtonPositive", "ButtonAction", "ButtonNegative", "ButtonTab",
	"ButtonPositiveBusy", "ButtonActionBusy", "ButtonNegativeBusy", "ButtonTabBusy",
]

var _theme: Theme


func before_each() -> void:
	_theme = load(THEME_PATH) as Theme


# THM-1
func test_theme_loads_and_is_the_project_default() -> void:
	assert_not_null(_theme, "theme.tres must load as a Theme")
	assert_eq(ProjectSettings.get_setting("gui/theme/custom"), THEME_PATH)


# THM-2
func test_every_type_variation_exists_with_the_right_base() -> void:
	for variation: String in PANEL_VARIATIONS:
		assert_eq(_theme.get_type_variation_base(variation), &"PanelContainer", variation)
	for variation: String in BUTTON_VARIATIONS:
		assert_eq(_theme.get_type_variation_base(variation), &"Button", variation)
	for variation: String in LABEL_SIZES:
		assert_eq(_theme.get_type_variation_base(variation), &"Label", variation)


# THM-3
func test_label_variations_use_the_type_scale_and_nothing_is_below_24() -> void:
	for variation: String in LABEL_SIZES:
		var size: int = _theme.get_font_size("font_size", variation)
		assert_eq(size, int(LABEL_SIZES[variation]), variation)
		assert_true(size >= MIN_FONT_SIZE, "%s is below the minimum" % variation)
	assert_true(_theme.default_font_size >= MIN_FONT_SIZE)
	for type_name: String in _theme.get_font_size_type_list():
		if _theme.get_type_variation_base(type_name) == &"Label" or type_name == "Label":
			assert_true(_theme.get_font_size("font_size", type_name) >= MIN_FONT_SIZE, "%s is below the minimum" % type_name)


# THM-4
func test_buttons_have_every_visual_state() -> void:
	for variation: String in BUTTON_VARIATIONS:
		for state: String in BUTTON_STATES:
			assert_true(_theme.has_stylebox(state, variation), "%s has no %s style" % [variation, state])


# THM-5: the pixel font is the theme default and has the peso sign.
func test_default_font_has_the_peso_sign() -> void:
	var font: Font = _theme.default_font
	assert_not_null(font, "theme default font is missing")
	assert_true(font.has_char(PESO_SIGN), "default font lacks the peso sign")
	for digit: String in "0123456789,-":
		assert_true(font.has_char(digit.unicode_at(0)), "default font lacks '%s'" % digit)


# THM-6: text colours against the fill they sit on.
func test_text_colours_meet_contrast_on_their_fills() -> void:
	for variation: String in CONTRAST_BUTTONS:
		for state: String in ["normal", "pressed", "disabled"]:
			var fill: Color = (_theme.get_stylebox(state, variation) as StyleBoxFlat).bg_color
			var color_name: String = "font_color" if state == "normal" else "font_%s_color" % state
			var text: Color = _theme.get_color(color_name, variation)
			var ratio: float = _contrast(text, fill)
			assert_true(ratio >= MIN_CONTRAST, "%s %s: %.2f" % [variation, state, ratio])
	var cream: Color = (_theme.get_stylebox("panel", "PanelCream") as StyleBoxFlat).bg_color
	var wood: Color = (_theme.get_stylebox("panel", "PanelWood") as StyleBoxFlat).bg_color
	assert_true(_contrast(_theme.get_color("font_color", "LabelBody"), cream) >= MIN_CONTRAST, "ink on cream")
	assert_true(_contrast(_theme.get_color("font_color", "LabelChip"), wood) >= MIN_CONTRAST, "chip text on wood")
	assert_true(_contrast(_theme.get_color("font_color", "LabelNegative"), cream) >= MIN_CONTRAST, "negative on cream")
	assert_true(_contrast(_theme.get_color("font_color", "LabelPositive"), cream) >= MIN_CONTRAST, "positive on cream")


func _contrast(a: Color, b: Color) -> float:
	var hi: float = maxf(_luminance(a), _luminance(b))
	var lo: float = minf(_luminance(a), _luminance(b))
	return (hi + 0.05) / (lo + 0.05)


func _luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


func _linear(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)
