extends GutTest
## v0.1 session flow in GameManager (roadmap task 1.8): start state, autosave
## after a closed trade, resume on launch. Also TRD-4 across a real save file.


func before_each() -> void:
	assert_eq(SaveManager.save_dir, TestFixtures.TEST_SAVE_DIR, "tests must never write the real save")
	TestFixtures.clear_saves()
	TestFixtures.reset_managers(1)


func after_all() -> void:
	TestFixtures.clear_saves()


## What closing and reopening the app does to the managers.
func _relaunch() -> void:
	TestFixtures.reset_managers(1, 999)
	GameManager.launch()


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
	assert_ne(second.trade_id, first.trade_id)
	# Forcing the old trade back in must not settle it again.
	TradingManager.open_trade(first)
	TradingManager.accept()
	assert_null(TradingManager.current())
	assert_eq(FinanceManager.cash(), 5000 - 1800)
	assert_eq(InventoryManager.items().size(), 1)


# SAV-5, early: quitting mid-negotiation brings the same customer back
func test_launch_during_a_negotiation_returns_the_same_customer() -> void:
	GameManager.new_game(31)
	var first: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(first)
	TradingManager.accept()
	_relaunch()
	var before: CustomerProfile = CustomerManager.next_customer()
	TradingManager.open_trade(before)
	assert_not_null(TradingManager.current())
	_relaunch()
	var after: CustomerProfile = CustomerManager.next_customer()
	assert_eq(after.trade_id, before.trade_id)
	assert_eq(after.limit, before.limit)
	assert_eq(after.patience, before.patience)
	assert_eq(after.item.defect_id, before.item.defect_id)
	assert_null(TradingManager.current(), "an open negotiation is not saved")


func test_launch_with_a_corrupt_save_starts_a_new_game() -> void:
	var file: FileAccess = FileAccess.open(TestFixtures.TEST_SAVE_DIR.path_join(SaveManager.SAVE_FILE), FileAccess.WRITE)
	file.store_string("garbage")
	file.close()
	GameManager.launch()
	assert_eq(FinanceManager.cash(), 5000)
	assert_true(CustomerManager.has_next())
