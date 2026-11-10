extends Node
## FinanceManager autoload: cash and the ledger (docs/GAME_DESIGN.md section 9).
## Cash is whole pesos and never goes below zero. Debt, the living expense and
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

var _cash: int = 0
## One entry per cash movement: {"type": String, "amount": int}. The amount is
## negative for money going out.
var _ledger: Array[Dictionary] = []


func reset(_run_seed: int) -> void:
	start_with(int(DataLoader.shared().balance["start"]["cash"]))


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
	_ledger.append({KEY_TYPE: type, KEY_AMOUNT: -amount})
	cash_changed.emit(_cash)
	return true


## Puts money in. Refused when the amount is not positive or the type is unknown.
func earn(amount: int, type: String) -> bool:
	if not TYPES.has(type) or amount <= 0:
		return false
	_cash += amount
	_ledger.append({KEY_TYPE: type, KEY_AMOUNT: amount})
	cash_changed.emit(_cash)
	return true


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
			if TYPES.has(entry.get(KEY_TYPE)) and _is_number(entry.get(KEY_AMOUNT)):
				_ledger.append({KEY_TYPE: entry[KEY_TYPE], KEY_AMOUNT: int(entry[KEY_AMOUNT])})
	cash_changed.emit(_cash)


func _is_number(value: Variant) -> bool:
	return value is int or value is float
