class_name DataLoader
extends RefCounted
## Reads and validates the JSON files in data/. Every problem becomes one line
## in `errors` of the form "<file>: <field path>: <problem>". Whole-number
## fields (money, days, counts) are converted to int; JSON loads them as float.
## See docs/ARCHITECTURE.md sections 5 and 8.

const DATA_DIR: String = "res://data"
const BALANCE_FILE: String = "balance.json"
const ITEMS_FILE: String = "items.json"
const CUSTOMER_TYPES_FILE: String = "customer_types.json"
const MARKET_EVENTS_FILE: String = "market_events.json"
const PROTOTYPE_FILE: String = "prototype_v0_1.json"

const INTENTS: Array[String] = ["sell", "buy", "both"]
const REQUIRED_LINES: Array[String] = ["greet", "insulted", "far", "close", "deal", "walk"]

## balance.json keys that must exist and be whole numbers, by section.
const BALANCE_INT_KEYS: Dictionary = {
	"start": ["cash", "shop_level", "reputation"],
	"shop": ["level_2_rep", "level_3_rep", "prototype_max_level", "shelf_capacity", "customers_base", "customers_per_level"],
	"reputation": ["per_deal", "happy_bonus", "insult_walkaway", "overdue_penalty"],
	"negotiation": ["insult_patience_loss", "far_patience_loss", "close_patience_loss", "seller_min_apparent"],
	"valuation": ["nice_low_limit", "nice_mid_limit", "nice_step_below_low", "nice_step_below_mid", "nice_step_from_mid"],
	"inspection": ["min_fee"],
	"market": ["max_active_events", "rumor_lead_days", "trend_window_days"],
	"finance": ["living_expense", "grace_days", "safety_net_cash_below", "safety_net_gift", "safety_net_uses_per_chapter"],
	"supplies": ["cleaning_kit_price"],
}

## balance.json keys that must exist and be numbers (fractions allowed), by section.
const BALANCE_NUMBER_KEYS: Dictionary = {
	"shop": ["buyer_budget_per_level_bonus"],
	"negotiation": ["insult_ratio", "close_ratio", "insult_concession_factor", "offer_start_share",
			"overpriced_factor", "seller_cash_multiple"],
}

var errors: PackedStringArray = PackedStringArray()
var balance: Dictionary = {}
var defects: Dictionary = {}
var items: Array[Dictionary] = []
var customer_types: Array[Dictionary] = []
var market_events: Array[Dictionary] = []
## The v0.1 starting state (docs/ROADMAP.md, Milestone 1).
var prototype: Dictionary = {}

var _file: String = ""
var _item_defs: Dictionary[String, ItemDef] = {}

static var _shared: DataLoader = null


## The shipped data, loaded once and shared by the managers. A load error is
## reported and leaves the tables that failed empty.
static func shared() -> DataLoader:
	if _shared == null:
		_shared = DataLoader.new()
		if not _shared.load_all():
			for message: String in _shared.errors:
				push_error("DataLoader: " + message)
	return _shared


## Item id to ItemDef, built on first use from the validated rows.
func item_defs() -> Dictionary[String, ItemDef]:
	if _item_defs.is_empty():
		for row: Dictionary in items:
			var def: ItemDef = ItemDef.from_dict(row)
			_item_defs[def.id] = def
	return _item_defs


## Null when no item has this id.
func item_def(id: String) -> ItemDef:
	return item_defs().get(id) as ItemDef


## Value multiplier of a defect; 1.0 for no defect or an unknown id.
func defect_multiplier(defect_id: String) -> float:
	if not defects.has(defect_id):
		return 1.0
	return float(defects[defect_id]["value_mult"])


func defect_name(defect_id: String) -> String:
	if not defects.has(defect_id):
		return ""
	return String(defects[defect_id]["name"])


## The archetype row with this id, or an empty Dictionary.
func customer_type(id: String) -> Dictionary:
	for row: Dictionary in customer_types:
		if row.get("id") == id:
			return row
	return {}


## Every category that at least one item uses, in file order.
func categories() -> Array[String]:
	var found: Array[String] = []
	for row: Dictionary in items:
		var category: String = String(row.get("category", ""))
		if not category.is_empty() and not found.has(category):
			found.append(category)
	return found


## Loads every data file. On success also configures Money with the rounding
## steps from balance.json. Returns true when there are no errors.
func load_all(dir: String = DATA_DIR) -> bool:
	errors.clear()
	load_balance(dir.path_join(BALANCE_FILE))
	load_items(dir.path_join(ITEMS_FILE))
	load_customer_types(dir.path_join(CUSTOMER_TYPES_FILE))
	load_market_events(dir.path_join(MARKET_EVENTS_FILE))
	_check_event_categories()
	load_prototype(dir.path_join(PROTOTYPE_FILE))
	if errors.is_empty():
		Money.configure(balance["valuation"])
	return errors.is_empty()


func load_balance(path: String) -> void:
	_file = path.get_file()
	balance = {}
	var root: Dictionary = _read_root(path)
	if root.is_empty():
		return
	for section: String in root:
		_check_numeric_tree(root[section], section)
	for section: String in BALANCE_INT_KEYS:
		var block: Dictionary = _get_dict(root, section, "")
		for key: String in BALANCE_INT_KEYS[section]:
			_get_int(block, key, section, -INF)
	for section: String in BALANCE_NUMBER_KEYS:
		var block: Dictionary = _get_dict(root, section, "") if root.get(section) is Dictionary else {}
		for key: String in BALANCE_NUMBER_KEYS[section]:
			_get_number(block, key, section, 0.0, INF, false)
	var valuation: Dictionary = root.get("valuation", {}) if root.get("valuation") is Dictionary else {}
	for key: String in ["nice_step_below_low", "nice_step_below_mid", "nice_step_from_mid", "nice_low_limit"]:
		if valuation.get(key) is int and int(valuation[key]) < 1:
			_error("valuation." + key, "must be at least 1")
	if valuation.get("nice_low_limit") is int and valuation.get("nice_mid_limit") is int:
		if int(valuation["nice_low_limit"]) >= int(valuation["nice_mid_limit"]):
			_error("valuation.nice_mid_limit", "must be greater than nice_low_limit")
	balance = root


func load_items(path: String) -> void:
	_file = path.get_file()
	defects = {}
	items = []
	_item_defs = {}
	var root: Dictionary = _read_root(path)
	if root.is_empty():
		return
	var defect_block: Dictionary = _get_dict(root, "defects", "")
	for defect_id: String in defect_block:
		var where: String = "defects." + defect_id
		if not defect_block[defect_id] is Dictionary:
			_error(where, "expected an object")
			continue
		var defect: Dictionary = defect_block[defect_id]
		_get_string(defect, "name", where)
		_get_number(defect, "value_mult", where, 0.0, 1.0, true)
	defects = defect_block
	var seen: Dictionary = {}
	var list: Array = _get_array(root, "items", "")
	for i: int in list.size():
		var where: String = "items[%d]" % i
		if not list[i] is Dictionary:
			_error(where, "expected an object")
			continue
		var item: Dictionary = list[i]
		var id: String = _get_string(item, "id", where)
		_check_unique(seen, id, where + ".id")
		_get_string(item, "name", where)
		_get_string(item, "category", where)
		_get_int(item, "base_value", where, 1)
		_get_string(item, "rarity", where)
		_get_int(item, "min_level", where, 1)
		_get_string(item, "icon", where)
		_get_string(item, "description", where)
		if item.has("belonging") and not item["belonging"] is bool:
			_error(where + ".belonging", "expected true or false")
		var item_defects: Array = _get_array(item, "defects", where)
		for d: int in item_defects.size():
			var defect_where: String = "%s.defects[%d]" % [where, d]
			if not item_defects[d] is String:
				_error(defect_where, "expected a defect id")
			elif not defect_block.has(item_defects[d]):
				_error(defect_where, "unknown defect \"%s\"" % item_defects[d])
		items.append(item)


func load_customer_types(path: String) -> void:
	_file = path.get_file()
	customer_types = []
	var root: Dictionary = _read_root(path)
	if root.is_empty():
		return
	var seen: Dictionary = {}
	var list: Array = _get_array(root, "customer_types", "")
	for i: int in list.size():
		var where: String = "customer_types[%d]" % i
		if not list[i] is Dictionary:
			_error(where, "expected an object")
			continue
		var customer: Dictionary = list[i]
		var id: String = _get_string(customer, "id", where)
		_check_unique(seen, id, where + ".id")
		_get_string(customer, "name", where)
		var intent: String = _get_string(customer, "intent", where)
		if not intent.is_empty() and not INTENTS.has(intent):
			_error(where + ".intent", "must be one of %s" % [INTENTS])
		_get_int(customer, "weight", where, 1)
		_get_int(customer, "min_chapter", where, 1)
		_get_range(customer, "patience", where, true, 1.0, INF)
		_get_range(customer, "concession", where, false, 0.0, 1.0)
		_get_string(customer, "sprite", where)
		if intent == "sell" or intent == "both":
			var sell: Dictionary = _get_dict(customer, "sell", where)
			_get_range(sell, "ask_factor", where + ".sell", false, 0.0, INF)
			_get_range(sell, "limit_factor", where + ".sell", false, 0.0, INF)
			_get_number(sell, "defect_chance", where + ".sell", 0.0, 1.0, false)
		if intent == "buy" or intent == "both":
			var buy: Dictionary = _get_dict(customer, "buy", where)
			_get_range(buy, "want_factor", where + ".buy", false, 0.0, INF)
			_get_range(buy, "opening_factor", where + ".buy", false, 0.0, INF)
			_get_range(buy, "budget", where + ".buy", true, 1.0, INF)
		_check_lines(_get_dict(customer, "lines", where), where + ".lines")
		customer_types.append(customer)


func load_market_events(path: String) -> void:
	_file = path.get_file()
	market_events = []
	var root: Dictionary = _read_root(path)
	if root.is_empty():
		return
	var seen: Dictionary = {}
	var list: Array = _get_array(root, "events", "")
	for i: int in list.size():
		var where: String = "events[%d]" % i
		if not list[i] is Dictionary:
			_error(where, "expected an object")
			continue
		var event: Dictionary = list[i]
		var id: String = _get_string(event, "id", where)
		_check_unique(seen, id, where + ".id")
		_get_string(event, "title", where)
		_get_string(event, "text", where)
		_get_string(event, "category", where)
		_get_number(event, "multiplier", where, 0.0, INF, true)
		_get_int(event, "duration_days", where, 1)
		_get_int(event, "weight", where, 1)
		_get_int(event, "min_day", where, 1)
		market_events.append(event)


## The v0.1 starting state. Its customer must name an archetype that sells,
## an item and a condition that exist, so load the other files first.
func load_prototype(path: String) -> void:
	_file = path.get_file()
	prototype = {}
	var root: Dictionary = _read_root(path)
	if root.is_empty():
		return
	var start: Dictionary = _get_dict(root, "start", "")
	_get_int(start, "cash", "start", 0)
	_get_int(start, "chapter", "start", 1)
	var session: Dictionary = _get_dict(root, "session", "")
	_get_int(session, "customers_per_launch", "session", 1)
	var customer: Dictionary = _get_dict(root, "customer", "")
	var archetype: String = _get_string(customer, "archetype", "customer")
	if not archetype.is_empty():
		var type: Dictionary = customer_type(archetype)
		if type.is_empty():
			_error("customer.archetype", "unknown customer type \"%s\"" % archetype)
		elif not type.has("sell"):
			_error("customer.archetype", "customer type \"%s\" does not sell" % archetype)
	var item_id: String = _get_string(customer, "item", "customer")
	if not item_id.is_empty() and item_def(item_id) == null:
		_error("customer.item", "unknown item \"%s\"" % item_id)
	var condition: String = _get_string(customer, "condition", "customer")
	if not condition.is_empty() and not ItemInstance.CONDITIONS.has(condition):
		_error("customer.condition", "must be one of %s" % [ItemInstance.CONDITIONS])
	_get_int(customer, "ask", "customer", 1)
	prototype = root


# --- cross-file checks ---

func _check_event_categories() -> void:
	if items.is_empty():
		return
	var categories: Dictionary = {}
	for item: Dictionary in items:
		categories[item.get("category", "")] = true
	_file = MARKET_EVENTS_FILE
	for i: int in market_events.size():
		var category: Variant = market_events[i].get("category")
		if category is String and not categories.has(category):
			_error("events[%d].category" % i, "no item has category \"%s\"" % category)


# --- field readers: each records an error and returns a safe default ---

func _read_root(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		_error("", "file not found at %s" % path)
		return {}
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		_error("", "invalid JSON at line %d: %s" % [json.get_error_line() + 1, json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		_error("", "top level must be an object")
		return {}
	var root: Dictionary = json.data
	if root.is_empty():
		_error("", "file is empty")
	return root


func _get_string(obj: Dictionary, key: String, where: String) -> String:
	var path: String = _join(where, key)
	if not obj.has(key):
		_error(path, "missing")
		return ""
	if not obj[key] is String or String(obj[key]).strip_edges().is_empty():
		_error(path, "expected a non-empty string")
		return ""
	return obj[key]


func _get_number(obj: Dictionary, key: String, where: String, min_value: float, max_value: float, min_exclusive: bool) -> float:
	var path: String = _join(where, key)
	if not obj.has(key):
		_error(path, "missing")
		return 0.0
	if not _is_number(obj[key]):
		_error(path, "expected a number")
		return 0.0
	var value: float = float(obj[key])
	_check_bounds(value, path, min_value, max_value, min_exclusive)
	return value


## Validates a whole number, converts it to int in place and returns it.
func _get_int(obj: Dictionary, key: String, where: String, min_value: float) -> int:
	var path: String = _join(where, key)
	if not obj.has(key):
		_error(path, "missing")
		return 0
	if not _is_whole(obj[key]):
		_error(path, "expected a whole number")
		return 0
	var value: int = int(obj[key])
	obj[key] = value
	if value < min_value:
		_error(path, "must be at least %d" % int(min_value))
	return value


## A [min, max] pair. Whole-number ranges are converted to int in place.
func _get_range(obj: Dictionary, key: String, where: String, whole: bool, min_value: float, max_value: float) -> void:
	var path: String = _join(where, key)
	if not obj.has(key):
		_error(path, "missing")
		return
	if not obj[key] is Array or (obj[key] as Array).size() != 2:
		_error(path, "expected a [min, max] pair")
		return
	var pair: Array = obj[key]
	for i: int in 2:
		var ok: bool = _is_whole(pair[i]) if whole else _is_number(pair[i])
		if not ok:
			_error(path, "expected two %s" % ("whole numbers" if whole else "numbers"))
			return
	if whole:
		pair[0] = int(pair[0])
		pair[1] = int(pair[1])
	if float(pair[0]) > float(pair[1]):
		_error(path, "range is reversed: first value must not exceed the second")
	for i: int in 2:
		_check_bounds(float(pair[i]), path, min_value, max_value, false)


func _get_dict(obj: Dictionary, key: String, where: String) -> Dictionary:
	var path: String = _join(where, key)
	if not obj.has(key):
		_error(path, "missing")
		return {}
	if not obj[key] is Dictionary:
		_error(path, "expected an object")
		return {}
	return obj[key]


func _get_array(obj: Dictionary, key: String, where: String) -> Array:
	var path: String = _join(where, key)
	if not obj.has(key):
		_error(path, "missing")
		return []
	if not obj[key] is Array:
		_error(path, "expected a list")
		return []
	return obj[key]


func _check_lines(lines: Dictionary, where: String) -> void:
	for key: String in REQUIRED_LINES:
		if not lines.has(key):
			_error(_join(where, key), "missing")
	for key: String in lines:
		var path: String = _join(where, key)
		if not lines[key] is Array or (lines[key] as Array).is_empty():
			_error(path, "expected a non-empty list of lines")
			continue
		for line: Variant in lines[key]:
			if not line is String or String(line).strip_edges().is_empty():
				_error(path, "every line must be a non-empty string")
				break


## Every leaf under a balance.json section must be a number.
func _check_numeric_tree(value: Variant, path: String) -> void:
	if value is Dictionary:
		var block: Dictionary = value
		for key: String in block:
			_check_numeric_tree(block[key], _join(path, key))
	elif not _is_number(value):
		_error(path, "expected a number")


func _check_bounds(value: float, path: String, min_value: float, max_value: float, min_exclusive: bool) -> void:
	if (min_exclusive and value <= min_value) or (not min_exclusive and value < min_value):
		_error(path, "%s is below the allowed minimum %s" % [value, min_value])
	elif value > max_value:
		_error(path, "%s is above the allowed maximum %s" % [value, max_value])


func _check_unique(seen: Dictionary, id: String, path: String) -> void:
	if id.is_empty():
		return
	if seen.has(id):
		_error(path, "duplicate id \"%s\"" % id)
	seen[id] = true


func _is_number(value: Variant) -> bool:
	return value is float or value is int


func _is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and float(value) == floorf(value))


func _join(where: String, key: String) -> String:
	return key if where.is_empty() else where + "." + key


func _error(path: String, message: String) -> void:
	if path.is_empty():
		errors.append("%s: %s" % [_file, message])
	else:
		errors.append("%s: %s: %s" % [_file, path, message])
