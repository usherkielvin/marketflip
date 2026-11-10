extends GutTest
## The scripted camera customer of v0.1 (roadmap task 1.8). The roadmap fixes
## the item, its condition and the 1,800 ask. The hidden values are rolled
## from the Desperate Seller ranges with the seeded customer stream.

const SEED: int = 4242


func before_each() -> void:
	TestFixtures.reset_managers(5000, SEED)


func _first_customer(run_seed: int = SEED, index: int = 0) -> CustomerProfile:
	TestFixtures.reset_managers(5000, run_seed)
	CustomerManager.begin_day(1, index, 1)
	return CustomerManager.next_customer()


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


func test_hidden_values_stay_inside_the_archetype_ranges() -> void:
	var type: Dictionary = DataLoader.shared().customer_type("desperate_seller")
	var with_defect: int = 0
	for run_seed: int in 300:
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
func test_same_seed_day_and_index_give_the_same_customer() -> void:
	var a: CustomerProfile = _first_customer(SEED)
	var b: CustomerProfile = _first_customer(SEED)
	assert_eq(a.limit, b.limit)
	assert_eq(a.patience, b.patience)
	assert_eq(a.concession, b.concession)
	assert_eq(a.item.defect_id, b.item.defect_id)
	assert_eq(a.line("greet"), b.line("greet"))


func test_a_different_index_is_a_different_trade() -> void:
	var first: CustomerProfile = _first_customer(SEED, 0)
	var second: CustomerProfile = _first_customer(SEED, 1)
	assert_eq(second.trade_id, "d1-c1")
	assert_ne(first.trade_id, second.trade_id)
	assert_ne(first.item.uid, second.item.uid)


func test_queue_runs_out_after_the_days_customers() -> void:
	CustomerManager.begin_day(1, 0, 1)
	assert_true(CustomerManager.has_next())
	assert_eq(CustomerManager.customers_left(), 1)
	watch_signals(CustomerManager)
	assert_not_null(CustomerManager.next_customer())
	assert_signal_emit_count(CustomerManager, "customer_ready", 1)
	assert_false(CustomerManager.has_next())
	assert_eq(CustomerManager.customers_left(), 0)
	assert_null(CustomerManager.next_customer())
	assert_signal_emit_count(CustomerManager, "queue_empty", 1)
	assert_signal_emit_count(CustomerManager, "customer_ready", 1)


# CUS-3, early: a seller is not sent to a shelf with no room
func test_no_seller_comes_to_a_full_shelf() -> void:
	for i: int in InventoryManager.capacity():
		InventoryManager.add(TestFixtures.item("old_radio", "fair", "fill-%d" % i))
	CustomerManager.begin_day(1, 0, 1)
	assert_false(CustomerManager.has_next())
	assert_null(CustomerManager.next_customer())
