extends GutTest
## Menu gating and inventory overlays must never change a running trade.

const GARAGE: PackedScene = preload("res://scenes/garage_sale.tscn")


func before_each() -> void:
	TestFixtures.clear_saves()
	TestFixtures.reset_managers(4321, 31)


func after_all() -> void:
	TestFixtures.clear_saves()


func test_menu_does_not_start_or_overwrite_a_session() -> void:
	var scene: Node = add_child_autofree(GARAGE.instantiate())
	assert_true(scene.has_method("start_session"))
	assert_eq(FinanceManager.cash(), 4321)
	assert_null(TradingManager.current())
	assert_false(SaveManager.has_save())


func test_continue_restores_cash_and_inventory() -> void:
	GameManager.new_game(31)
	GameManager.open_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	TestFixtures.reset_managers(1, 1)
	var scene: Node = add_child_autofree(GARAGE.instantiate())
	if not scene.has_method("start_session"):
		fail_test("Missing menu start_session entry point")
		return
	scene.call("start_session", false)
	assert_eq(FinanceManager.cash(), 3200)
	assert_eq(InventoryManager.items().size(), 1)


func test_inventory_is_blocked_during_an_open_trade() -> void:
	var scene: Node = add_child_autofree(GARAGE.instantiate())
	if not scene.has_method("show_inventory"):
		fail_test("Missing inventory entry point")
		return
	TradingManager.open_trade(TestFixtures.seller("overlay-test", TestFixtures.item(), 1800, 1200))
	assert_false(scene.call("show_inventory"))
	assert_eq(FinanceManager.cash(), 4321)
	assert_true(TradingManager.current().is_open())


func test_new_game_replaces_old_save_only_after_confirmation() -> void:
	GameManager.new_game(31)
	GameManager.open_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	var scene: Node = add_child_autofree(GARAGE.instantiate())
	var screens: MarketScreens = scene.get_node("UI/MarketScreens") as MarketScreens
	screens.call("_request_new")
	assert_eq(FinanceManager.cash(), 3200, "asking for confirmation cannot reset progress")
	scene.call("start_session", true)
	TestFixtures.reset_managers(1, 1)
	assert_true(SaveManager.load_game())
	assert_eq(FinanceManager.cash(), 5000, "a confirmed new run replaces the previous save")
	assert_eq(InventoryManager.items().size(), 0)


func test_menu_pauses_and_continue_keeps_the_current_session() -> void:
	var scene: Node = add_child_autofree(GARAGE.instantiate())
	scene.call("start_session", true)
	var screens: MarketScreens = scene.get_node("UI/MarketScreens") as MarketScreens
	FinanceManager.spend(100, "inspection")
	screens.show_menu()
	assert_true(get_tree().paused)
	scene.call("start_session", false)
	assert_false(get_tree().paused)
	assert_eq(FinanceManager.cash(), 4900, "Continue must not reload and discard live changes")
