extends Node
## CustomerManager autoload: today's queue of customers, generated from the
## archetypes in data/customer_types.json (docs/GAME_DESIGN.md sections 5
## and 6). The first customer of day 1 is the scripted v0.1 camera seller
## from StoryManager; everyone else is generated.
##
## No random state is saved. A customer is rebuilt from (run seed, day,
## index), so a resumed day brings back exactly the same person. The only
## thing kept for that is the cash the player had when the customer arrived,
## because the seller's item depends on it and an inspection fee paid during
## the trade would otherwise change who comes back after a reload.
##
## Four rules below go beyond the wording of the documents. They were endorsed
## by the planner and await the owner's approval, so each lives in one
## function: _choose_intent, _pick_archetype, _seller_candidates and
## _affordable_items.

signal customer_ready(profile: CustomerProfile)
signal queue_empty()

const TRADE_ID_FORMAT: String = "d%d-c%d"

const KEY_ARRIVAL: String = "arrival"
const KEY_RUN_SEED: String = "run_seed"
const KEY_DAY: String = "day"
const KEY_INDEX: String = "index"
const KEY_CASH: String = "cash"

## The "both" intent of an archetype that can sell and buy (the Collector).
const INTENT_BOTH: String = "both"

var _run_seed: int = 0
var _day: int = 0
var _next_index: int = 0
var _left: int = 0
var _chapter: int = 1
var _shop_level: int = 1
## The customer last sent out and the cash at that moment. Empty when none.
var _arrival: Dictionary = {}


func reset(run_seed: int) -> void:
	_run_seed = run_seed
	_day = 0
	_next_index = 0
	_left = 0
	_chapter = 1
	_shop_level = 1
	_arrival = {}


## Sets up today's queue: `count` customers in all, of whom the first
## `already_served` have been and do not return.
func begin_day(run_seed: int, day: int, already_served: int, count: int, chapter: int, shop_level: int) -> void:
	_run_seed = run_seed
	_day = day
	_next_index = maxi(0, already_served)
	_left = maxi(0, count - _next_index)
	_chapter = chapter
	_shop_level = shop_level


## The day is over: nobody else comes.
func end_day() -> void:
	_left = 0


## False when the queue is done, or when nobody can come: a seller needs room
## on the shelf, a buyer needs something on it.
func has_next() -> bool:
	return _left > 0 and (_can_sell() or _can_buy())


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
	var arrival_cash: int = _arrival_cash(index)
	_arrival = {KEY_RUN_SEED: _run_seed, KEY_DAY: _day, KEY_INDEX: index, KEY_CASH: arrival_cash}
	var profile: CustomerProfile = null
	var spec: Dictionary = StoryManager.scripted_customer(_day, index)
	if not spec.is_empty() and _can_sell():
		profile = _build_scripted_seller(spec, index)
	else:
		profile = _generate(index, arrival_cash)
	customer_ready.emit(profile)
	return profile


func to_dict() -> Dictionary:
	if _arrival.is_empty():
		return {}
	return {KEY_ARRIVAL: _arrival.duplicate()}


func from_dict(data: Dictionary) -> void:
	_arrival = {}
	var saved: Variant = data.get(KEY_ARRIVAL)
	if not saved is Dictionary:
		return
	var block: Dictionary = saved
	for key: String in [KEY_RUN_SEED, KEY_DAY, KEY_INDEX, KEY_CASH]:
		if not _is_whole(block.get(key)):
			return
	for key: String in [KEY_RUN_SEED, KEY_DAY, KEY_INDEX, KEY_CASH]:
		_arrival[key] = int(block[key])


## The cash the affordability rule uses for this customer: what the player
## had when they first arrived, if this is the same customer coming back.
func _arrival_cash(index: int) -> int:
	if not _arrival.is_empty() and int(_arrival[KEY_RUN_SEED]) == _run_seed \
			and int(_arrival[KEY_DAY]) == _day and int(_arrival[KEY_INDEX]) == index:
		return int(_arrival[KEY_CASH])
	return FinanceManager.cash()


func _can_sell() -> bool:
	return not InventoryManager.is_full() and not _types_for(CustomerProfile.INTENT_SELL).is_empty()


func _can_buy() -> bool:
	return not InventoryManager.items().is_empty() and not _types_for(CustomerProfile.INTENT_BUY).is_empty()


## The archetypes that can come today with this intent.
func _types_for(intent: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for type: Dictionary in DataLoader.shared().customer_types:
		var type_intent: String = String(type["intent"])
		if (type_intent == intent or type_intent == INTENT_BOTH) and int(type["min_chapter"]) <= _chapter:
			found.append(type)
	return found


## A generated customer. Every roll is taken in a fixed order, whatever the
## outcome, so the same seed, day and index always give the same customer.
func _generate(index: int, arrival_cash: int) -> CustomerProfile:
	var rng: RandomNumberGenerator = RngStreams.for_customer(_run_seed, _day, index)
	var intent: String = _choose_intent(rng.randi_range(0, 1))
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
		_fill_seller(profile, type["sell"], rng, arrival_cash)
	else:
		_fill_buyer(profile, type["buy"], rng)
	profile.line_offset = int(rng.randi())
	return profile


## Arrival mix (GAME_DESIGN section 5): sellers and buyers equally likely,
## except that an empty shelf brings only sellers, a full shelf only buyers,
## and a chapter with no seller archetype (chapter 1) only buyers.
## Planner-endorsed reading: the coin decides only when both are possible.
func _choose_intent(coin: int) -> String:
	var can_sell: bool = _can_sell()
	var can_buy: bool = _can_buy()
	if can_sell and can_buy:
		return CustomerProfile.INTENT_SELL if coin == 0 else CustomerProfile.INTENT_BUY
	return CustomerProfile.INTENT_SELL if can_sell else CustomerProfile.INTENT_BUY


## Planner-endorsed: the archetype is drawn by its `weight` among the types
## that can come with this intent in this chapter.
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
func _fill_seller(profile: CustomerProfile, sell: Dictionary, rng: RandomNumberGenerator, arrival_cash: int) -> void:
	profile.ask_factor = _roll(rng, sell["ask_factor"])
	profile.limit_factor = _roll(rng, sell["limit_factor"])
	var pick: int = int(rng.randi())
	var defect_roll: float = rng.randf()
	var defect_pick: int = int(rng.randi())

	var candidates: Array[ItemInstance] = _seller_candidates(arrival_cash)
	var item: ItemInstance = candidates[pick % candidates.size()]
	item.uid = profile.trade_id
	item.day_acquired = _day
	if defect_roll < float(sell["defect_chance"]) and not item.def.defects.is_empty():
		item.defect_id = item.def.defects[defect_pick % item.def.defects.size()]
	profile.item = item

	var apparent: int = EconomyManager.apparent_value(item)
	profile.opening_price = maxi(1, Money.nice(float(apparent) * profile.ask_factor))
	profile.limit = mini(profile.opening_price, Money.nice(float(apparent) * profile.limit_factor))


## Planner-endorsed: every (shop item, condition) pair the player can afford
## to engage with, all equally likely. Shop items are those that are not
## belongings and are unlocked at the shop level; rarity is ignored until
## Milestone 3. The affordability rule (GAME_DESIGN section 5): apparent value
## at most max(cash x seller_cash_multiple, seller_min_apparent).
func _seller_candidates(arrival_cash: int) -> Array[ItemInstance]:
	var rules: Dictionary = DataLoader.shared().balance["negotiation"]
	var cap: float = maxf(float(arrival_cash) * float(rules["seller_cash_multiple"]), float(rules["seller_min_apparent"]))
	var fitting: Array[ItemInstance] = []
	var cheapest: ItemInstance = null
	for def: ItemDef in DataLoader.shared().item_defs().values():
		if def.belonging or def.min_level > _shop_level:
			continue
		for condition: String in ItemInstance.CONDITIONS:
			var item: ItemInstance = ItemInstance.new()
			item.def = def
			item.condition = condition
			var apparent: int = EconomyManager.apparent_value(item)
			if float(apparent) <= cap:
				fitting.append(item)
			if cheapest == null or apparent < EconomyManager.apparent_value(cheapest):
				cheapest = item
	if fitting.is_empty():
		# Only reachable with data where no shop item is cheap enough.
		push_warning("CustomerManager: no shop item fits the seller affordability rule")
		fitting.append(cheapest)
	return fitting


## A buyer's opening (GAME_DESIGN section 6). The budget grows with the shop
## level. The buyer picks an affordable shelf item; with none, they browse
## and the profile has no item.
func _fill_buyer(profile: CustomerProfile, buy: Dictionary, rng: RandomNumberGenerator) -> void:
	var want_factor: float = _roll(rng, buy["want_factor"])
	var opening_factor: float = _roll(rng, buy["opening_factor"])
	var base_budget: int = rng.randi_range(int(buy["budget"][0]), int(buy["budget"][1]))
	var pick: int = int(rng.randi())

	var bonus: float = float(DataLoader.shared().balance["shop"]["buyer_budget_per_level_bonus"])
	profile.budget = roundi(float(base_budget) * (1.0 + bonus * float(_shop_level - 1)))
	var affordable: Array[ItemInstance] = _affordable_items(profile.budget)
	if affordable.is_empty():
		return
	var item: ItemInstance = affordable[pick % affordable.size()]
	profile.item = item
	var willing: int = Money.nice(float(EconomyManager.true_value(item)) * want_factor)
	profile.limit = mini(willing, profile.budget)
	var opening: int = Money.nice(float(mini(item.asking_price, profile.limit)) * opening_factor)
	profile.opening_price = clampi(opening, 1, maxi(1, profile.limit))


## Planner-endorsed: an item is affordable when its asking price is at or
## below the buyer's budget.
func _affordable_items(budget: int) -> Array[ItemInstance]:
	var found: Array[ItemInstance] = []
	for item: ItemInstance in InventoryManager.items():
		if item.asking_price > 0 and item.asking_price <= budget:
			found.append(item)
	return found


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


func _is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and float(value) == floorf(value))
