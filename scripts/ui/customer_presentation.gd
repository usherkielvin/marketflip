class_name IllustratedCustomer
extends CustomerActor
## The illustrated sheet uses the same six-column, five-row animation contract.
## Keep its original pixels; atlas regions and sprite scale map it to the art grid.

var _held_item: Sprite2D = null
var _poses: Dictionary = {}
var _grip_hand: Sprite2D = null
var _hand_frames: Dictionary = {}


func set_held_item(item: ItemInstance) -> void:
	if item == null or not ResourceLoader.exists(item.def.icon):
		return
	if _held_item == null:
		_held_item = Sprite2D.new()
		_held_item.name = "HeldItem"
		add_child(_held_item)
	_held_item.texture = load(item.def.icon) as Texture2D
	var anchor: Vector2 = Vector2(0.25, 0.7)
	var width: float = 12.0
	var grip_path: String = item.def.icon.get_basename() + ".grip.json"
	if ResourceLoader.exists(grip_path):
		var definition: JSON = load(grip_path) as JSON
		anchor = Vector2(definition.data["anchor"][0], definition.data["anchor"][1])
		width = float(definition.data["width"])
	var longest: float = maxf(_held_item.texture.get_width(), _held_item.texture.get_height())
	_held_item.centered = false
	_held_item.offset = -anchor * _held_item.texture.get_size()
	_held_item.scale = Vector2.ONE * width / longest
	_held_item.z_index = 1
	_held_item.show()
	if _grip_hand == null:
		_grip_hand = Sprite2D.new()
		_grip_hand.name = "GripHand"
		_grip_hand.z_index = 2
		add_child(_grip_hand)
	_grip_hand.show()
	_sync_pose()


func clear_held_item() -> void:
	if _held_item != null:
		_held_item.hide()
	if _grip_hand != null:
		_grip_hand.hide()


func _walk_to(target: Vector2, on_done: Callable) -> void:
	super._walk_to(target, on_done)
	_sync_pose()


func _build_frames() -> void:
	if sheet == null or not is_node_ready():
		return
	var cell: Vector2 = sheet.get_size() / Vector2(6, 5)
	var path: String = sheet.resource_path.get_basename() + ".layout.json"
	if not ResourceLoader.exists(path):
		super._build_frames()
		return
	var layout: JSON = load(path) as JSON
	_poses = layout.data
	_hand_frames.clear()
	var frames: SpriteFrames = SpriteFrames.new()
	frames.remove_animation(&"default")
	for row: int in ANIMATIONS.size():
		var animation: StringName = ANIMATIONS[row]["name"]
		frames.add_animation(animation)
		var fps: float = float(ANIMATIONS[row].get("fps", ANIMATION_FPS))
		frames.set_animation_speed(animation, fps)
		frames.set_animation_loop(animation, bool(ANIMATIONS[row]["loop"]))
		_hand_frames[animation] = []
		for column: int in int(ANIMATIONS[row]["frames"]):
			var frame: AtlasTexture = AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(Vector2(column, row) * cell, cell)
			frames.add_frame(animation, frame)
			var pose: Dictionary = _poses[animation][column]
			var hand: AtlasTexture = AtlasTexture.new()
			hand.atlas = sheet
			hand.region = Rect2(pose["hand_region"][0], pose["hand_region"][1], pose["hand_region"][2], pose["hand_region"][3])
			_hand_frames[animation].append(hand)
	_sprite.scale = Vector2(FRAME_SIZE) / cell
	if not _sprite.frame_changed.is_connected(_sync_pose):
		_sprite.frame_changed.connect(_sync_pose)
		_sprite.animation_changed.connect(_sync_pose)
	_sprite.sprite_frames = frames
	_play(&"idle")
	_sync_pose()


func _sync_pose() -> void:
	if not _poses.has(_sprite.animation) or _sprite.frame >= _poses[_sprite.animation].size():
		return
	var pose: Dictionary = _poses[_sprite.animation][_sprite.frame]
	_sprite.offset = Vector2(pose["offset"][0], pose["offset"][1])
	if _held_item != null:
		var grip: Vector2 = Vector2(pose["grip"][0], pose["grip"][1])
		var direction: float = -1.0 if _sprite.flip_h else 1.0
		if _sprite.flip_h:
			grip.x = -grip.x
		var size: float = absf(_held_item.scale.y)
		var angle: float = deg_to_rad(float(pose["item_angle"])) * direction
		# Build the mirrored basis directly so Node2D decomposition cannot flip Y.
		var horizontal: Vector2 = Vector2(cos(angle), sin(angle)) * size * direction
		var vertical: Vector2 = Vector2(-sin(angle), cos(angle)) * size
		_held_item.transform = Transform2D(horizontal, vertical, grip)
		if _grip_hand != null:
			_grip_hand.texture = _hand_frames[_sprite.animation][_sprite.frame]
			_grip_hand.scale = _sprite.scale
			_grip_hand.position = grip
			_grip_hand.flip_h = _sprite.flip_h
