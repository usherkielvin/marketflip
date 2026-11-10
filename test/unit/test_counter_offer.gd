extends GutTest
## What the offer stepper may send (roadmap task 1.7). A counter is valid only
## when 1 <= p < ask and p <= cash (docs/GAME_DESIGN.md section 6), and the
## stepper starts at 80% of the ask: 1,450 for the 1,800 camera (section 7).

const ASK: int = 1800
const LIMIT: int = 1000


func before_each() -> void:
	TestFixtures.reset_managers(5000)


func _open(ask: int = ASK) -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "d1-c0")
	TradingManager.open_trade(TestFixtures.seller("d1-c0", camera, ask, mini(LIMIT, ask)))


func test_step_follows_the_rounding_step_of_the_price() -> void:
	var valuation: Dictionary = DataLoader.shared().balance["valuation"]
	assert_eq(Money.step_for(1800), int(valuation["nice_step_from_mid"]))
	assert_eq(Money.step_for(1000), int(valuation["nice_step_from_mid"]))
	assert_eq(Money.step_for(999), int(valuation["nice_step_below_mid"]))
	assert_eq(Money.step_for(200), int(valuation["nice_step_below_mid"]))
	assert_eq(Money.step_for(199), int(valuation["nice_step_below_low"]))


func test_camera_example_starts_at_1450() -> void:
	_open()
	assert_eq(TradingManager.counter_step(), 50)
	assert_eq(TradingManager.suggested_counter(), 1450)


func test_highest_counter_is_one_step_under_the_ask() -> void:
	_open()
	assert_eq(TradingManager.max_counter(), 1750)


func test_counter_range_never_exceeds_cash() -> void:
	FinanceManager.start_with(1020)
	_open()
	assert_eq(TradingManager.max_counter(), 1000)
	assert_eq(TradingManager.suggested_counter(), 1000)


func test_no_counter_is_possible_with_less_cash_than_one_step() -> void:
	FinanceManager.start_with(30)
	_open()
	assert_eq(TradingManager.max_counter(), 0)
	assert_eq(TradingManager.suggested_counter(), 0)


func test_range_follows_the_price_as_it_drops() -> void:
	_open()
	TradingManager.counter(900)
	assert_eq(TradingManager.current().price, 1500)
	assert_eq(TradingManager.max_counter(), 1450)


func test_every_suggested_and_highest_counter_is_a_valid_counter() -> void:
	for ask: int in [60, 195, 200, 640, 1000, 1050, 1800, 4950]:
		TestFixtures.reset_managers(5000)
		_open(ask)
		for offer: int in [TradingManager.suggested_counter(), TradingManager.max_counter(), TradingManager.counter_step()]:
			assert_gt(offer, 0, "ask %d" % ask)
			assert_lt(offer, ask, "ask %d" % ask)


func test_helpers_are_zero_with_no_open_trade() -> void:
	assert_eq(TradingManager.counter_step(), 0)
	assert_eq(TradingManager.max_counter(), 0)
	assert_eq(TradingManager.suggested_counter(), 0)


func test_trend_is_flat_while_demand_is_fixed() -> void:
	assert_almost_eq(EconomyManager.trend("electronics"), 0.0, 0.0001)
