@tool
class_name CharacterAppearance
extends Sprite3D
## A faceless body and a reusable expression layer. Different body textures
## share the same face assets; face_offset adjusts placement for new heads.

enum Mood { NEUTRAL, HAPPY, SAD, ANGRY }

const FACES: Array[Texture2D] = [
	preload("res://assets/characters/faces/neutral.svg"),
	preload("res://assets/characters/faces/happy.svg"),
	preload("res://assets/characters/faces/sad.svg"),
	preload("res://assets/characters/faces/angry.svg"),
]

@export var mood: Mood = Mood.NEUTRAL:
	set(value):
		mood = value
		_apply_expression()
@export var face_offset: Vector2 = Vector2.ZERO

@onready var _face: Sprite3D = $Face


func _ready() -> void:
	_apply_expression()
	_sync_face()


func _process(_delta: float) -> void:
	_sync_face()


func expression_texture() -> Texture2D:
	return FACES[clampi(int(mood), 0, FACES.size() - 1)]


func _apply_expression() -> void:
	var face: Sprite3D = get_node_or_null("Face") as Sprite3D
	if face != null:
		face.texture = expression_texture()


func _sync_face() -> void:
	if not is_instance_valid(_face):
		return
	if _face.pixel_size != pixel_size:
		_face.pixel_size = pixel_size
	var adjusted: Vector2 = offset + Vector2(-face_offset.x if flip_h else face_offset.x, face_offset.y)
	if _face.offset != adjusted:
		_face.offset = adjusted
	if _face.flip_h != flip_h:
		_face.flip_h = flip_h
	if _face.billboard != billboard:
		_face.billboard = billboard
