class_name CustomerActor
extends Node2D
## The customer on screen. A small state machine (docs/GAME_FLOW.md section 5)
## moved by tweens between markers; no physics and no pathfinding. It only
## displays: every rule lives in the managers.

signal arrived()
signal left()

enum State { ENTERING, AT_COUNTER, TRADING, LEAVING_HAPPY, LEAVING_ANNOYED, GONE }

const CHARACTER_PATH: String = "res://assets/characters/%s.png"
## Sheet layout (docs/DESIGN_SYSTEM.md section 9): one row per animation, top
## to bottom, each frame 48x64 on the art grid, drawn facing right.
const FRAME_SIZE: Vector2i = Vector2i(48, 64)
const ANIMATIONS: Array[Dictionary] = [
	{"name": &"walk", "frames": 6, "loop": true, "fps": 5.0},
	{"name": &"idle", "frames": 4, "loop": true, "fps": 3.0},
	{"name": &"talk", "frames": 4, "loop": true, "fps": 4.0},
	{"name": &"happy", "frames": 4, "loop": true, "fps": 5.0},
	{"name": &"annoyed", "frames": 4, "loop": true, "fps": 5.0},
]
const ANIMATION_FPS: float = 4.0
## Art pixels per second.
const WALK_SPEED: float = 65.0
const EMOTE_SECONDS: float = 0.7

@export var sheet: Texture2D = null

var state: State = State.ENTERING

var _tween: Tween = null

@onready var _sprite: AnimatedSprite2D = $Sprite


func _ready() -> void:
	_build_frames()


## Picks the sprite sheet named by the customer type ("customer_a").
func set_character(sprite_name: String) -> void:
	var path: String = CHARACTER_PATH % sprite_name
	if ResourceLoader.exists(path):
		sheet = load(path) as Texture2D
		_build_frames()


## Walk from `from` to the counter. Emits arrived when there.
func enter(from: Vector2, counter: Vector2) -> void:
	position = from
	state = State.ENTERING
	_walk_to(counter, _on_arrived)


func start_trading() -> void:
	if state != State.AT_COUNTER:
		return
	state = State.TRADING
	_play(&"idle")


func start_talking() -> void:
	if state == State.AT_COUNTER or state == State.TRADING:
		_play(&"talk")


func stop_talking() -> void:
	if state == State.AT_COUNTER or state == State.TRADING:
		_play(&"idle")


## Walk out to `exit`, mirrored. With `emote` the mood plays first. Emits left
## when the customer is off screen.
func leave(happy: bool, exit: Vector2, emote: bool = true) -> void:
	state = State.LEAVING_HAPPY if happy else State.LEAVING_ANNOYED
	_stop_tween()
	if not emote:
		_walk_to(exit, _on_left)
		return
	_play(&"happy" if happy else &"annoyed")
	_tween = create_tween()
	_tween.tween_interval(EMOTE_SECONDS)
	_tween.tween_callback(_walk_to.bind(exit, _on_left))


func _walk_to(target: Vector2, on_done: Callable) -> void:
	_stop_tween()
	_sprite.flip_h = target.x < position.x
	_play(&"walk")
	_tween = create_tween()
	_tween.tween_property(self, "position", target, position.distance_to(target) / WALK_SPEED)
	_tween.tween_callback(on_done)


func _on_arrived() -> void:
	state = State.AT_COUNTER
	_sprite.flip_h = false
	_play(&"idle")
	arrived.emit()


func _on_left() -> void:
	state = State.GONE
	left.emit()


func _stop_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null


func _play(animation: StringName) -> void:
	if _sprite.sprite_frames != null and _sprite.sprite_frames.has_animation(animation):
		_sprite.play(animation)


## Cuts the sheet into the animations above.
func _build_frames() -> void:
	if sheet == null or not is_node_ready():
		return
	var frames: SpriteFrames = SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")
	for row: int in ANIMATIONS.size():
		var animation: StringName = ANIMATIONS[row]["name"]
		frames.add_animation(animation)
		var fps: float = float(ANIMATIONS[row].get("fps", ANIMATION_FPS))
		frames.set_animation_speed(animation, fps)
		frames.set_animation_loop(animation, bool(ANIMATIONS[row]["loop"]))
		for column: int in int(ANIMATIONS[row]["frames"]):
			var frame: AtlasTexture = AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(Vector2(column * FRAME_SIZE.x, row * FRAME_SIZE.y), Vector2(FRAME_SIZE))
			frames.add_frame(animation, frame)
	_sprite.sprite_frames = frames
	_play(&"idle")
