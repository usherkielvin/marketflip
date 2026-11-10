extends Node
## StoryManager autoload. In Milestone 1 it only supplies the v0.1 starting
## state and the scripted camera customer from data/prototype_v0_1.json.
## Chapters, goals and story scenes arrive in Milestone 5.


func reset(_run_seed: int) -> void:
	pass


func starting_cash() -> int:
	return int(_prototype()["start"]["cash"])


func starting_chapter() -> int:
	return int(_prototype()["start"]["chapter"])


## How many customers one launch of the v0.1 build brings.
func customers_per_session() -> int:
	return int(_prototype()["session"]["customers_per_launch"])


## The scripted customer for this day and position in the queue: keys
## "archetype", "item", "condition" and "ask". In v0.1 every customer is the
## scripted camera seller.
func scripted_customer(_day: int, _index: int) -> Dictionary:
	var spec: Dictionary = _prototype()["customer"]
	return spec.duplicate()


func to_dict() -> Dictionary:
	return {}


func from_dict(_data: Dictionary) -> void:
	pass


func _prototype() -> Dictionary:
	return DataLoader.shared().prototype
