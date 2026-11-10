extends GutTest
## TradingManager: inspection and single settlement (roadmap task 1.3).
## TRD-1 to TRD-4, TRD-6 to TRD-9, plus NEG-6 and NEG-7 through the manager.
## The camera at Good condition and starting demand has an apparent value of
## 2000, so the inspection fee is 100.

const ASK: int = 1800
const LIMIT: int = 1000
const START_CASH: int = 5000
const FEE: int = 100


func before_each() -> void:
	TestFixtures.reset_managers(START_CASH)


func _camera(defect_id: String = "") -> ItemInstance:
	return TestFixtures.item("film_camera", "good", "d1-c0", defect_id)


func _open(defect_id: String = "", trade_id: String = "d1-c0", patience: int = 3) -> Negotiation:
	var profile: CustomerProfile = TestFixtures.seller(trade_id, _camera(defect_id), ASK, LIMIT, patience)
	TradingManager.open_trade(profile)
	return TradingManager.current()


func _fill_shelf() -> void:
	for i: int in InventoryManager.capacity():
		InventoryManager.add(TestFixtures.item("old_radio", "fair", "fill-%d" % i))


func test_open_trade_announces_the_negotiation() -> void:
	watch_signals(TradingManager)
	var n: Negotiation = _open()
	assert_not_null(n)
	assert_eq(n.price, ASK)
	assert_signal_emit_count(TradingManager, "trade_opened", 1)


func test_only_one_trade_can_be_open() -> void:
	var first: Negotiation = _open()
	watch_signals(TradingManager)
	TradingManager.open_trade(TestFixtures.seller("d1-c1", _camera(), 900, 500))
	assert_same(TradingManager.current(), first)
	assert_signal_not_emitted(TradingManager, "trade_opened")


# TRD-3
func test_buy_moves_cash_and_puts_the_item_on_the_shelf() -> void:
	_open()
	watch_signals(TradingManager)
	TradingManager.accept()
	assert_eq(FinanceManager.cash(), START_CASH - ASK)
	var shelf: Array[ItemInstance] = InventoryManager.items()
	assert_eq(shelf.size(), 1)
	assert_eq(shelf[0].uid, "d1-c0")
	assert_eq(shelf[0].cost_paid, ASK)
	assert_null(TradingManager.current())
	assert_signal_emit_count(TradingManager, "trade_closed", 1)
	var params: Array = get_signal_parameters(TradingManager, "trade_closed", 0)
	assert_eq(params[1], Negotiation.State.DEAL)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger.size(), 1)
	assert_eq(ledger[0]["type"], FinanceManager.TYPE_PURCHASE)
	assert_eq(ledger[0]["amount"], -ASK)


# TRD-3 through a counter the seller accepts
func test_counter_deal_settles_at_the_counter_price() -> void:
	_open()
	watch_signals(TradingManager)
	TradingManager.counter(1200)
	assert_eq(FinanceManager.cash(), START_CASH - 1200)
	assert_eq(InventoryManager.items().size(), 1)
	assert_eq(InventoryManager.items()[0].cost_paid, 1200)
	assert_signal_emit_count(TradingManager, "trade_closed", 1)


# TRD-1
func test_buy_without_enough_cash_is_refused() -> void:
	FinanceManager.start_with(ASK - 1)
	var n: Negotiation = _open()
	watch_signals(TradingManager)
	TradingManager.accept()
	assert_eq(FinanceManager.cash(), ASK - 1)
	assert_eq(InventoryManager.items().size(), 0)
	assert_eq(n.state, Negotiation.State.OPEN, "the trade stays open")
	assert_same(TradingManager.current(), n)
	assert_signal_emit_count(TradingManager, "action_refused", 1)
	assert_eq(get_signal_parameters(TradingManager, "action_refused", 0), [TradingManager.REFUSED_NOT_ENOUGH_CASH])
	assert_signal_not_emitted(TradingManager, "trade_closed")


# TRD-2
func test_buy_with_a_full_shelf_is_refused_before_cash_moves() -> void:
	_fill_shelf()
	var n: Negotiation = _open()
	watch_signals(TradingManager)
	watch_signals(FinanceManager)
	TradingManager.accept()
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_signal_not_emitted(FinanceManager, "cash_changed")
	assert_eq(InventoryManager.items().size(), InventoryManager.capacity())
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(get_signal_parameters(TradingManager, "action_refused", 0), [TradingManager.REFUSED_SHELF_FULL])


# TRD-2 through a counter
func test_counter_with_a_full_shelf_is_refused_and_costs_no_patience() -> void:
	_fill_shelf()
	var n: Negotiation = _open()
	TradingManager.counter(1200)
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.patience, 3)


# TRD-4: two calls
func test_second_accept_does_nothing() -> void:
	_open()
	watch_signals(TradingManager)
	TradingManager.accept()
	TradingManager.accept()
	assert_eq(FinanceManager.cash(), START_CASH - ASK)
	assert_eq(InventoryManager.items().size(), 1)
	assert_eq(FinanceManager.ledger().size(), 1)
	assert_signal_emit_count(TradingManager, "trade_closed", 1)


# TRD-4: the same trade offered again in the same session
func test_settled_trade_cannot_be_opened_again() -> void:
	_open()
	TradingManager.accept()
	watch_signals(TradingManager)
	_open()
	assert_null(TradingManager.current())
	TradingManager.accept()
	assert_eq(FinanceManager.cash(), START_CASH - ASK)
	assert_eq(InventoryManager.items().size(), 1)
	assert_signal_not_emitted(TradingManager, "trade_opened")
	assert_eq(get_signal_parameters(TradingManager, "action_refused", 0), [TradingManager.REFUSED_ALREADY_SETTLED])


# TRD-4: after a reload
func test_settled_trade_stays_settled_after_a_reload() -> void:
	_open()
	TradingManager.accept()
	var trading: Dictionary = JSON.parse_string(JSON.stringify(TradingManager.to_dict()))
	var finance: Dictionary = JSON.parse_string(JSON.stringify(FinanceManager.to_dict()))
	var inventory: Dictionary = JSON.parse_string(JSON.stringify(InventoryManager.to_dict()))
	TestFixtures.reset_managers(START_CASH)
	TradingManager.from_dict(trading)
	FinanceManager.from_dict(finance)
	InventoryManager.from_dict(inventory)
	assert_true(TradingManager.is_settled("d1-c0"))
	_open()
	TradingManager.accept()
	assert_null(TradingManager.current())
	assert_eq(FinanceManager.cash(), START_CASH - ASK)
	assert_eq(InventoryManager.items().size(), 1)


func test_passed_trade_is_not_recorded_as_settled() -> void:
	_open()
	TradingManager.pass_trade()
	assert_false(TradingManager.is_settled("d1-c0"))


func test_haggling_counter_updates_the_trade() -> void:
	var n: Negotiation = _open()
	watch_signals(TradingManager)
	TradingManager.counter(900)
	assert_eq(n.price, 1500)
	assert_eq(n.patience, 2)
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_signal_emit_count(TradingManager, "trade_updated", 1)
	var params: Array = get_signal_parameters(TradingManager, "trade_updated", 0)
	assert_eq(params[1], Negotiation.Reaction.CLOSE)
	assert_signal_not_emitted(TradingManager, "trade_closed")


func test_walk_away_closes_the_trade_without_moving_anything() -> void:
	_open("", "d1-c0", 1)
	watch_signals(TradingManager)
	TradingManager.counter(900)
	assert_null(TradingManager.current())
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_eq(InventoryManager.items().size(), 0)
	assert_signal_emit_count(TradingManager, "trade_closed", 1)
	assert_eq(get_signal_parameters(TradingManager, "trade_closed", 0)[1], Negotiation.State.WALKED)


func test_pass_closes_the_trade_without_moving_anything() -> void:
	_open()
	watch_signals(TradingManager)
	TradingManager.pass_trade()
	assert_null(TradingManager.current())
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_eq(InventoryManager.items().size(), 0)
	assert_eq(FinanceManager.ledger().size(), 0)
	assert_eq(get_signal_parameters(TradingManager, "trade_closed", 0)[1], Negotiation.State.PASSED)


# NEG-6: zero, negative, at or above the ask
func test_invalid_counters_are_ignored() -> void:
	var n: Negotiation = _open()
	watch_signals(TradingManager)
	for bad: int in [0, -1, ASK, ASK + 1]:
		TradingManager.counter(bad)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.price, ASK)
	assert_eq(n.patience, 3)
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_signal_not_emitted(TradingManager, "trade_updated")
	assert_signal_not_emitted(TradingManager, "trade_closed")


# NEG-6: above cash, even when the seller would have taken it
func test_counter_above_cash_is_ignored() -> void:
	FinanceManager.start_with(1100)
	var n: Negotiation = _open()
	watch_signals(TradingManager)
	TradingManager.counter(1200)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.patience, 3)
	assert_eq(FinanceManager.cash(), 1100)
	assert_eq(InventoryManager.items().size(), 0)
	assert_signal_not_emitted(TradingManager, "trade_updated")
	assert_signal_not_emitted(TradingManager, "trade_closed")


# NEG-7
func test_actions_with_no_open_trade_do_nothing() -> void:
	_open()
	TradingManager.pass_trade()
	watch_signals(TradingManager)
	TradingManager.accept()
	TradingManager.counter(1200)
	TradingManager.pass_trade()
	TradingManager.inspect()
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_eq(InventoryManager.items().size(), 0)
	assert_signal_not_emitted(TradingManager, "trade_closed")
	assert_signal_not_emitted(TradingManager, "trade_updated")
	assert_signal_not_emitted(TradingManager, "inspection_done")


func test_inspection_fee_is_five_percent_of_apparent_value() -> void:
	assert_eq(TradingManager.inspection_fee(_camera()), FEE)


func test_inspection_fee_has_a_minimum() -> void:
	# Paperback set at Poor condition: 400 x 0.45 = 180, five percent is 9.
	var cheap: ItemInstance = TestFixtures.item("novel_set", "poor")
	assert_eq(TradingManager.inspection_fee(cheap), int(DataLoader.shared().balance["inspection"]["min_fee"]))


# TRD-6
func test_inspect_without_enough_cash_is_refused() -> void:
	FinanceManager.start_with(FEE - 1)
	var n: Negotiation = _open("sticky_shutter")
	watch_signals(TradingManager)
	TradingManager.inspect()
	assert_eq(FinanceManager.cash(), FEE - 1)
	assert_false(n.profile.item.inspected)
	assert_false(n.profile.item.defect_known)
	assert_eq(n.price, ASK)
	assert_eq(get_signal_parameters(TradingManager, "action_refused", 0), [TradingManager.REFUSED_NOT_ENOUGH_CASH])
	assert_signal_not_emitted(TradingManager, "inspection_done")


# TRD-7
func test_inspecting_a_defective_item_charges_once_and_drops_the_price() -> void:
	var n: Negotiation = _open("sticky_shutter")
	watch_signals(TradingManager)
	TradingManager.inspect()
	assert_eq(FinanceManager.cash(), START_CASH - FEE)
	assert_true(n.profile.item.inspected)
	assert_true(n.profile.item.defect_known)
	# True value 1200: ask 0.9 x 1200 = 1080 rounds to 1100, limit 0.5 x 1200 = 600.
	assert_eq(n.price, 1100)
	assert_eq(n.limit, 600)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_signal_emit_count(TradingManager, "inspection_done", 1)
	assert_eq(get_signal_parameters(TradingManager, "inspection_done", 0), [true])
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger.size(), 1)
	assert_eq(ledger[0]["type"], FinanceManager.TYPE_INSPECTION)
	assert_eq(ledger[0]["amount"], -FEE)


# TRD-8
func test_inspecting_a_clean_item_charges_once_and_keeps_the_price() -> void:
	var n: Negotiation = _open()
	watch_signals(TradingManager)
	TradingManager.inspect()
	assert_eq(FinanceManager.cash(), START_CASH - FEE)
	assert_true(n.profile.item.inspected)
	assert_false(n.profile.item.defect_known)
	assert_eq(n.price, ASK)
	assert_eq(n.limit, LIMIT)
	assert_eq(get_signal_parameters(TradingManager, "inspection_done", 0), [false])


# TRD-9
func test_second_inspection_is_refused_with_no_second_fee() -> void:
	_open("sticky_shutter")
	TradingManager.inspect()
	watch_signals(TradingManager)
	TradingManager.inspect()
	assert_eq(FinanceManager.cash(), START_CASH - FEE)
	assert_eq(FinanceManager.ledger().size(), 1)
	assert_signal_not_emitted(TradingManager, "inspection_done")
	assert_eq(get_signal_parameters(TradingManager, "action_refused", 0), [TradingManager.REFUSED_ALREADY_INSPECTED])


func test_buying_after_inspection_keeps_the_inspection_result_on_the_item() -> void:
	_open("sticky_shutter")
	TradingManager.inspect()
	TradingManager.accept()
	var bought: ItemInstance = InventoryManager.get_item("d1-c0")
	assert_not_null(bought)
	assert_true(bought.inspected)
	assert_true(bought.defect_known)
	assert_eq(bought.cost_paid, 1100)
	assert_eq(FinanceManager.cash(), START_CASH - FEE - 1100)
