extends PathFollow3D
## Background pedestrians use the sidewalk and never enter a sale negotiation.

@export var walk_speed: float = 1.2
@export var stride_phase: float = 0.0

var _stride: float = 0.0

@onready var _art: Sprite3D = $Art


func _ready() -> void:
	add_to_group(&"yard_people")


func _process(delta: float) -> void:
	progress += walk_speed * delta
	_stride += absf(walk_speed) * delta * 8.0
	_art.flip_h = walk_speed < 0.0
	_art.position.y = absf(sin(_stride + stride_phase)) * 0.05
	_art.rotation.z = sin(_stride + stride_phase) * 0.018
