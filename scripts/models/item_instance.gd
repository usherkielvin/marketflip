class_name ItemInstance
extends RefCounted
## One physical item: in a customer's hands during a trade, or on the shelf.
## See docs/GAME_DESIGN.md section 7.

const CONDITIONS: Array[String] = ["poor", "fair", "good", "mint"]
const NO_DEFECT: String = ""

const _STRING_KEYS: Array[String] = ["uid", "def_id", "condition", "defect_id"]
const _BOOL_KEYS: Array[String] = ["defect_known", "inspected"]
const _INT_KEYS: Array[String] = ["cost_paid", "asking_price", "day_acquired"]

var uid: String = ""
var def: ItemDef = null
var condition: String = ""
var defect_id: String = NO_DEFECT
var defect_known: bool = false
var inspected: bool = false
var cost_paid: int = 0
var asking_price: int = 0
var day_acquired: int = 0


func has_defect() -> bool:
	return defect_id != NO_DEFECT


func to_dict() -> Dictionary:
	return {
		"uid": uid,
		"def_id": def.id if def != null else "",
		"condition": condition,
		"defect_id": defect_id,
		"defect_known": defect_known,
		"inspected": inspected,
		"cost_paid": cost_paid,
		"asking_price": asking_price,
		"day_acquired": day_acquired,
	}


## Rebuilds an item from a save block. `defs` maps item id to ItemDef.
## Returns null when a field is missing, has the wrong type, or names an
## item, condition or defect that does not exist.
static func from_dict(data: Dictionary, defs: Dictionary) -> ItemInstance:
	for key: String in _STRING_KEYS:
		if not data.get(key) is String:
			return null
	for key: String in _BOOL_KEYS:
		if not data.get(key) is bool:
			return null
	for key: String in _INT_KEYS:
		if not _is_whole(data.get(key)):
			return null
	var item_def: ItemDef = defs.get(data["def_id"]) as ItemDef
	if item_def == null or String(data["uid"]).is_empty():
		return null
	if not CONDITIONS.has(data["condition"]):
		return null
	if data["defect_id"] != NO_DEFECT and not item_def.defects.has(data["defect_id"]):
		return null
	if int(data["cost_paid"]) < 0 or int(data["asking_price"]) < 0:
		return null
	var item: ItemInstance = ItemInstance.new()
	item.uid = data["uid"]
	item.def = item_def
	item.condition = data["condition"]
	item.defect_id = data["defect_id"]
	item.defect_known = data["defect_known"]
	item.inspected = data["inspected"]
	item.cost_paid = int(data["cost_paid"])
	item.asking_price = int(data["asking_price"])
	item.day_acquired = int(data["day_acquired"])
	return item


static func _is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and float(value) == floorf(value))
