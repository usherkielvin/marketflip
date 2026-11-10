extends Node
## CustomerManager autoload: today's queue of customers. In Milestone 1 every
## customer is the scripted seller from StoryManager; generated archetypes
## arrive in Milestone 2.
##
## Nothing here is saved. A customer is rebuilt from (run seed, day, index),
## so a resumed day brings back exactly the same person.

signal customer_ready(profile: CustomerProfile)
signal queue_empty()

const TRADE_ID_FORMAT: String = "d%d-c%d"

var _run_seed: int = 0
var _day: int = 0
var _next_index: int = 0
var _left: int = 0


func reset(run_seed: int) -> void:
	_run_seed = run_seed
	_day = 0
	_next_index = 0
	_left = 0


## Sets up the queue: `count` more customers today, after the `already_served`
## ones who do not return.
func begin_day(day: int, already_served: int, count: int) -> void:
	_day = day
	_next_index = maxi(0, already_served)
	_left = maxi(0, count)


## False when the queue is done, or when the next customer is a seller and
## the shelf has no room.
func has_next() -> bool:
	return _left > 0 and not InventoryManager.is_full()


func customers_left() -> int:
	return _left if has_next() else 0


## Builds the next customer and announces them. Returns null and emits
## queue_empty when nobody is left.
func next_customer() -> CustomerProfile:
	if not has_next():
		queue_empty.emit()
		return null
	var index: int = _next_index
	_next_index += 1
	_left -= 1
	var profile: CustomerProfile = _build_seller(StoryManager.scripted_customer(_day, index), _day, index)
	customer_ready.emit(profile)
	return profile


func to_dict() -> Dictionary:
	return {}


func from_dict(_data: Dictionary) -> void:
	pass


## A seller from a scripted spec. The item, condition and ask come from the
## spec; the hidden values are rolled from the archetype's ranges. Every roll
## is taken in a fixed order so the same seed always gives the same customer.
func _build_seller(spec: Dictionary, day: int, index: int) -> CustomerProfile:
	var loader: DataLoader = DataLoader.shared()
	var type: Dictionary = loader.customer_type(String(spec["archetype"]))
	var sell: Dictionary = type["sell"]
	var rng: RandomNumberGenerator = RngStreams.for_customer(_run_seed, day, index)
	var limit_factor: float = _roll(rng, sell["limit_factor"])
	var patience: int = rng.randi_range(int(type["patience"][0]), int(type["patience"][1]))
	var concession: float = _roll(rng, type["concession"])
	var defect_roll: float = rng.randf()
	var defect_pick: int = int(rng.randi())
	var line_offset: int = int(rng.randi())

	var item: ItemInstance = ItemInstance.new()
	item.uid = TRADE_ID_FORMAT % [day, index]
	item.def = loader.item_def(String(spec["item"]))
	item.condition = String(spec["condition"])
	item.day_acquired = day
	if defect_roll < float(sell["defect_chance"]) and not item.def.defects.is_empty():
		item.defect_id = item.def.defects[defect_pick % item.def.defects.size()]

	var apparent: int = EconomyManager.apparent_value(item)
	var profile: CustomerProfile = CustomerProfile.new()
	profile.trade_id = item.uid
	profile.archetype_id = String(type["id"])
	profile.display_name = String(type["name"])
	profile.intent = CustomerProfile.INTENT_SELL
	profile.item = item
	profile.opening_price = int(spec["ask"])
	profile.ask_factor = float(profile.opening_price) / float(maxi(1, apparent))
	profile.limit_factor = limit_factor
	profile.limit = mini(profile.opening_price, Money.nice(float(apparent) * limit_factor))
	profile.patience = patience
	profile.concession = concession
	profile.sprite = String(type["sprite"])
	profile.lines = type["lines"]
	profile.line_offset = line_offset
	return profile


func _roll(rng: RandomNumberGenerator, bounds: Array) -> float:
	return rng.randf_range(float(bounds[0]), float(bounds[1]))
