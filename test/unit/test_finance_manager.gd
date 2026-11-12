extends GutTest
## FinanceManager cash and ledger (roadmap tasks 1.2 and 2.2). FIN-1, FIN-2, FIN-9.


func before_each() -> void:
	FinanceManager.reset(1)
	FinanceManager.start_with(5000)


func test_reset_starts_with_the_cash_from_balance() -> void:
	FinanceManager.reset(1)
	assert_eq(FinanceManager.cash(), int(DataLoader.shared().balance["start"]["cash"]))
	assert_eq(FinanceManager.ledger().size(), 0)


# FIN-1
func test_spend_more_than_cash_is_refused() -> void:
	watch_signals(FinanceManager)
	assert_false(FinanceManager.spend(5001, FinanceManager.TYPE_PURCHASE))
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(FinanceManager.ledger().size(), 0)
	assert_signal_not_emitted(FinanceManager, "cash_changed")


func test_spend_exactly_all_cash_is_allowed() -> void:
	assert_true(FinanceManager.spend(5000, FinanceManager.TYPE_PURCHASE))
	assert_eq(FinanceManager.cash(), 0)


func test_spend_reduces_cash_and_records_the_ledger() -> void:
	watch_signals(FinanceManager)
	assert_true(FinanceManager.spend(1800, FinanceManager.TYPE_PURCHASE))
	assert_eq(FinanceManager.cash(), 3200)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger.size(), 1)
	assert_eq(ledger[0]["type"], FinanceManager.TYPE_PURCHASE)
	assert_eq(ledger[0]["amount"], -1800)
	assert_signal_emit_count(FinanceManager, "cash_changed", 1)
	assert_eq(get_signal_parameters(FinanceManager, "cash_changed", 0), [3200])


func test_earn_adds_cash_and_records_the_ledger() -> void:
	assert_true(FinanceManager.earn(700, FinanceManager.TYPE_SALE))
	assert_eq(FinanceManager.cash(), 5700)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger[0]["type"], FinanceManager.TYPE_SALE)
	assert_eq(ledger[0]["amount"], 700)


# FIN-2
func test_spend_zero_or_negative_is_refused() -> void:
	assert_false(FinanceManager.spend(0, FinanceManager.TYPE_PURCHASE))
	assert_false(FinanceManager.spend(-100, FinanceManager.TYPE_PURCHASE))
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(FinanceManager.ledger().size(), 0)


# FIN-2
func test_earn_zero_or_negative_is_refused() -> void:
	assert_false(FinanceManager.earn(0, FinanceManager.TYPE_SALE))
	assert_false(FinanceManager.earn(-100, FinanceManager.TYPE_SALE))
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(FinanceManager.ledger().size(), 0)


func test_unknown_ledger_type_is_refused() -> void:
	assert_false(FinanceManager.spend(100, "bribe"))
	assert_false(FinanceManager.earn(100, "lottery"))
	assert_eq(FinanceManager.cash(), 5000)


func test_can_afford() -> void:
	assert_true(FinanceManager.can_afford(5000))
	assert_true(FinanceManager.can_afford(1))
	assert_false(FinanceManager.can_afford(5001))
	assert_false(FinanceManager.can_afford(0))
	assert_false(FinanceManager.can_afford(-1))


func test_ledger_returned_to_callers_cannot_change_the_books() -> void:
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	ledger[0]["amount"] = 999999
	ledger.clear()
	assert_eq(FinanceManager.ledger().size(), 1)
	assert_eq(FinanceManager.ledger()[0]["amount"], -100)


func test_cash_and_ledger_survive_to_dict_and_from_dict() -> void:
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	FinanceManager.spend(1450, FinanceManager.TYPE_PURCHASE)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(FinanceManager.to_dict()))
	FinanceManager.reset(1)
	FinanceManager.from_dict(saved)
	assert_eq(FinanceManager.cash(), 3450)
	assert_typeof(FinanceManager.cash(), TYPE_INT)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger.size(), 2)
	assert_eq(ledger[1]["type"], FinanceManager.TYPE_PURCHASE)
	assert_eq(ledger[1]["amount"], -1450)
	assert_typeof(ledger[1]["amount"], TYPE_INT)


func test_negative_cash_in_a_loaded_block_becomes_zero() -> void:
	FinanceManager.from_dict({"cash": -300, "ledger": []})
	assert_eq(FinanceManager.cash(), 0)


# FIN-9
func test_a_sale_records_what_the_item_cost() -> void:
	FinanceManager.set_day(1)
	assert_true(FinanceManager.earn(2000, FinanceManager.TYPE_SALE, 1450))
	assert_eq(FinanceManager.cash(), 7000)
	var entry: Dictionary = FinanceManager.ledger().back()
	assert_eq(entry["type"], FinanceManager.TYPE_SALE)
	assert_eq(entry["amount"], 2000)
	assert_eq(entry["cost"], 1450)
	assert_eq(FinanceManager.day_totals(1)[FinanceManager.TOTAL_PROFIT], 550)


# FIN-9: belongings cost nothing, so the whole price is profit
func test_profit_on_a_belonging_is_the_whole_price() -> void:
	FinanceManager.set_day(1)
	assert_true(FinanceManager.earn(600, FinanceManager.TYPE_SALE))
	assert_eq(FinanceManager.ledger().back()["cost"], 0)
	assert_eq(FinanceManager.day_totals(1)[FinanceManager.TOTAL_PROFIT], 600)


func test_a_sale_below_cost_is_a_negative_profit() -> void:
	FinanceManager.set_day(1)
	FinanceManager.earn(1000, FinanceManager.TYPE_SALE, 1450)
	assert_eq(FinanceManager.day_totals(1)[FinanceManager.TOTAL_PROFIT], -450)


func test_earn_refuses_a_negative_cost() -> void:
	assert_false(FinanceManager.earn(100, FinanceManager.TYPE_SALE, -1))
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(FinanceManager.ledger().size(), 0)


func test_only_a_sale_carries_a_cost() -> void:
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	assert_false(FinanceManager.ledger().back().has("cost"))


func test_every_ledger_entry_records_its_day() -> void:
	FinanceManager.set_day(3)
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	FinanceManager.set_day(4)
	FinanceManager.earn(50, FinanceManager.TYPE_SALE)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger[0]["day"], 3)
	assert_eq(ledger[1]["day"], 4)


# FIN-10, money part: only that day's entries are counted
func test_day_totals_count_only_that_day() -> void:
	FinanceManager.set_day(1)
	FinanceManager.spend(1450, FinanceManager.TYPE_PURCHASE)
	FinanceManager.set_day(2)
	FinanceManager.spend(1800, FinanceManager.TYPE_PURCHASE)
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	FinanceManager.spend(20, FinanceManager.TYPE_INSPECTION)
	FinanceManager.earn(2000, FinanceManager.TYPE_SALE, 1450)
	FinanceManager.earn(500, FinanceManager.TYPE_SALE)
	var totals: Dictionary = FinanceManager.day_totals(2)
	assert_eq(totals.size(), 4)
	assert_eq(totals["revenue"], 2500)
	assert_eq(totals["purchases"], 1800)
	assert_eq(totals["inspection_fees"], 120)
	assert_eq(totals["profit"], 550 + 500)
	var first: Dictionary = FinanceManager.day_totals(1)
	assert_eq(first["purchases"], 1450)
	assert_eq(first["revenue"], 0)
	assert_eq(first["profit"], 0)


func test_day_and_cost_survive_to_dict_and_from_dict() -> void:
	FinanceManager.set_day(2)
	FinanceManager.earn(2000, FinanceManager.TYPE_SALE, 1450)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(FinanceManager.to_dict()))
	FinanceManager.reset(1)
	FinanceManager.from_dict(saved)
	var entry: Dictionary = FinanceManager.ledger().back()
	assert_eq(entry["day"], 2)
	assert_typeof(entry["day"], TYPE_INT)
	assert_eq(entry["cost"], 1450)
	assert_typeof(entry["cost"], TYPE_INT)
	assert_eq(FinanceManager.day_totals(2)["profit"], 550)
