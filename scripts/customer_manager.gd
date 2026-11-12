extends Node
## CustomerManager autoload: today's queue of customers, generated from the
## archetypes in data/customer_types.json (docs/GAME_DESIGN.md sections 5
## and 6, docs/M2_CONTRACT.md section 6).
##
## Nothing here is saved. A customer is rebuilt from (run seed, day, index)
## with the same chapter, shop level, cash and shelf, so a resumed day brings
## back exactly the same person.
##
## The M2_CONTRACT proposals waiting for the owner each live in one place:
## A in StoryManager.scripted_customer, B in _seller_candidates, C in
## _buyer_choice (and the no-offer reason in Negotiation._no_offer_reason).

signal customer_ready(profile: CustomerProfile)
signal queue_empty()

const TRADE_ID_FORMAT: String = "d%d-c%d"
## The intent of an archetype that can both sell and buy (the Collector).
const INTENT_BOTH: String = "both"

var _run_seed: int = 0
var _day: int = 0
var _next_index: int = 0
var _left: int = 0
var _chapter: int = 1
var _shop_level: int = 1


func reset(run_seed: int) -> void:
	_run_seed = run_seed
	_day = 0
	_next_index = 0
	_left = 0
	_chapter = 1
	_shop_level = 1


## Sets up today's queue: `total` customers in all, starting after the
## `already_served` ones, who do not return.
func begin_day(day: int, already_served: int, total: int, chapter: int, shop_level: int) -> void:
	_day = day
	_next_index = maxi(0, already_served)
	_left = maxi(0, total - _next_index)
	_chapter = chapter
	_shop_level = shop_level


## Empties the queue until the next begin_day.
func end_day() -> void:
	_left = 0


## True exactly when next_customer() would produce a customer.
func has_next() -> bool:
	if _left <= 0:
		return false
	if not StoryManager.scripted_customer(_day, _next_index).is_empty():
		return true
	return _seller_can_come() or _buyer_can_come()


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
	var profile: CustomerProfile = null
	var spec: Dictionary = StoryManager.scripted_customer(_day, index)
	if spec.is_empty():
		profile = _generate(index)
	else:
		profile = _build_scripted_seller(spec, index)
	customer_ready.emit(profile)
	return profile


func to_dict() -> Dictionary:
	return {}


func from_dict(_data: Dictionary) -> void:
	pass


## A seller needs room on the shelf and an item that passes the seller rule.
func _seller_can_come() -> bool:
	return not InventoryManager.is_full() and not _types_for(CustomerProfile.INTENT_SELL).is_empty() \
			and not _seller_candidates().is_empty()


## A buyer needs something on the shelf (CUS-2).
func _buyer_can_come() -> bool:
	return not InventoryManager.items().is_empty() and not _types_for(CustomerProfile.INTENT_BUY).is_empty()


## The archetypes that can come today with this intent.
func _types_for(intent: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for type: Dictionary in DataLoader.shared().customer_types:
		var type_intent: String = String(type["intent"])
		if (type_intent == intent or type_intent == INTENT_BOTH) and int(type["min_chapter"]) <= _chapter:
			found.append(type)
	return found


## A generated customer (M2_CONTRACT section 6). Every roll is taken in a
## fixed order, whatever the outcome, so the same inputs give the same customer.
func _generate(index: int) -> CustomerProfile:
	var rng: RandomNumberGenerator = RngStreams.for_customer(_run_seed, _day, index)
	var coin: int = rng.randi_range(0, 1)
	var can_sell: bool = _seller_can_come()
	var intent: String = CustomerProfile.INTENT_BUY
	if can_sell and (not _buyer_can_come() or coin == 0):
		intent = CustomerProfile.INTENT_SELL
	var type: Dictionary = _pick_archetype(_types_for(intent), rng.randf())
	var profile: CustomerProfile = CustomerProfile.new()
	profile.trade_id = TRADE_ID_FORMAT % [_day, index]
	profile.archetype_id = String(type["id"])
	profile.display_name = String(type["name"])
	profile.intent = intent
	profile.patience = rng.randi_range(int(type["patience"][0]), int(type["patience"][1]))
	profile.concession = _roll(rng, type["concession"])
	profile.sprite = String(type["sprite"])
	profile.lines = type["lines"]
	if intent == CustomerProfile.INTENT_SELL:
		_fill_seller(profile, type["sell"], rng)
	else:
		_fill_buyer(profile, type["buy"], rng)
	profile.line_offset = int(rng.randi())
	return profile


## Within the intent, the archetype is drawn by its `weight`.
func _pick_archetype(types: Array[Dictionary], roll: float) -> Dictionary:
	var total: int = 0
	for type: Dictionary in types:
		total += int(type["weight"])
	var target: float = roll * float(total)
	for type: Dictionary in types:
		target -= float(type["weight"])
		if target < 0.0:
			return type
	return types.back()


## A seller's opening (GAME_DESIGN section 6): ask and limit from the item's
## apparent value, with the limit never above the ask.
func _fill_seller(profile: CustomerProfile, sell: Dictionary, rng: RandomNumberGenerator) -> void:
	profile.ask_factor = _roll(rng, sell["ask_factor"])
	profile.limit_factor = _roll(rng, sell["limit_factor"])
	var pick: int = int(rng.randi())
	var defect_roll: float = rng.randf()
	var defect_pick: int = int(rng.randi())

	var candidates: Array[ItemInstance] = _seller_candidates()
	var item: ItemInstance = candidates[pick % candidates.size()]
	item.uid = profile.trade_id
	item.day_acquired = _day
	if defect_roll < float(sell["defect_chance"]) and not item.def.defects.is_empty():
		item.defect_id = item.def.defects[defect_pick % item.def.defects.size()]
	profile.item = item

	var apparent: int = EconomyManager.apparent_value(item)
	profile.opening_price = Money.nice(float(apparent) * profile.ask_factor)
	profile.limit = mini(profile.opening_price, Money.nice(float(apparent) * profile.limit_factor))


## M2_CONTRACT proposal B (owner approval pending): every (item, condition)
## pair that is shop stock (not a belonging), allowed at the shop level, and
## passes the seller rule, all equally likely. Rarity does not weight it yet.
## Seller rule (GAME_DESIGN section 5): apparent value at most
## max(cash x seller_cash_multiple, seller_min_apparent).
func _seller_candidates() -> Array[ItemInstance]:
	var rules: Dictionary = DataLoader.shared().balance["negotiation"]
	var cap: float = maxf(float(FinanceManager.cash()) * float(rules["seller_cash_multiple"]), float(rules["seller_min_apparent"]))
	var fitting: Array[ItemInstance] = []
	for def: ItemDef in DataLoader.shared().item_defs().values():
		if def.belonging or def.min_level > _shop_level:
			continue
		for condition: String in ItemInstance.CONDITIONS:
			var item: ItemInstance = ItemInstance.new()
			item.def = def
			item.condition = condition
			if float(EconomyManager.apparent_value(item)) <= cap:
				fitting.append(item)
	return fitting


## A buyer's opening (GAME_DESIGN section 6). The budget grows with the shop
## level; the item comes from _buyer_choice.
func _fill_buyer(profile: CustomerProfile, buy: Dictionary, rng: RandomNumberGenerator) -> void:
	var want_factor: float = _roll(rng, buy["want_factor"])
	var opening_factor: float = _roll(rng, buy["opening_factor"])
	var base_budget: int = rng.randi_range(int(buy["budget"][0]), int(buy["budget"][1]))
	var pick: int = int(rng.randi())

	var bonus: float = float(DataLoader.shared().balance["shop"]["buyer_budget_per_level_bonus"])
	profile.budget = roundi(float(base_budget) * (1.0 + bonus * float(_shop_level - 1)))
	var item: ItemInstance = _buyer_choice(want_factor, profile.budget, pick)
	profile.item = item
	profile.willing = _willing(item, want_factor)
	profile.limit = mini(profile.willing, profile.budget)
	var opening: int = Money.nice(float(mini(item.asking_price, profile.limit)) * opening_factor)
	profile.opening_price = maxi(1, opening)


## M2_CONTRACT proposal C (owner approval pending): the buyer picks with
## equal chance among the shelf items within reach, asking price at most
## limit x overpriced_factor. With none within reach they point at any shelf
## item, also with equal chance, and the trade opens with no offer.
func _buyer_choice(want_factor: float, budget: int, pick: int) -> ItemInstance:
	var factor: float = float(DataLoader.shared().balance["negotiation"]["overpriced_factor"])
	var shelf: Array[ItemInstance] = InventoryManager.items()
	var within_reach: Array[ItemInstance] = []
	for item: ItemInstance in shelf:
		var limit: int = mini(_willing(item, want_factor), budget)
		if float(item.asking_price) <= float(limit) * factor:
			within_reach.append(item)
	if within_reach.is_empty():
		return shelf[pick % shelf.size()]
	return within_reach[pick % within_reach.size()]


func _willing(item: ItemInstance, want_factor: float) -> int:
	return Money.nice(float(EconomyManager.true_value(item)) * want_factor)


## A seller from a scripted spec. The item, condition and ask come from the
## spec; the hidden values are rolled from the archetype's ranges. Every roll
## is taken in a fixed order so the same seed always gives the same customer.
func _build_scripted_seller(spec: Dictionary, index: int) -> CustomerProfile:
	var loader: DataLoader = DataLoader.shared()
	var type: Dictionary = loader.customer_type(String(spec["archetype"]))
	var sell: Dictionary = type["sell"]
	var rng: RandomNumberGenerator = RngStreams.for_customer(_run_seed, _day, index)
	var limit_factor: float = _roll(rng, sell["limit_factor"])
	var patience: int = rng.randi_range(int(type["patience"][0]), int(type["patience"][1]))
	var concession: float = _roll(rng, type["concession"])
	var defect_roll: float = rng.randf()
	var defect_pick: int = int(rng.randi())
	var line_offset: int = int(rng.randi())

	var item: ItemInstance = ItemInstance.new()
	item.uid = TRADE_ID_FORMAT % [_day, index]
	item.def = loader.item_def(String(spec["item"]))
	item.condition = String(spec["condition"])
	item.day_acquired = _day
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
