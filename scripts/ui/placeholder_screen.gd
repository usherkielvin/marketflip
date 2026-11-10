extends Control
## Milestone 0 placeholder screen for the first phone build. Shows the safe-area
## insets it applied so the owner can confirm nothing sits under a notch or the
## navigation bar. Replaced by the real main scene in Milestone 1.

@onready var _safe_area: MarginContainer = $SafeArea
@onready var _info: Label = $SafeArea/Layout/Info


func _ready() -> void:
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


func _apply_safe_area() -> void:
	var insets: Rect2 = _safe_insets()
	_safe_area.add_theme_constant_override("margin_left", int(insets.position.x))
	_safe_area.add_theme_constant_override("margin_top", int(insets.position.y))
	_safe_area.add_theme_constant_override("margin_right", int(insets.size.x))
	_safe_area.add_theme_constant_override("margin_bottom", int(insets.size.y))
	var view_size: Vector2 = get_viewport_rect().size
	_info.text = "Placeholder build\n%s\nview %dx%d\ninsets L%d T%d R%d B%d" % [
		Money.format(12000),
		int(view_size.x), int(view_size.y),
		int(insets.position.x), int(insets.position.y), int(insets.size.x), int(insets.size.y),
	]


## Left, top, right, bottom insets in viewport units, packed into a Rect2 as
## (left, top, right, bottom). Zero on desktop, where the window is not full screen.
func _safe_insets() -> Rect2:
	if not OS.has_feature("mobile"):
		return Rect2()
	var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return Rect2()
	var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	var to_view: Vector2 = get_viewport_rect().size / window_size
	var left: float = maxf(0.0, safe.position.x) * to_view.x
	var top: float = maxf(0.0, safe.position.y) * to_view.y
	var right: float = maxf(0.0, window_size.x - safe.end.x) * to_view.x
	var bottom: float = maxf(0.0, window_size.y - safe.end.y) * to_view.y
	return Rect2(left, top, right, bottom)
