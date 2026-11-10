extends GutTest

const YARD: PackedScene = preload("res://scenes/previews/garage_sale_25d.tscn")


func _yard() -> Node3D:
	var yard: Node3D = YARD.instantiate() as Node3D
	add_child_autofree(yard)
	return yard


func _settle(yard: Node3D) -> void:
	for frame: int in range(120):
		yard.call("_process", 1.0 / 60.0)


func test_mouse_drags_cannot_rotate_or_freely_pan_the_camera() -> void:
	var yard: Node3D = _yard()
	var rig: Node3D = yard.get_node("CameraRig") as Node3D
	var before: Transform3D = rig.transform
	for button_id: int in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
		var press: InputEventMouseButton = InputEventMouseButton.new()
		press.button_index = button_id
		press.pressed = true
		yard.call("_unhandled_input", press)
		var drag: InputEventMouseMotion = InputEventMouseMotion.new()
		drag.relative = Vector2(500, 500)
		yard.call("_unhandled_input", drag)
	_settle(yard)
	assert_eq(rig.transform, before)


func test_zoom_is_small_bounded_and_moves_only_toward_the_road() -> void:
	var yard: Node3D = _yard()
	var rig: Node3D = yard.get_node("CameraRig") as Node3D
	var camera: Camera3D = rig.get_node("Camera3D") as Camera3D
	var before: Vector3 = rig.position
	var initial_fov: float = camera.fov
	var rotation: Vector3 = rig.rotation
	var wheel: InputEventMouseButton = InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	for step: int in range(100):
		yard.call("_unhandled_input", wheel)
	_settle(yard)
	assert_gt(rig.position.z, before.z)
	assert_almost_eq(rig.position.x, before.x, 0.0001)
	assert_almost_eq(rig.position.y, before.y, 0.0001)
	assert_eq(rig.rotation, rotation)
	assert_gt(camera.fov, initial_fov)
	assert_lte(camera.fov, initial_fov + 4.001)
	assert_lte(rig.position.z - before.z, 3.001)
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	for step: int in range(100):
		yard.call("_unhandled_input", wheel)
	_settle(yard)
	assert_almost_eq(camera.fov, initial_fov, 0.0001)
	assert_almost_eq(rig.position.z, before.z, 0.0001)


func test_two_finger_pinch_changes_the_guided_zoom_and_one_finger_does_not() -> void:
	var yard: Node3D = _yard()
	var camera: Camera3D = yard.get_node("CameraRig/Camera3D") as Camera3D
	var initial_fov: float = camera.fov
	for index: int in range(2):
		var touch: InputEventScreenTouch = InputEventScreenTouch.new()
		touch.index = index
		touch.position = Vector2(100 + 200 * index, 500)
		touch.pressed = true
		yard.call("_unhandled_input", touch)
	var drag: InputEventScreenDrag = InputEventScreenDrag.new()
	drag.index = 1
	drag.position = Vector2(200, 500)
	yard.call("_unhandled_input", drag)
	_settle(yard)
	assert_gt(camera.fov, initial_fov)
	var zoomed_fov: float = camera.fov
	var release: InputEventScreenTouch = InputEventScreenTouch.new()
	release.index = 1
	release.pressed = false
	yard.call("_input", release)
	drag.index = 0
	drag.position = Vector2(500, 100)
	yard.call("_unhandled_input", drag)
	_settle(yard)
	assert_almost_eq(camera.fov, zoomed_fov, 0.0001)


func test_trackpad_pinch_and_reset_use_the_same_camera_path() -> void:
	var yard: Node3D = _yard()
	var rig: Node3D = yard.get_node("CameraRig") as Node3D
	var before: Vector3 = rig.position
	var gesture: InputEventMagnifyGesture = InputEventMagnifyGesture.new()
	gesture.factor = 0.7
	yard.call("_unhandled_input", gesture)
	_settle(yard)
	assert_gt(rig.position.z, before.z)
	var reset: InputEventKey = InputEventKey.new()
	reset.physical_keycode = KEY_R
	reset.pressed = true
	yard.call("_unhandled_input", reset)
	_settle(yard)
	assert_almost_eq(rig.position.z, before.z, 0.0001)
