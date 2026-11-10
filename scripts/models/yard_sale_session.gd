class_name YardSaleSession
extends RefCounted
## State for the playable yard demo. Independent of the old game's save slot.

signal changed()

var cash: int = 0
var sold_count: int = 0
var reserved_uid: String = ""
var customer_name: String = ""
var offer: int = 0
var awaiting_decision: bool = false

var _stock: Dictionary[String, Dictionary] = {}
var _offer_share: float = 0.0
var _slots: Dictionary[String, String] = {}
var _line: Array[String] = []
var _baskets: Dictionary[String, String] = {}


func _init(catalog: Array[Dictionary], initial_cash: int, offer_share: float) -> void:
	cash = initial_cash
	_offer_share = offer_share
	for row: Dictionary in catalog:
		_stock[String(row["uid"])] = row.duplicate(true)
		_slots[String(row.get("node", row["uid"]))] = ""


func displayed_count() -> int:
	var count: int = 0
	for uid: String in _slots.values():
		if not uid.is_empty():
			count += 1
	return count


func displayed_uid(slot: String) -> String:
	return _slots.get(slot, "")


func is_displayed(uid: String) -> bool:
	return not uid.is_empty() and _slots.values().has(uid)


func place_item(slot: String, uid: String) -> bool:
	if not _slots.has(slot) or not _slots[slot].is_empty() or not has_item(uid) or is_displayed(uid):
		return false
	_slots[slot] = uid
	changed.emit()
	return true


func remaining() -> int:
	return _stock.size()


func has_item(uid: String) -> bool:
	return _stock.has(uid)


func item(uid: String) -> Dictionary:
	return _stock.get(uid, {}).duplicate(true)


func reserve(buyer: String, uid: String) -> bool:
	if buyer.is_empty() or _baskets.has(buyer) or not customer_for_item(uid).is_empty() or not has_item(uid) or not is_displayed(uid):
		return false
	_baskets[buyer] = uid
	_line.append(buyer)
	if customer_name.is_empty():
		_activate_front()
	changed.emit()
	return true


func checkout_line() -> Array[String]:
	return _line.duplicate()


func queue_index(buyer: String) -> int:
	return _line.find(buyer)


func customer_for_item(uid: String) -> String:
	if uid.is_empty():
		return ""
	for buyer: String in _baskets:
		if _baskets[buyer] == uid:
			return buyer
	return ""


func present_offer(buyer: String) -> bool:
	if reserved_uid.is_empty() or buyer != customer_name or awaiting_decision:
		return false
	var asking_price: int = int(_stock[reserved_uid]["asking_price"])
	offer = clampi(Money.nice(float(asking_price) * _offer_share), 1, asking_price)
	awaiting_decision = true
	changed.emit()
	return true


func accept() -> bool:
	if not awaiting_decision or not has_item(reserved_uid):
		return false
	cash += offer
	sold_count += 1
	_stock.erase(reserved_uid)
	for slot: String in _slots:
		if _slots[slot] == reserved_uid:
			_slots[slot] = ""
	_clear_offer()
	return true


func decline() -> bool:
	if not awaiting_decision:
		return false
	_clear_offer()
	return true


func _clear_offer() -> void:
	_baskets.erase(customer_name)
	if not _line.is_empty():
		_line.pop_front()
	_activate_front()
	changed.emit()


func _activate_front() -> void:
	reserved_uid = ""
	customer_name = ""
	offer = 0
	awaiting_decision = false
	if not _line.is_empty():
		customer_name = _line[0]
		reserved_uid = _baskets[customer_name]
