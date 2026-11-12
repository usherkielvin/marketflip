extends GutTest
## GameManager: the state machine and the day (roadmap task 2.2, GAM-1,
## TRD-12, SAV-5), and the v0.1 session flow it keeps working (task 1.8):
## start state, autosave after a closed trade, resume on launch.

const S := preload("res://scripts/game_manager.gd").State

## docs/GAME_FLOW.md section 4, written out independently of the code.
const FLOW_TABLE: Dictionary = {
	S.MENU: [S.STORY, S.DAY_IDLE],
	S.STORY: [S.DAY_IDLE],
	S.DAY_IDLE: [S.DAY_OPEN],
	S.DAY_OPEN: [S.TRADING, S.DAY_SUMMARY],
	S.TRADING: [S.DAY_OPEN],
	S.DAY_SUMMARY: [S.DAY_IDLE, S.STORY, S.CHAPTER_FAILED],
	S.CHAPTER_FAILED: [S.DAY_IDLE],
}

var _opens_day_on_start: bool = true


func before_all() -> void:
	_opens_day_on_start = GameManager.opens_day_on_start


func before_each() -> void:
	assert_eq(SaveManager.save_dir, TestFixtures.TEST_SAVE_DIR, "tests must never write the real save")
	TestFixtures.clear_saves()
	TestFixtures.reset_managers(1)
	GameManager.opens_day_on_start = _opens_day_on_start


func after_each() -> void:
	GameManager.opens_day_on_start = _opens_day_on_start


func after_all() -> void:
	TestFixtures.clear_saves()


## What closing and reopening the app does to the managers.
func _relaunch() -> void:
	TestFixtures.reset_managers(1, 999)
	GameManager.launch()


## A new run that stops at DAY_IDLE, as it will once the Open Shop button exists.
func _new_game_idle(run_seed: int = 31) -> void:
	GameManager.opens_day_on_start = false
	GameManager.new_game(run_seed)


func _customers_per_day() -> int:
	var shop: Dictionary = DataLoader.shared().balance["shop"]
	var level: int = int(DataLoader.shared().balance["start"]["shop_level"])
	return int(shop["customers_base"]) + int(shop["customers_per_level"]) * level


func _serve_next_by_passing() -> CustomerProfile:
	var profile: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(profile)
	TradingManager.pass_trade()
	return profile


# --- GAM-1: state transitions ---

# GAM-1
func test_only_the_transitions_in_game_flow_are_allowed() -> void:
	for from: int in S.values():
		for to: int in S.values():
			var expected: bool = (FLOW_TABLE[from] as Array).has(to)
			assert_eq(GameManager.is_allowed(from, to), expected, "%s -> %s" % [S.keys()[from], S.keys()[to]])


# GAM-1
func test_an_unlisted_transition_is_refused_and_changes_nothing() -> void:
	assert_eq(GameManager.state, S.MENU)
	watch_signals(GameManager)
	for to: int in [S.DAY_OPEN, S.TRADING, S.DAY_SUMMARY, S.CHAPTER_FAILED, S.MENU]:
		assert_false(GameManager.change_state(to), S.keys()[to])
	assert_eq(GameManager.state, S.MENU)
	assert_signal_not_emitted(GameManager, "state_changed")


# GAM-1
func test_a_listed_transition_is_made_and_announced_once() -> void:
	watch_signals(GameManager)
	assert_true(GameManager.change_state(S.STORY))
	assert_true(GameManager.change_state(S.DAY_IDLE))
	assert_eq(GameManager.state, S.DAY_IDLE)
	assert_signal_emit_count(GameManager, "state_changed", 2)
	assert_eq(get_signal_parameters(GameManager, "state_changed", 1)[0], S.DAY_IDLE)


# GAM-1: the day's own methods only work from their listed states
func test_day_methods_refuse_the_wrong_state() -> void:
	assert_false(GameManager.open_day(), "not from MENU")
	assert_false(GameManager.close_day(), "not from MENU")
	assert_false(GameManager.next_day(), "not from MENU")
	_new_game_idle()
	assert_false(GameManager.close_day(), "not from DAY_IDLE")
	assert_false(GameManager.next_day(), "not from DAY_IDLE")
	assert_true(GameManager.open_day())
	assert_false(GameManager.open_day(), "not twice")
	assert_false(GameManager.next_day(), "not from DAY_OPEN")
	assert_eq(GameManager.state, S.DAY_OPEN)


func test_a_new_run_starts_at_the_menu() -> void:
	assert_eq(GameManager.state, S.MENU)


func test_a_trade_moves_the_day_into_trading_and_back() -> void:
	_new_game_idle()
	GameManager.open_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	assert_eq(GameManager.state, S.TRADING)
	TradingManager.pass_trade()
	assert_eq(GameManager.state, S.DAY_OPEN)


# --- opening, closing and advancing the day ---

func test_new_game_waits_for_the_shop_to_open() -> void:
	_new_game_idle()
	assert_eq(GameManager.state, S.DAY_IDLE)
	assert_eq(GameManager.day, 1)
	assert_false(CustomerManager.has_next(), "no customer before the shop opens")


func test_open_day_starts_the_queue_and_announces_the_day() -> void:
	_new_game_idle()
	watch_signals(GameManager)
	assert_true(GameManager.open_day())
	assert_eq(GameManager.state, S.DAY_OPEN)
	assert_signal_emit_count(GameManager, "day_started", 1)
	assert_eq(get_signal_parameters(GameManager, "day_started", 0)[0], 1)
	assert_eq(CustomerManager.customers_left(), _customers_per_day())


func test_customers_per_day_come_from_balance() -> void:
	assert_eq(GameManager.customers_today(), _customers_per_day())


func test_the_day_brings_its_customers_then_runs_out() -> void:
	_new_game_idle()
	GameManager.open_day()
	var first: CustomerProfile = _serve_next_by_passing()
	assert_eq(first.trade_id, "d1-c0", "the scripted camera seller opens day 1")
	for i: int in range(1, _customers_per_day()):
		assert_eq(_serve_next_by_passing().trade_id, "d1-c%d" % i)
	assert_false(CustomerManager.has_next())
	assert_eq(GameManager.customers_served_today, _customers_per_day())


func test_close_day_shows_the_summary_and_moves_to_the_next_day() -> void:
	_new_game_idle()
	GameManager.open_day()
	_serve_next_by_passing()
	watch_signals(GameManager)
	watch_signals(SaveManager)
	assert_true(GameManager.close_day())
	assert_eq(GameManager.state, S.DAY_SUMMARY)
	assert_signal_emit_count(GameManager, "day_ended", 1)
	var params: Array = get_signal_parameters(GameManager, "day_ended", 0)
	assert_eq(params[0], 1, "the closed day")
	assert_eq(GameManager.day, 2)
	assert_eq(GameManager.customers_served_today, 0)
	assert_false(CustomerManager.has_next(), "a closed day has no more customers")
	assert_signal_emitted(SaveManager, "saved")


func test_summary_reports_the_days_money() -> void:
	_new_game_idle()
	GameManager.open_day()
	# The scripted camera seller: inspect, then buy at the ask.
	TradingManager.open_trade(CustomerManager.next_customer())
	var fee: int = TradingManager.inspection_fee(TradingManager.current().profile.item)
	TradingManager.inspect()
	var price: int = TradingManager.current().price
	TradingManager.accept()
	# A sale of a belonging the same day.
	FinanceManager.record_sale(600, 0)
	GameManager.close_day()
	var summary: Dictionary = GameManager.last_summary
	assert_eq(summary[GameManager.SUMMARY_DAY], 1)
	assert_eq(summary[GameManager.SUMMARY_REVENUE], 600)
	assert_eq(summary[GameManager.SUMMARY_PURCHASES], price)
	assert_eq(summary[GameManager.SUMMARY_INSPECTIONS], fee)
	assert_eq(summary[GameManager.SUMMARY_PROFIT], 600)
	for key: String in summary:
		assert_typeof(summary[key], TYPE_INT, key)


func test_summary_holds_only_what_the_documents_define_today() -> void:
	_new_game_idle()
	GameManager.open_day()
	GameManager.close_day()
	var keys: Array = GameManager.last_summary.keys()
	keys.sort()
	var expected: Array = [GameManager.SUMMARY_DAY, GameManager.SUMMARY_REVENUE, GameManager.SUMMARY_PURCHASES,
			GameManager.SUMMARY_INSPECTIONS, GameManager.SUMMARY_PROFIT]
	expected.sort()
	assert_eq(keys, expected)


func test_next_day_returns_to_idle_and_the_new_day_brings_new_customers() -> void:
	_new_game_idle()
	GameManager.open_day()
	GameManager.close_day()
	assert_true(GameManager.next_day())
	assert_eq(GameManager.state, S.DAY_IDLE)
	assert_false(CustomerManager.has_next())
	watch_signals(GameManager)
	GameManager.open_day()
	assert_eq(get_signal_parameters(GameManager, "day_started", 0)[0], 2)
	assert_eq(CustomerManager.next_customer().trade_id, "d2-c0")


# TRD-12
func test_closing_the_day_during_a_trade_ends_it_as_a_pass() -> void:
	_new_game_idle()
	GameManager.open_day()
	var cash: int = FinanceManager.cash()
	watch_signals(TradingManager)
	var profile: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(profile)
	assert_eq(GameManager.state, S.TRADING)
	assert_true(GameManager.close_day())
	assert_null(TradingManager.current())
	assert_signal_emit_count(TradingManager, "trade_closed", 1)
	assert_eq(get_signal_parameters(TradingManager, "trade_closed", 0)[1], Negotiation.State.PASSED)
	assert_false(TradingManager.is_settled(profile.trade_id))
	assert_eq(FinanceManager.cash(), cash)
	assert_eq(InventoryManager.items().size(), 0)
	assert_eq(GameManager.state, S.DAY_SUMMARY)


# --- saving and resuming ---

func test_quitting_at_the_summary_resumes_on_the_next_day() -> void:
	_new_game_idle()
	GameManager.open_day()
	_serve_next_by_passing()
	GameManager.close_day()
	TestFixtures.reset_managers(1, 999)
	GameManager.opens_day_on_start = false
	assert_true(GameManager.continue_game())
	assert_eq(GameManager.day, 2)
	assert_eq(GameManager.customers_served_today, 0)
	assert_eq(GameManager.state, S.DAY_IDLE)


func test_resuming_a_day_already_under_way_lands_with_the_shop_open() -> void:
	_new_game_idle()
	GameManager.open_day()
	_serve_next_by_passing()
	TestFixtures.reset_managers(1, 999)
	GameManager.opens_day_on_start = false
	assert_true(GameManager.continue_game())
	assert_eq(GameManager.state, S.DAY_OPEN)
	assert_eq(CustomerManager.customers_left(), _customers_per_day() - 1)


# SAV-5
func test_load_mid_day_skips_served_customers_and_brings_back_the_next_one() -> void:
	_new_game_idle(57)
	GameManager.open_day()
	var served: Array[String] = []
	served.append(_serve_next_by_passing().trade_id)
	served.append(_serve_next_by_passing().trade_id)
	var before: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(before)
	# Quit mid-negotiation: the app saves on pause, the trade is not saved.
	SaveManager.save_game()
	TestFixtures.reset_managers(1, 999)
	assert_true(GameManager.continue_game())
	assert_null(TradingManager.current(), "an open negotiation is not saved")
	var after: CustomerProfile = CustomerManager.next_customer()
	assert_false(served.has(after.trade_id), "served customers do not return")
	assert_eq(after.trade_id, before.trade_id)
	assert_eq(after.archetype_id, before.archetype_id)
	assert_eq(after.intent, before.intent)
	assert_eq(after.opening_price, before.opening_price)
	assert_eq(after.limit, before.limit)
	assert_eq(after.patience, before.patience)
	assert_eq(after.concession, before.concession)
	assert_eq(after.budget, before.budget)
	if before.item != null:
		assert_eq(after.item.def.id, before.item.def.id)
		assert_eq(after.item.condition, before.item.condition)
		assert_eq(after.item.defect_id, before.item.defect_id)


func test_quit_to_menu_saves_and_does_not_count_the_open_trade() -> void:
	_new_game_idle()
	GameManager.open_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	watch_signals(SaveManager)
	GameManager.quit_to_menu()
	assert_eq(GameManager.state, S.MENU)
	assert_signal_emitted(SaveManager, "saved")
	TestFixtures.reset_managers(1, 999)
	GameManager.continue_game()
	assert_eq(GameManager.customers_served_today, 0)
	GameManager.open_day()
	assert_eq(CustomerManager.next_customer().trade_id, "d1-c0", "the same customer comes back")


# --- the v0.1 session the current scene still uses ---

func test_launch_opens_the_shop_while_there_is_no_open_shop_button() -> void:
	GameManager.launch()
	assert_eq(GameManager.state, S.DAY_OPEN)
	assert_true(CustomerManager.has_next())


func test_new_game_gives_the_v0_1_starting_state() -> void:
	GameManager.new_game(31)
	assert_eq(GameManager.run_seed, 31)
	assert_eq(GameManager.day, 1)
	assert_eq(GameManager.chapter, 2)
	assert_eq(GameManager.customers_served_today, 0)
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(InventoryManager.items().size(), 0)
	assert_true(CustomerManager.has_next())


func test_new_game_forgets_the_previous_run() -> void:
	GameManager.new_game(31)
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	GameManager.new_game(32)
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(InventoryManager.items().size(), 0)
	assert_false(TradingManager.is_settled("d1-c0"))
	assert_eq(GameManager.customers_served_today, 0)


func test_new_game_during_a_trade_starts_cleanly() -> void:
	GameManager.new_game(31)
	TradingManager.open_trade(CustomerManager.next_customer())
	GameManager.new_game(32)
	assert_null(TradingManager.current())
	assert_eq(GameManager.state, S.DAY_OPEN)
	TradingManager.open_trade(CustomerManager.next_customer())
	assert_eq(GameManager.state, S.TRADING)


# SAV-2
func test_launch_without_a_save_starts_a_new_game() -> void:
	GameManager.launch()
	assert_eq(FinanceManager.cash(), 5000)
	assert_true(CustomerManager.has_next())
	var profile: CustomerProfile = CustomerManager.next_customer()
	assert_eq(profile.opening_price, 1800)
	assert_eq(profile.item.def.id, "film_camera")


func test_settled_trade_is_saved_at_once() -> void:
	GameManager.new_game(31)
	watch_signals(SaveManager)
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	assert_signal_emit_count(SaveManager, "saved", 1)
	assert_true(SaveManager.has_save())
	assert_eq(GameManager.customers_served_today, 1)
	assert_eq(GameManager.last_settled_trade_id, "d1-c0")


func test_passed_customer_counts_as_served_but_not_as_settled() -> void:
	GameManager.new_game(31)
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.pass_trade()
	assert_eq(GameManager.customers_served_today, 1)
	assert_eq(GameManager.last_settled_trade_id, "")
	assert_eq(FinanceManager.cash(), 5000)


func test_launch_after_a_purchase_restores_cash_and_the_camera() -> void:
	GameManager.new_game(31)
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	_relaunch()
	assert_eq(GameManager.run_seed, 31)
	assert_eq(FinanceManager.cash(), 5000 - 1800)
	var shelf: Array[ItemInstance] = InventoryManager.items()
	assert_eq(shelf.size(), 1)
	assert_eq(shelf[0].def.id, "film_camera")
	assert_eq(shelf[0].cost_paid, 1800)


# TRD-4 after a reload: the served customer does not come back
func test_launch_after_a_purchase_brings_a_new_customer_not_the_old_one() -> void:
	GameManager.new_game(31)
	var first: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(first)
	TradingManager.accept()
	_relaunch()
	var second: CustomerProfile = CustomerManager.next_customer()
	assert_not_null(second)
	assert_eq(second.trade_id, "d1-c1")
	# Forcing the old trade back in must not settle it again.
	TradingManager.pass_trade()
	TradingManager.open_trade(first)
	TradingManager.accept()
	assert_null(TradingManager.current())
	assert_eq(FinanceManager.cash(), 5000 - 1800)
	assert_eq(InventoryManager.items().size(), 1)


func test_launch_with_a_corrupt_save_starts_a_new_game() -> void:
	var file: FileAccess = FileAccess.open(TestFixtures.TEST_SAVE_DIR.path_join(SaveManager.SAVE_FILE), FileAccess.WRITE)
	file.store_string("garbage")
	file.close()
	GameManager.launch()
	assert_eq(FinanceManager.cash(), 5000)
	assert_true(CustomerManager.has_next())
