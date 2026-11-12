extends Node
## StoryManager autoload. In Milestone 1 it only supplies the v0.1 starting
## state and the scripted camera customer from data/prototype_v0_1.json.
## Chapters, goals and story scenes arrive in Milestone 5.

## Where the v0.1 camera seller stands: the first customer of the first day.
const SCRIPTED_DAY: int = 1
const SCRIPTED_INDEX: int = 0


func reset(_run_seed: int) -> void:
	pass


func starting_cash() -> int:
	return int(_prototype()["start"]["cash"])


func starting_chapter() -> int:
	return int(_prototype()["start"]["chapter"])


## The scripted customer for this day and position in the queue, with keys
## "archetype", "item", "condition" and "ask"; empty when that customer is
## generated instead. Until story.json arrives (Milestone 5) the only scripted
## customer is the v0.1 camera seller, first in the queue on the first day.
func scripted_customer(day: int, index: int) -> Dictionary:
	if day != SCRIPTED_DAY or index != SCRIPTED_INDEX:
		return {}
	var spec: Dictionary = _prototype()["customer"]
	return spec.duplicate()


func to_dict() -> Dictionary:
	return {}


func from_dict(_data: Dictionary) -> void:
	pass


func _prototype() -> Dictionary:
	return DataLoader.shared().prototype
