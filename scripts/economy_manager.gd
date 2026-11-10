extends Node
## EconomyManager autoload: demand per category and the value math from
## docs/GAME_DESIGN.md section 7. Demand is fixed at its starting value until
## Milestone 4 adds drift and events.

signal market_updated()

const KEY_DEMAND: String = "demand"

var _demand: Dictionary[String, float] = {}


func reset(_run_seed: int) -> void:
	_demand.clear()
	var start: float = _start_demand()
	for category: String in DataLoader.shared().categories():
		_demand[category] = start
	market_updated.emit()


## The demand multiplier of a category.
func demand(category: String) -> float:
	if _demand.has(category):
		return _demand[category]
	return _start_demand()


## Change in demand against a few days earlier, as a fraction (0.10 is +10%).
## Flat until Milestone 4 adds the demand history.
func trend(_category: String) -> float:
	return 0.0


## What an uninspected item looks like it is worth.
func apparent_value(item: ItemInstance) -> int:
	var multipliers: Dictionary = DataLoader.shared().balance["valuation"]["condition_multiplier"]
	var market_value: float = float(item.def.base_value) * demand(item.def.category)
	return Money.nice(market_value * float(multipliers[item.condition]))


## What the item is really worth once any defect is counted.
func true_value(item: ItemInstance) -> int:
	if not item.has_defect():
		return apparent_value(item)
	return Money.nice(float(apparent_value(item)) * DataLoader.shared().defect_multiplier(item.defect_id))


## The "Estimated Value" the player is shown: the true value once a defect is
## known, the apparent value before that.
func estimated_value(item: ItemInstance) -> int:
	if item.defect_known:
		return true_value(item)
	return apparent_value(item)


func to_dict() -> Dictionary:
	return {KEY_DEMAND: _demand.duplicate()}


func from_dict(data: Dictionary) -> void:
	var saved: Variant = data.get(KEY_DEMAND)
	if not saved is Dictionary:
		return
	var market: Dictionary = DataLoader.shared().balance["market"]
	var lowest: float = float(market["demand_min"])
	var highest: float = float(market["demand_max"])
	var table: Dictionary = saved
	for category: Variant in table:
		var value: Variant = table[category]
		if category is String and (value is float or value is int):
			_demand[category] = clampf(float(value), lowest, highest)
	market_updated.emit()


func _start_demand() -> float:
	return float(DataLoader.shared().balance["market"]["demand_start"])
