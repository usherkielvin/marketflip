class_name SafeArea
extends MarginContainer
## Keeps its children clear of notches, punch-holes and the navigation bar by
## taking its margins from the display safe area. Zero on desktop, where the
## window is not full screen.

const MARGINS: Array[StringName] = [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]


func _ready() -> void:
	get_viewport().size_changed.connect(_apply)
	_apply()


func _apply() -> void:
	var insets: Array[int] = _insets()
	for i: int in MARGINS.size():
		add_theme_constant_override(MARGINS[i], insets[i])


## Left, top, right and bottom insets in viewport units.
func _insets() -> Array[int]:
	var none: Array[int] = [0, 0, 0, 0]
	if not OS.has_feature("mobile"):
		return none
	var window_size: Vector2 = Vector2(DisplayServer.window_get_size())
	if window_size.x <= 0.0 or window_size.y <= 0.0:
		return none
	var safe: Rect2 = Rect2(DisplayServer.get_display_safe_area())
	var to_view: Vector2 = get_viewport_rect().size / window_size
	return [
		int(maxf(0.0, safe.position.x) * to_view.x),
		int(maxf(0.0, safe.position.y) * to_view.y),
		int(maxf(0.0, window_size.x - safe.end.x) * to_view.x),
		int(maxf(0.0, window_size.y - safe.end.y) * to_view.y),
	]
