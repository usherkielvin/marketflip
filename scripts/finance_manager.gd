extends Node
## FinanceManager autoload: cash and the ledger (docs/GAME_DESIGN.md section 9).
## Cash is whole pesos and never goes below zero. Every ledger entry records
## the day it happened, and a sale also records its profit (FIN-9), so a day's
## totals can be read back for the daily summary. Debt, the living expense and
## bills arrive in Milestones 4 and 5.

signal cash_changed(cash: int)

const TYPE_SALE: String = "sale"
const TYPE_PURCHASE: String = "purchase"
const TYPE_INSPECTION: String = "inspection"
const TYPE_SUPPLIES: String = "supplies"
const TYPE_LIVING_EXPENSE: String = "living_expense"
const TYPE_BILL: String = "bill"
const TYPES: Array[String] = [
	TYPE_SALE, TYPE_PURCHASE, TYPE_INSPECTION, TYPE_SUPPLIES, TYPE_LIVING_EXPENSE, TYPE_BILL,
]

const KEY_CASH: String = "cash"
const KEY_LEDGER: String = "ledger"
const KEY_TYPE: String = "type"
const KEY_AMOUNT: String = "amount"
const KEY_DAY: String = "day"
const KEY_PROFIT: String = "profit"

## Keys of day_totals(). Every value is a positive or zero amount of pesos,
## except profit, which is negative when items were sold below cost.
const TOTAL_REVENUE: String = "revenue"
const TOTAL_PURCHASES: String = "purchases"
const TOTAL_INSPECTIONS: String = "inspection_costs"
const TOTAL_PROFIT: String = "profit"

var _cash: int = 0
## The day new ledger entries are booked on. GameManager keeps it current.
var _day: int = 0
## One entry per cash movement: {"type": String, "amount": int, "day": int},
## plus "profit": int on a sale. The amount is negative for money going out.
var _ledger: Array[Dictionary] = []


func reset(_run_seed: int) -> void:
	_day = 0
	start_with(int(DataLoader.shared().balance["start"]["cash"]))


## The day that new ledger entries belong to.
func set_day(day: int) -> void:
	_day = day


## Opens the books for a new run or chapter with this much cash and an empty ledger.
func start_with(amount: int) -> void:
	_cash = maxi(0, amount)
	_ledger.clear()
	cash_changed.emit(_cash)


func cash() -> int:
	return _cash


## A copy of the ledger, oldest entry first.
func ledger() -> Array[Dictionary]:
	return _ledger.duplicate(true)


func can_afford(amount: int) -> bool:
	return amount > 0 and amount <= _cash


## Takes money out. Refused, with nothing changed, when the amount is not
## positive, the type is unknown or there is not enough cash.
func spend(amount: int, type: String) -> bool:
	if not TYPES.has(type) or not can_afford(amount):
		return false
	_cash -= amount
	_ledger.append({KEY_TYPE: type, KEY_AMOUNT: -amount, KEY_DAY: _day})
	cash_changed.emit(_cash)
	return true


## Puts money in. Refused when the amount is not positive or the type is unknown.
func earn(amount: int, type: String) -> bool:
	if not TYPES.has(type) or amount <= 0:
		return false
	_cash += amount
	_ledger.append({KEY_TYPE: type, KEY_AMOUNT: amount, KEY_DAY: _day})
	cash_changed.emit(_cash)
	return true


## Books a sale and its profit: the price minus what the item cost the shop.
## Belongings cost 0, so their whole price is profit. Refused when the price
## is not positive or the cost is negative.
func record_sale(price: int, cost_paid: int) -> bool:
	if price <= 0 or cost_paid < 0:
		return false
	_cash += price
	_ledger.append({KEY_TYPE: TYPE_SALE, KEY_AMOUNT: price, KEY_DAY: _day, KEY_PROFIT: price - cost_paid})
	cash_changed.emit(_cash)
	return true


## What one day's trading added up to, from the ledger.
func day_totals(day: int) -> Dictionary:
	var totals: Dictionary = {TOTAL_REVENUE: 0, TOTAL_PURCHASES: 0, TOTAL_INSPECTIONS: 0, TOTAL_PROFIT: 0}
	for entry: Dictionary in _ledger:
		if int(entry[KEY_DAY]) != day:
			continue
		var amount: int = int(entry[KEY_AMOUNT])
		match String(entry[KEY_TYPE]):
			TYPE_SALE:
				totals[TOTAL_REVENUE] += amount
				totals[TOTAL_PROFIT] += int(entry.get(KEY_PROFIT, amount))
			TYPE_PURCHASE:
				totals[TOTAL_PURCHASES] -= amount
			TYPE_INSPECTION:
				totals[TOTAL_INSPECTIONS] -= amount
	return totals


func to_dict() -> Dictionary:
	return {KEY_CASH: _cash, KEY_LEDGER: _ledger.duplicate(true)}


func from_dict(data: Dictionary) -> void:
	_cash = maxi(0, int(data.get(KEY_CASH, 0))) if _is_number(data.get(KEY_CASH)) else 0
	_ledger.clear()
	var saved: Variant = data.get(KEY_LEDGER)
	if saved is Array:
		var rows: Array = saved
		for row: Variant in rows:
			if not row is Dictionary:
				continue
			var entry: Dictionary = row
			if not TYPES.has(entry.get(KEY_TYPE)) or not _is_number(entry.get(KEY_AMOUNT)):
				continue
			# Saves from Milestone 1 have no day on their entries; they count as day 0.
			var day: int = int(entry[KEY_DAY]) if _is_number(entry.get(KEY_DAY)) else 0
			var restored: Dictionary = {KEY_TYPE: entry[KEY_TYPE], KEY_AMOUNT: int(entry[KEY_AMOUNT]), KEY_DAY: day}
			if _is_number(entry.get(KEY_PROFIT)):
				restored[KEY_PROFIT] = int(entry[KEY_PROFIT])
			_ledger.append(restored)
	cash_changed.emit(_cash)


func _is_number(value: Variant) -> bool:
	return value is int or value is float
