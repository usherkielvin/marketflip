extends Node
## InventoryManager autoload: the items on the shelf, their asking prices and
## the shelf capacity.

signal inventory_changed()

const KEY_ITEMS: String = "items"

var _items: Array[ItemInstance] = []


func reset(_run_seed: int) -> void:
	_items.clear()
	inventory_changed.emit()


func capacity() -> int:
	return int(DataLoader.shared().balance["shop"]["shelf_capacity"])


func is_full() -> bool:
	return _items.size() >= capacity()


## A copy of the shelf, oldest item first.
func items() -> Array[ItemInstance]:
	return _items.duplicate()


## Null when no shelf item has this uid.
func get_item(uid: String) -> ItemInstance:
	for item: ItemInstance in _items:
		if item.uid == uid:
			return item
	return null


func has_item(uid: String) -> bool:
	return get_item(uid) != null


## Puts an item on the shelf. Refused when the shelf is full, the item is
## null or its uid is already there.
func add(item: ItemInstance) -> bool:
	if item == null or is_full() or get_item(item.uid) != null:
		return false
	_items.append(item)
	inventory_changed.emit()
	return true


## Takes an item off the shelf. Returns false when the uid is not there.
func remove(uid: String) -> bool:
	var item: ItemInstance = get_item(uid)
	if item == null:
		return false
	_items.erase(item)
	inventory_changed.emit()
	return true


## Changes what the shop asks for a shelf item. Refused, with nothing changed,
## when the price is below 1 or no shelf item has this uid (INV-3). Setting
## the price it already has succeeds and signals nothing. Not saved by itself:
## the next autosave keeps it.
func set_asking_price(uid: String, price: int) -> bool:
	var item: ItemInstance = get_item(uid)
	if item == null or price < 1:
		return false
	if item.asking_price == price:
		return true
	item.asking_price = price
	inventory_changed.emit()
	return true


func to_dict() -> Dictionary:
	var rows: Array[Dictionary] = []
	for item: ItemInstance in _items:
		rows.append(item.to_dict())
	return {KEY_ITEMS: rows}


## Rows that do not describe a valid item, repeat a uid or do not fit on the
## shelf are dropped.
func from_dict(data: Dictionary) -> void:
	_items.clear()
	var saved: Variant = data.get(KEY_ITEMS)
	if saved is Array:
		var rows: Array = saved
		var defs: Dictionary = DataLoader.shared().item_defs()
		for row: Variant in rows:
			if not row is Dictionary or is_full():
				continue
			var item: ItemInstance = ItemInstance.from_dict(row, defs)
			if item != null and get_item(item.uid) == null:
				_items.append(item)
	inventory_changed.emit()
