extends GutTest
## CustomerManager: the day queue and generated customers (roadmap task 2.2),
## docs/GAME_DESIGN.md sections 5 and 6 and docs/M2_CONTRACT.md section 6.
## CUS-1 to CUS-3, plus the scripted camera seller of v0.1 (task 1.8), who
## stays the first customer of day 1 (contract proposal A).

const SEED: int = 4242
const CHAPTER_ONE: int = 1
const CHAPTER_TWO: int = 2
const LEVEL_ONE: int = 1
## A day with no scripted customer, so everyone is generated.
const GENERATED_DAY: int = 2
const ROLLS: int = 300


func before_each() -> void:
	TestFixtures.reset_managers(5000, SEED)


func _rules() -> Dictionary:
	return DataLoader.shared().balance["negotiation"]


func _type(id: String) -> Dictionary:
	return DataLoader.shared().customer_type(id)


## The customer at this place in the queue, with whatever shelf and cash the
## test has set up.
func _customer_at(run_seed: int, day: int, index: int, chapter: int = CHAPTER_TWO, level: int = LEVEL_ONE) -> CustomerProfile:
	CustomerManager.reset(run_seed)
	CustomerManager.begin_day(day, index, index + 1, chapter, level)
	return CustomerManager.next_customer()


func _first_customer(run_seed: int = SEED, index: int = 0) -> CustomerProfile:
	TestFixtures.reset_managers(5000, run_seed)
	return _customer_at(run_seed, 1, index)


func _stock(def_id: String, asking_price: int, uid: String) -> ItemInstance:
	var item: ItemInstance = TestFixtures.item(def_id, "good", uid)
	item.asking_price = asking_price
	InventoryManager.add(item)
	return item


func _fill_shelf(asking_price: int = 1500) -> void:
	for i: int in InventoryManager.capacity():
		_stock("film_camera", asking_price, "stock-%d" % i)


func _half_fill_shelf() -> void:
	for i: int in InventoryManager.capacity() / 2:
		_stock("old_radio", 700, "half-%d" % i)


# --- the scripted camera seller (v0.1) ---

func test_scripted_customer_is_a_desperate_seller_with_the_camera() -> void:
	var profile: CustomerProfile = _first_customer()
	assert_not_null(profile)
	assert_eq(profile.archetype_id, "desperate_seller")
	assert_eq(profile.intent, CustomerProfile.INTENT_SELL)
	assert_eq(profile.item.def.id, "film_camera")
	assert_eq(profile.item.condition, "good")
	assert_eq(profile.opening_price, 1800)
	assert_eq(profile.trade_id, "d1-c0")
	assert_eq(profile.item.uid, "d1-c0")
	assert_eq(profile.item.day_acquired, 1)
	assert_ne(profile.line("greet"), "")


func test_story_manager_supplies_the_v0_1_start() -> void:
	assert_eq(StoryManager.starting_cash(), 5000)
	assert_eq(StoryManager.scripted_customer(1, 0)["item"], "film_camera")
	assert_eq(int(StoryManager.scripted_customer(1, 0)["ask"]), 1800)


func test_only_the_first_customer_of_day_one_is_scripted() -> void:
	assert_true(StoryManager.scripted_customer(1, 1).is_empty())
	assert_true(StoryManager.scripted_customer(2, 0).is_empty())


func test_hidden_values_stay_inside_the_archetype_ranges() -> void:
	var type: Dictionary = _type("desperate_seller")
	var with_defect: int = 0
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _first_customer(run_seed)
		var apparent: int = EconomyManager.apparent_value(profile.item)
		assert_between(profile.limit, Money.nice(apparent * float(type["sell"]["limit_factor"][0])), Money.nice(apparent * float(type["sell"]["limit_factor"][1])))
		assert_lte(profile.limit, profile.opening_price)
		assert_between(profile.patience, int(type["patience"][0]), int(type["patience"][1]))
		assert_between(profile.concession, float(type["concession"][0]), float(type["concession"][1]))
		if profile.item.has_defect():
			with_defect += 1
			assert_true(profile.item.def.defects.has(profile.item.defect_id))
			assert_false(profile.item.defect_known)
	# The defect chance is 25%: over 300 customers both outcomes must show up.
	assert_between(with_defect, 30, 150)


# CUS-1 for the scripted customer
func test_same_seed_day_and_index_give_the_same_scripted_customer() -> void:
	var a: CustomerProfile = _first_customer(SEED)
	var b: CustomerProfile = _first_customer(SEED)
	assert_eq(a.limit, b.limit)
	assert_eq(a.patience, b.patience)
	assert_eq(a.concession, b.concession)
	assert_eq(a.item.defect_id, b.item.defect_id)
	assert_eq(a.line("greet"), b.line("greet"))


# --- the queue ---

func test_a_different_index_is_a_different_trade() -> void:
	var first: CustomerProfile = _first_customer(SEED, 0)
	var second: CustomerProfile = _first_customer(SEED, 1)
	assert_eq(second.trade_id, "d1-c1")
	assert_ne(first.trade_id, second.trade_id)
	if second.item != null:
		assert_ne(first.item.uid, second.item.uid)


func test_queue_runs_out_after_the_days_customers() -> void:
	CustomerManager.begin_day(1, 0, 2, CHAPTER_TWO, LEVEL_ONE)
	assert_true(CustomerManager.has_next())
	assert_eq(CustomerManager.customers_left(), 2)
	watch_signals(CustomerManager)
	assert_not_null(CustomerManager.next_customer())
	assert_not_null(CustomerManager.next_customer())
	assert_signal_emit_count(CustomerManager, "customer_ready", 2)
	assert_false(CustomerManager.has_next())
	assert_eq(CustomerManager.customers_left(), 0)
	assert_null(CustomerManager.next_customer())
	assert_signal_emit_count(CustomerManager, "queue_empty", 1)
	assert_signal_emit_count(CustomerManager, "customer_ready", 2)


func test_queue_skips_the_customers_already_served() -> void:
	CustomerManager.begin_day(GENERATED_DAY, 3, 4, CHAPTER_TWO, LEVEL_ONE)
	assert_eq(CustomerManager.customers_left(), 1)
	assert_eq(CustomerManager.next_customer().trade_id, "d2-c3")
	assert_false(CustomerManager.has_next())


func test_end_day_empties_the_queue() -> void:
	CustomerManager.begin_day(GENERATED_DAY, 0, 4, CHAPTER_TWO, LEVEL_ONE)
	CustomerManager.end_day()
	assert_false(CustomerManager.has_next())
	assert_eq(CustomerManager.customers_left(), 0)


# --- CUS-1: same seed, day and index give the same customer ---

func _assert_same_customer(a: CustomerProfile, b: CustomerProfile) -> void:
	assert_eq(a.trade_id, b.trade_id)
	assert_eq(a.archetype_id, b.archetype_id)
	assert_eq(a.intent, b.intent)
	assert_eq(a.item.uid if a.item != null else "", b.item.uid if b.item != null else "")
	if a.item != null and b.item != null:
		assert_eq(a.item.def.id, b.item.def.id)
		assert_eq(a.item.condition, b.item.condition)
		assert_eq(a.item.defect_id, b.item.defect_id)
	assert_eq(a.opening_price, b.opening_price)
	assert_eq(a.limit, b.limit)
	assert_eq(a.patience, b.patience)
	assert_eq(a.concession, b.concession)
	assert_eq(a.budget, b.budget)
	assert_eq(a.line("greet"), b.line("greet"))


# CUS-1
func test_same_seed_day_and_index_give_the_same_generated_customer() -> void:
	_half_fill_shelf()
	for index: int in 6:
		var a: CustomerProfile = _customer_at(SEED, GENERATED_DAY, index)
		var b: CustomerProfile = _customer_at(SEED, GENERATED_DAY, index)
		_assert_same_customer(a, b)


func test_another_seed_or_day_gives_other_customers() -> void:
	_half_fill_shelf()
	var differences: int = 0
	for index: int in 10:
		var a: CustomerProfile = _customer_at(SEED, GENERATED_DAY, index)
		var b: CustomerProfile = _customer_at(SEED + 1, GENERATED_DAY, index)
		var c: CustomerProfile = _customer_at(SEED, GENERATED_DAY + 1, index)
		if a.limit != b.limit or a.archetype_id != b.archetype_id:
			differences += 1
		if a.limit != c.limit or a.archetype_id != c.archetype_id:
			differences += 1
	assert_gt(differences, 10)


# --- arrival mix ---

# CUS-2
func test_empty_shelf_brings_no_buyer() -> void:
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0)
		assert_eq(profile.intent, CustomerProfile.INTENT_SELL)


# CUS-3
func test_full_shelf_brings_no_seller() -> void:
	_fill_shelf()
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0)
		assert_eq(profile.intent, CustomerProfile.INTENT_BUY)


func test_chapter_one_brings_buyers_only() -> void:
	_half_fill_shelf()
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0, CHAPTER_ONE)
		assert_eq(profile.intent, CustomerProfile.INTENT_BUY)


func test_chapter_one_with_an_empty_shelf_brings_nobody() -> void:
	CustomerManager.begin_day(GENERATED_DAY, 0, 4, CHAPTER_ONE, LEVEL_ONE)
	assert_false(CustomerManager.has_next())
	assert_eq(CustomerManager.customers_left(), 0)
	watch_signals(CustomerManager)
	assert_null(CustomerManager.next_customer())
	assert_signal_emit_count(CustomerManager, "queue_empty", 1)


func test_has_next_is_true_exactly_when_a_customer_comes() -> void:
	var shelves: Array[Callable] = [func() -> void: pass, _half_fill_shelf, _fill_shelf]
	for chapter: int in [CHAPTER_ONE, CHAPTER_TWO]:
		for fill: Callable in shelves:
			InventoryManager.reset(SEED)
			fill.call()
			CustomerManager.begin_day(GENERATED_DAY, 0, 1, chapter, LEVEL_ONE)
			var expected: bool = CustomerManager.has_next()
			assert_eq(CustomerManager.next_customer() != null, expected, "chapter %d, shelf %d" % [chapter, InventoryManager.items().size()])


func test_from_chapter_two_sellers_and_buyers_are_about_equally_likely() -> void:
	_half_fill_shelf()
	var sellers: int = 0
	for run_seed: int in ROLLS:
		if _customer_at(run_seed, GENERATED_DAY, 0).intent == CustomerProfile.INTENT_SELL:
			sellers += 1
	assert_between(sellers, ROLLS * 4 / 10, ROLLS * 6 / 10)


# --- sellers ---

## The affordability rule: max(cash x seller_cash_multiple, seller_min_apparent).
func _seller_cap(cash: int) -> int:
	var rules: Dictionary = _rules()
	return maxi(roundi(float(cash) * float(rules["seller_cash_multiple"])), int(rules["seller_min_apparent"]))


func test_seller_brings_an_item_the_player_can_afford_to_engage() -> void:
	for cash: int in [0, 150, 400, 1200, 50000]:
		FinanceManager.start_with(cash)
		var cap: int = _seller_cap(cash)
		for run_seed: int in 100:
			var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0)
			assert_lte(EconomyManager.apparent_value(profile.item), cap, "cash %d" % cash)


func test_seller_brings_a_shop_item_for_the_shop_level() -> void:
	var seen: Dictionary = {}
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0)
		assert_false(profile.item.def.belonging)
		assert_lte(profile.item.def.min_level, LEVEL_ONE)
		assert_true(ItemInstance.CONDITIONS.has(profile.item.condition))
		seen[profile.item.def.id] = true
	assert_gt(seen.size(), 3, "sellers bring a variety of items")


func test_generated_seller_follows_the_opening_rules() -> void:
	var type: Dictionary = _type("desperate_seller")
	var sell: Dictionary = type["sell"]
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0)
		var apparent: int = EconomyManager.apparent_value(profile.item)
		assert_eq(profile.archetype_id, "desperate_seller")
		assert_eq(profile.trade_id, "d2-c0")
		assert_eq(profile.item.uid, profile.trade_id)
		assert_eq(profile.item.day_acquired, GENERATED_DAY)
		assert_false(profile.item.inspected)
		assert_false(profile.item.defect_known)
		assert_between(profile.ask_factor, float(sell["ask_factor"][0]), float(sell["ask_factor"][1]))
		assert_between(profile.limit_factor, float(sell["limit_factor"][0]), float(sell["limit_factor"][1]))
		assert_eq(profile.opening_price, Money.nice(float(apparent) * profile.ask_factor))
		assert_eq(profile.limit, mini(profile.opening_price, Money.nice(float(apparent) * profile.limit_factor)))
		assert_between(profile.patience, int(type["patience"][0]), int(type["patience"][1]))
		assert_between(profile.concession, float(type["concession"][0]), float(type["concession"][1]))
		assert_eq(profile.sprite, String(type["sprite"]))


# --- buyers (contract proposal C) ---

func test_buyer_picks_an_item_within_reach() -> void:
	var cheap: ItemInstance = _stock("desk_fan", 1, "cheap")
	_stock("pocket_watch", 1000000, "dear")
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0, CHAPTER_ONE)
		assert_eq(profile.intent, CustomerProfile.INTENT_BUY)
		assert_eq(profile.item, cheap, "only the cheap item is within reach")


func test_with_nothing_within_reach_the_buyer_points_at_an_item_and_makes_no_offer() -> void:
	_stock("pocket_watch", 1000000, "dear-1")
	_stock("film_camera", 1000000, "dear-2")
	var reasons: Dictionary = {}
	for run_seed: int in ROLLS:
		TradingManager.reset(run_seed)
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0, CHAPTER_ONE)
		assert_not_null(profile.item, "the buyer points at a shelf item")
		assert_true(InventoryManager.has_item(profile.item.uid))
		watch_signals(TradingManager)
		TradingManager.open_trade(profile)
		assert_null(TradingManager.current())
		var closed: Negotiation = get_signal_parameters(TradingManager, "trade_closed")[0]
		var expected: String = Negotiation.NO_OFFER_TOO_EXPENSIVE if profile.budget >= profile.willing else Negotiation.NO_OFFER_BROWSE
		assert_eq(closed.no_offer, expected)
		reasons[closed.no_offer] = true
	assert_eq(reasons.size(), 2, "both reasons show up")


func test_generated_buyer_follows_the_opening_rules() -> void:
	var type: Dictionary = _type("bargain_hunter")
	var buy: Dictionary = type["buy"]
	_fill_shelf(1500)
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0)
		assert_eq(profile.archetype_id, "bargain_hunter")
		assert_between(profile.budget, int(buy["budget"][0]), int(buy["budget"][1]))
		assert_true(InventoryManager.has_item(profile.item.uid))
		var true_value: int = EconomyManager.true_value(profile.item)
		assert_between(profile.willing, Money.nice(float(true_value) * float(buy["want_factor"][0])), Money.nice(float(true_value) * float(buy["want_factor"][1])))
		assert_eq(profile.limit, mini(profile.willing, profile.budget))
		var base: float = float(mini(profile.item.asking_price, profile.limit))
		assert_between(profile.opening_price, maxi(1, Money.nice(base * float(buy["opening_factor"][0]))), maxi(1, Money.nice(base * float(buy["opening_factor"][1]))))
		assert_between(profile.patience, int(type["patience"][0]), int(type["patience"][1]))
		assert_between(profile.concession, float(type["concession"][0]), float(type["concession"][1]))


func test_buyer_judges_a_hidden_defect_by_true_value() -> void:
	var lemon: ItemInstance = _stock("film_camera", 1500, "lemon")
	lemon.defect_id = "lens_fungus"
	var type: Dictionary = _type("bargain_hunter")
	var true_value: int = EconomyManager.true_value(lemon)
	var highest: int = Money.nice(float(true_value) * float(type["buy"]["want_factor"][1]))
	for run_seed: int in 50:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0, CHAPTER_ONE)
		assert_lte(profile.willing, highest)


func test_buyer_budget_grows_with_the_shop_level() -> void:
	var type: Dictionary = _type("bargain_hunter")
	var bonus: float = float(DataLoader.shared().balance["shop"]["buyer_budget_per_level_bonus"])
	var level: int = 3
	var scale: float = 1.0 + bonus * float(level - 1)
	_fill_shelf(1500)
	var above_base: int = 0
	for run_seed: int in ROLLS:
		var profile: CustomerProfile = _customer_at(run_seed, GENERATED_DAY, 0, CHAPTER_TWO, level)
		assert_between(profile.budget, roundi(float(type["buy"]["budget"][0]) * scale), roundi(float(type["buy"]["budget"][1]) * scale))
		if profile.budget > int(type["buy"]["budget"][1]):
			above_base += 1
	assert_gt(above_base, 0)


# --- nothing is saved ---

func test_customer_manager_saves_nothing() -> void:
	_half_fill_shelf()
	_customer_at(SEED, GENERATED_DAY, 1)
	assert_eq(CustomerManager.to_dict(), {})
