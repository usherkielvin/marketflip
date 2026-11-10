extends PathFollow3D

@export var drive_speed: float = 3.5


func _process(delta: float) -> void:
	progress += drive_speed * delta
