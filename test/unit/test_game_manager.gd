extends GutTest
## GameManager and GameState: the states and the day (roadmap task 2.2,
## docs/M2_CONTRACT.md sections 3, 4 and 9). GAM-1, GAM-4, GAM-5, TRD-12,
## FIN-10, SAV-5, and the v0.1 session flow the launch() shim keeps working.

const S: Dictionary = GameState.Id

## docs/M2_CONTRACT.md section 3 with GAME_FLOW section 4, written out
## independently of the code: MENU is reachable from every other state.
const FLOW_TABLE: Dictionary = {
	GameState.Id.MENU: [GameState.Id.STORY, GameState.Id.DAY_IDLE],
	GameState.Id.STORY: [GameState.Id.DAY_IDLE, GameState.Id.MENU],
	GameState.Id.DAY_IDLE: [GameState.Id.DAY_OPEN, GameState.Id.MENU],
	GameState.Id.DAY_OPEN: [GameState.Id.TRADING, GameState.Id.DAY_SUMMARY, GameState.Id.MENU],
	GameState.Id.TRADING: [GameState.Id.DAY_OPEN, GameState.Id.MENU],
	GameState.Id.DAY_SUMMARY: [GameState.Id.DAY_IDLE, GameState.Id.STORY, GameState.Id.CHAPTER_FAILED, GameState.Id.MENU],
	GameState.Id.CHAPTER_FAILED: [GameState.Id.DAY_IDLE, GameState.Id.MENU],
}

const SUMMARY_KEYS: Array[String] = [
	"day", "customers_served", "items_bought", "items_sold", "revenue",
	"purchases", "inspection_fees", "profit", "cash_start", "cash_end",
]


func before_each() -> void:
	assert_eq(SaveManager.save_dir, TestFixtures.TEST_SAVE_DIR, "tests must never write the real save")
	TestFixtures.clear_saves()
	TestFixtures.reset_managers(1)


func after_all() -> void:
	TestFixtures.clear_saves()


## What closing and reopening the app does to the managers.
func _restart_app() -> void:
	TestFixtures.reset_managers(1, 999)


func _relaunch() -> void:
	_restart_app()
	GameManager.launch()


func _new_day(run_seed: int = 31) -> void:
	GameManager.new_game(run_seed)
	GameManager.open_day()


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
func test_game_state_allows_only_the_listed_transitions() -> void:
	for from: int in S.values():
		for to: int in S.values():
			var expected: bool = (FLOW_TABLE[from] as Array).has(to)
			assert_eq(GameState.can_go(from, to), expected, "%s -> %s" % [S.keys()[from], S.keys()[to]])


# GAM-1: the methods refuse the states the contract does not allow them in
func test_day_methods_refuse_the_wrong_state_and_change_nothing() -> void:
	watch_signals(GameManager)
	assert_eq(GameManager.state, GameState.Id.MENU)
	assert_false(GameManager.open_day(), "open_day from MENU")
	assert_false(GameManager.close_day(), "close_day from MENU")
	assert_false(GameManager.next_day(), "next_day from MENU")
	assert_false(GameManager.quit_to_menu(), "quit_to_menu from MENU")
	assert_eq(GameManager.state, GameState.Id.MENU)
	assert_signal_not_emitted(GameManager, "state_changed")
	GameManager.new_game(31)
	assert_false(GameManager.close_day(), "close_day from DAY_IDLE")
	assert_false(GameManager.next_day(), "next_day from DAY_IDLE")
	assert_true(GameManager.open_day())
	assert_false(GameManager.open_day(), "open_day twice")
	assert_false(GameManager.next_day(), "next_day from DAY_OPEN")
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)


func test_a_trade_moves_the_day_into_trading_and_back() -> void:
	_new_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	assert_eq(GameManager.state, GameState.Id.TRADING)
	assert_false(GameManager.open_day())
	assert_false(GameManager.next_day())
	TradingManager.pass_trade()
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)


# --- new game, opening and closing the day ---

func test_new_game_gives_the_v0_1_start_at_the_open_shop_prompt() -> void:
	watch_signals(SaveManager)
	GameManager.new_game(31)
	assert_eq(GameManager.state, GameState.Id.DAY_IDLE)
	assert_eq(GameManager.run_seed, 31)
	assert_eq(GameManager.day, 1)
	assert_eq(GameManager.chapter, 2)
	assert_eq(GameManager.shop_level, 1)
	assert_eq(GameManager.customers_served_today, 0)
	assert_false(GameManager.day_open)
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(InventoryManager.items().size(), 0)
	assert_false(CustomerManager.has_next(), "no customer before the shop opens")
	assert_signal_emitted(SaveManager, "saved")


func test_open_day_starts_the_queue_announces_the_day_and_saves() -> void:
	GameManager.new_game(31)
	watch_signals(GameManager)
	watch_signals(SaveManager)
	assert_true(GameManager.open_day())
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)
	assert_true(GameManager.day_open)
	assert_signal_emit_count(GameManager, "day_started", 1)
	assert_eq(get_signal_parameters(GameManager, "day_started", 0)[0], 1)
	assert_signal_emitted(SaveManager, "saved")
	assert_eq(CustomerManager.customers_left(), _customers_per_day())


func test_customers_per_day_come_from_balance() -> void:
	assert_eq(GameManager.customers_today(), _customers_per_day())


func test_the_scripted_camera_seller_opens_day_one() -> void:
	_new_day()
	var first: CustomerProfile = _serve_next_by_passing()
	assert_eq(first.trade_id, "d1-c0")
	assert_eq(first.item.def.id, "film_camera")
	assert_eq(first.opening_price, 1800)


# GAM-4
func test_the_day_closes_by_itself_when_the_queue_runs_out() -> void:
	_new_day()
	watch_signals(GameManager)
	for i: int in _customers_per_day():
		assert_eq(_serve_next_by_passing().trade_id, "d1-c%d" % i)
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)
	assert_null(CustomerManager.next_customer(), "nobody is left")
	assert_eq(GameManager.state, GameState.Id.DAY_SUMMARY)
	assert_signal_emit_count(GameManager, "day_ended", 1)
	assert_eq(get_signal_parameters(GameManager, "day_ended", 0)[0], 1)
	assert_eq(GameManager.day, 2)
	var summary: Dictionary = get_signal_parameters(GameManager, "day_ended", 0)[1]
	assert_eq(summary["customers_served"], _customers_per_day())
	assert_null(CustomerManager.next_customer())
	assert_signal_emit_count(GameManager, "day_ended", 1, "the summary is emitted once")


func test_close_day_shows_the_summary_and_advances_the_day() -> void:
	_new_day()
	_serve_next_by_passing()
	watch_signals(GameManager)
	watch_signals(SaveManager)
	assert_true(GameManager.close_day())
	assert_eq(GameManager.state, GameState.Id.DAY_SUMMARY)
	assert_signal_emit_count(GameManager, "day_ended", 1)
	assert_eq(get_signal_parameters(GameManager, "day_ended", 0)[0], 1, "the day that ended")
	assert_eq(GameManager.day, 2)
	assert_eq(GameManager.customers_served_today, 0)
	assert_false(GameManager.day_open)
	assert_false(CustomerManager.has_next(), "a closed day has no more customers")
	assert_signal_emitted(SaveManager, "saved")
	assert_eq(GameManager.last_summary()["day"], 1)


func test_the_summary_has_exactly_the_contract_keys_all_int() -> void:
	_new_day()
	GameManager.close_day()
	var summary: Dictionary = GameManager.last_summary()
	var keys: Array = summary.keys()
	keys.sort()
	var expected: Array = SUMMARY_KEYS.duplicate()
	expected.sort()
	assert_eq(keys, expected)
	for key: String in summary:
		assert_typeof(summary[key], TYPE_INT, key)


# FIN-10 and FIN-9 through a real day
func test_summary_reports_the_days_trading() -> void:
	_new_day()
	var cash_start: int = FinanceManager.cash()
	# The scripted camera seller: inspect, then buy at the ask.
	TradingManager.open_trade(CustomerManager.next_customer())
	var camera: ItemInstance = TradingManager.current().profile.item
	var fee: int = TradingManager.inspection_fee(camera)
	TradingManager.inspect()
	var price: int = TradingManager.current().price
	TradingManager.accept()
	# Sell the camera to a buyer at 2,600.
	var buyer: CustomerProfile = TestFixtures.buyer("test-buyer", camera, 2600, 3000)
	camera.asking_price = 3000
	TradingManager.open_trade(buyer)
	TradingManager.accept()
	GameManager.close_day()
	var summary: Dictionary = GameManager.last_summary()
	assert_eq(summary["day"], 1)
	assert_eq(summary["customers_served"], 2)
	assert_eq(summary["items_bought"], 1)
	assert_eq(summary["items_sold"], 1)
	assert_eq(summary["revenue"], 2600)
	assert_eq(summary["purchases"], price)
	assert_eq(summary["inspection_fees"], fee)
	assert_eq(summary["profit"], 2600 - price)
	assert_eq(summary["cash_start"], cash_start)
	assert_eq(summary["cash_end"], FinanceManager.cash())
	assert_eq(summary["cash_end"] - summary["cash_start"], summary["revenue"] - summary["purchases"] - summary["inspection_fees"])


# FIN-10: only that day's entries count
func test_the_second_days_summary_counts_only_the_second_day() -> void:
	_new_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	GameManager.close_day()
	GameManager.next_day()
	GameManager.open_day()
	var cash_start: int = FinanceManager.cash()
	GameManager.close_day()
	var summary: Dictionary = GameManager.last_summary()
	assert_eq(summary["day"], 2)
	assert_eq(summary["purchases"], 0)
	assert_eq(summary["items_bought"], 0)
	assert_eq(summary["cash_start"], cash_start)
	assert_eq(summary["cash_end"], cash_start)


func test_next_day_returns_to_idle_and_brings_new_customers() -> void:
	_new_day()
	GameManager.close_day()
	assert_true(GameManager.next_day())
	assert_eq(GameManager.state, GameState.Id.DAY_IDLE)
	assert_eq(GameManager.day, 2)
	assert_false(CustomerManager.has_next())
	watch_signals(GameManager)
	GameManager.open_day()
	assert_eq(get_signal_parameters(GameManager, "day_started", 0)[0], 2)
	assert_eq(CustomerManager.next_customer().trade_id, "d2-c0")


# TRD-12
func test_closing_the_day_during_a_trade_ends_it_as_a_pass() -> void:
	_new_day()
	var cash: int = FinanceManager.cash()
	watch_signals(TradingManager)
	var profile: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(profile)
	assert_eq(GameManager.state, GameState.Id.TRADING)
	assert_true(GameManager.close_day())
	assert_null(TradingManager.current())
	assert_signal_emit_count(TradingManager, "trade_closed", 1)
	assert_eq(get_signal_parameters(TradingManager, "trade_closed", 0)[1], Negotiation.State.PASSED)
	assert_false(TradingManager.is_settled(profile.trade_id))
	assert_eq(FinanceManager.cash(), cash)
	assert_eq(InventoryManager.items().size(), 0)
	assert_eq(GameManager.state, GameState.Id.DAY_SUMMARY)
	assert_eq(GameManager.last_summary()["customers_served"], 1)


# --- quitting and continuing ---

func test_continue_without_a_save_returns_false_and_changes_nothing() -> void:
	watch_signals(GameManager)
	assert_false(GameManager.continue_game())
	assert_eq(GameManager.state, GameState.Id.MENU)
	assert_signal_not_emitted(GameManager, "state_changed")


func test_quitting_on_the_summary_continues_at_the_next_days_open_shop_prompt() -> void:
	_new_day()
	_serve_next_by_passing()
	GameManager.close_day()
	_restart_app()
	assert_true(GameManager.continue_game())
	assert_eq(GameManager.day, 2)
	assert_eq(GameManager.customers_served_today, 0)
	assert_eq(GameManager.state, GameState.Id.DAY_IDLE)
	assert_eq(GameManager.last_summary(), {}, "the summary is not saved")


func test_continue_into_an_open_day_reopens_it() -> void:
	_new_day()
	_serve_next_by_passing()
	_restart_app()
	watch_signals(GameManager)
	assert_true(GameManager.continue_game())
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)
	assert_signal_emit_count(GameManager, "day_started", 1)
	assert_eq(CustomerManager.customers_left(), _customers_per_day() - 1)


func test_continue_into_an_opened_day_with_nobody_served_yet_reopens_it() -> void:
	_new_day()
	_restart_app()
	assert_true(GameManager.continue_game())
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)
	assert_eq(CustomerManager.next_customer().trade_id, "d1-c0")


# SAV-5
func test_load_mid_day_skips_served_customers_and_brings_back_the_next_one() -> void:
	_new_day(57)
	var served: Array[String] = []
	served.append(_serve_next_by_passing().trade_id)
	served.append(_serve_next_by_passing().trade_id)
	var before: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(before)
	# The app is paused and killed mid-negotiation.
	GameManager.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_restart_app()
	assert_true(GameManager.continue_game())
	assert_null(TradingManager.current(), "an open negotiation is not saved")
	var after: CustomerProfile = CustomerManager.next_customer()
	assert_false(served.has(after.trade_id), "served customers do not return")
	_assert_same_customer(after, before)


# GAM-5
func test_quit_to_menu_during_a_trade_then_continue_brings_the_customer_back() -> void:
	_new_day()
	_serve_next_by_passing()
	var before: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(before)
	var cash: int = FinanceManager.cash()
	watch_signals(TradingManager)
	watch_signals(SaveManager)
	assert_true(GameManager.quit_to_menu())
	assert_eq(GameManager.state, GameState.Id.MENU)
	assert_null(TradingManager.current())
	assert_signal_not_emitted(TradingManager, "trade_closed")
	assert_signal_emitted(SaveManager, "saved")
	assert_eq(GameManager.customers_served_today, 1, "the customer at the counter is not counted")
	assert_false(CustomerManager.has_next())
	assert_true(GameManager.continue_game())
	assert_eq(FinanceManager.cash(), cash, "nothing settled")
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)
	_assert_same_customer(CustomerManager.next_customer(), before)


func test_new_game_from_the_middle_of_a_trade_starts_cleanly() -> void:
	_new_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	GameManager.new_game(32)
	assert_null(TradingManager.current())
	assert_eq(GameManager.state, GameState.Id.DAY_IDLE)
	GameManager.open_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	assert_eq(GameManager.state, GameState.Id.TRADING)


func test_the_app_pausing_saves_except_at_the_menu() -> void:
	watch_signals(SaveManager)
	GameManager.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert_signal_not_emitted(SaveManager, "saved")
	GameManager.new_game(31)
	var saves: Array[int] = [0]
	var count: Callable = func() -> void: saves[0] += 1
	SaveManager.saved.connect(count)
	GameManager.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	SaveManager.saved.disconnect(count)
	assert_eq(saves[0], 1)


func _assert_same_customer(after: CustomerProfile, before: CustomerProfile) -> void:
	assert_eq(after.trade_id, before.trade_id)
	assert_eq(after.archetype_id, before.archetype_id)
	assert_eq(after.intent, before.intent)
	assert_eq(after.opening_price, before.opening_price)
	assert_eq(after.limit, before.limit)
	assert_eq(after.patience, before.patience)
	assert_eq(after.concession, before.concession)
	assert_eq(after.budget, before.budget)
	assert_eq(after.item.def.id, before.item.def.id)
	assert_eq(after.item.condition, before.item.condition)
	assert_eq(after.item.defect_id, before.item.defect_id)


# --- the launch() shim the current scene still uses ---

func test_launch_opens_the_shop() -> void:
	GameManager.launch()
	assert_eq(GameManager.state, GameState.Id.DAY_OPEN)
	assert_true(CustomerManager.has_next())


# SAV-2
func test_launch_without_a_save_starts_a_new_game() -> void:
	GameManager.launch()
	assert_eq(FinanceManager.cash(), 5000)
	var profile: CustomerProfile = CustomerManager.next_customer()
	assert_eq(profile.opening_price, 1800)
	assert_eq(profile.item.def.id, "film_camera")


func test_new_game_forgets_the_previous_run() -> void:
	_new_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	GameManager.new_game(32)
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(InventoryManager.items().size(), 0)
	assert_false(TradingManager.is_settled("d1-c0"))
	assert_eq(GameManager.customers_served_today, 0)


func test_settled_trade_is_saved_at_once() -> void:
	_new_day()
	watch_signals(SaveManager)
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	assert_signal_emit_count(SaveManager, "saved", 1)
	assert_true(SaveManager.has_save())
	assert_eq(GameManager.customers_served_today, 1)
	assert_eq(GameManager.last_settled_trade_id, "d1-c0")


func test_passed_customer_counts_as_served_but_not_as_settled() -> void:
	_new_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.pass_trade()
	assert_eq(GameManager.customers_served_today, 1)
	assert_eq(GameManager.last_settled_trade_id, "")
	assert_eq(FinanceManager.cash(), 5000)


func test_launch_after_a_purchase_restores_cash_and_the_camera() -> void:
	_new_day()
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
func test_launch_after_a_purchase_brings_the_next_customer_not_the_old_one() -> void:
	_new_day()
	var first: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(first)
	TradingManager.accept()
	_relaunch()
	var second: CustomerProfile = CustomerManager.next_customer()
	assert_not_null(second)
	assert_eq(second.trade_id, "d1-c1")
	# Forcing the old trade back in must not settle it again.
	TradingManager.open_trade(first)
	TradingManager.accept()
	assert_eq(FinanceManager.cash(), 5000 - 1800)
	assert_eq(InventoryManager.items().size(), 1)


func test_launch_with_a_corrupt_save_starts_a_new_game() -> void:
	var file: FileAccess = FileAccess.open(TestFixtures.TEST_SAVE_DIR.path_join(SaveManager.SAVE_FILE), FileAccess.WRITE)
	file.store_string("garbage")
	file.close()
	GameManager.launch()
	assert_eq(FinanceManager.cash(), 5000)
	assert_true(CustomerManager.has_next())
