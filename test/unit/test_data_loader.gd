extends GutTest
## DAT-1 to DAT-3 (docs/TEST_PLAN.md).

var _fixture_dir: String = TestFixtures.scratch_dir("data_loader")


func before_each() -> void:
	_clear_fixtures()
	DirAccess.make_dir_recursive_absolute(_fixture_dir)


func after_all() -> void:
	_clear_fixtures()


# DAT-1
func test_shipped_files_load_without_errors() -> void:
	var loader: DataLoader = DataLoader.new()
	var ok: bool = loader.load_all()
	assert_true(ok, "load_all() failed")
	assert_eq(loader.errors.size(), 0, "validation errors: %s" % [loader.errors])
	assert_gt(loader.items.size(), 0, "no items loaded")
	assert_gt(loader.customer_types.size(), 0, "no customer types loaded")
	assert_gt(loader.market_events.size(), 0, "no market events loaded")
	assert_false(loader.balance.is_empty(), "balance not loaded")


# DAT-2: missing key
func test_missing_key_names_file_and_field() -> void:
	var item: Dictionary = _valid_item()
	item.erase("base_value")
	_write_items([item])
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", "items[0].base_value"), "errors: %s" % [errors])


# DAT-2: wrong type
func test_wrong_type_names_file_and_field() -> void:
	var item: Dictionary = _valid_item()
	item["base_value"] = "lots"
	_write_items([item])
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", "items[0].base_value"), "errors: %s" % [errors])


# DAT-2: range written as [max, min]
func test_reversed_range_names_file_and_field() -> void:
	var customer: Dictionary = _valid_seller()
	customer["patience"] = [3, 2]
	_write_json("customer_types.json", {"customer_types": [customer]})
	var loader: DataLoader = DataLoader.new()
	loader.load_customer_types(_fixture_dir.path_join("customer_types.json"))
	assert_true(_has_error(loader.errors, "customer_types.json", "customer_types[0].patience"), "errors: %s" % [loader.errors])


# DAT-2: value out of its allowed range
func test_out_of_range_value_names_file_and_field() -> void:
	_write_json("items.json", {
		"defects": {"bad": {"name": "Bad", "value_mult": 1.5}},
		"items": [_valid_item()],
	})
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", "defects.bad.value_mult"), "errors: %s" % [errors])


# DAT-2: an item that lists a defect that does not exist
func test_unknown_defect_reference_is_an_error() -> void:
	var item: Dictionary = _valid_item()
	item["defects"] = ["no_such_defect"]
	_write_items([item])
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", "items[0].defects[0]"), "errors: %s" % [errors])


# DAT-2: a fractional value where a whole number is required
func test_fractional_whole_number_is_an_error() -> void:
	var item: Dictionary = _valid_item()
	item["base_value"] = 2200.5
	_write_items([item])
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", "items[0].base_value"), "errors: %s" % [errors])


func test_malformed_json_is_an_error() -> void:
	var file: FileAccess = FileAccess.open(_fixture_dir.path_join("items.json"), FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", ""), "errors: %s" % [errors])


func test_missing_file_is_an_error() -> void:
	var errors: PackedStringArray = _load_items_errors()
	assert_true(_has_error(errors, "items.json", ""), "errors: %s" % [errors])


func test_missing_balance_key_used_by_code_is_an_error() -> void:
	_write_json("balance.json", {"valuation": {"nice_low_limit": 200}})
	var loader: DataLoader = DataLoader.new()
	loader.load_balance(_fixture_dir.path_join("balance.json"))
	assert_true(_has_error(loader.errors, "balance.json", "valuation.nice_mid_limit"), "errors: %s" % [loader.errors])


func test_missing_balance_fraction_used_by_customers_is_an_error() -> void:
	_write_json("balance.json", {"shop": {"customers_base": 3}, "negotiation": {"insult_ratio": 0.6}})
	var loader: DataLoader = DataLoader.new()
	loader.load_balance(_fixture_dir.path_join("balance.json"))
	for field: String in ["negotiation.overpriced_factor", "negotiation.seller_cash_multiple", "shop.buyer_budget_per_level_bonus"]:
		assert_true(_has_error(loader.errors, "balance.json", field), "%s, errors: %s" % [field, loader.errors])


# DAT-3
func test_money_values_are_int_after_loading() -> void:
	var loader: DataLoader = DataLoader.new()
	assert_true(loader.load_all(), "load_all() failed: %s" % [loader.errors])
	for item: Dictionary in loader.items:
		assert_typeof(item["base_value"], TYPE_INT, "%s.base_value" % item["id"])
		assert_typeof(item["min_level"], TYPE_INT, "%s.min_level" % item["id"])
	for customer: Dictionary in loader.customer_types:
		if customer.has("buy"):
			for budget: Variant in customer["buy"]["budget"]:
				assert_typeof(budget, TYPE_INT, "%s.buy.budget" % customer["id"])
		for patience: Variant in customer["patience"]:
			assert_typeof(patience, TYPE_INT, "%s.patience" % customer["id"])
	for event: Dictionary in loader.market_events:
		assert_typeof(event["duration_days"], TYPE_INT, "%s.duration_days" % event["id"])
	assert_typeof(loader.balance["start"]["cash"], TYPE_INT, "start.cash")
	assert_typeof(loader.balance["finance"]["living_expense"], TYPE_INT, "finance.living_expense")
	assert_typeof(loader.balance["inspection"]["min_fee"], TYPE_INT, "inspection.min_fee")
	assert_typeof(loader.balance["valuation"]["nice_step_from_mid"], TYPE_INT, "valuation.nice_step_from_mid")
	# Fractions stay fractions.
	assert_typeof(loader.balance["market"]["demand_start"], TYPE_FLOAT, "market.demand_start")


# --- helpers ---

func _valid_item() -> Dictionary:
	return {
		"id": "film_camera",
		"name": "Used Film Camera",
		"category": "electronics",
		"base_value": 2200,
		"rarity": "common",
		"min_level": 1,
		"icon": "res://assets/items/film_camera.png",
		"description": "A working film camera with minor wear.",
		"defects": ["sticky_shutter"],
	}


func _valid_seller() -> Dictionary:
	return {
		"id": "desperate_seller",
		"name": "Desperate Seller",
		"intent": "sell",
		"weight": 3,
		"min_chapter": 2,
		"sell": {"ask_factor": [0.75, 0.90], "limit_factor": [0.45, 0.60], "defect_chance": 0.25},
		"patience": [2, 3],
		"concession": [0.45, 0.65],
		"sprite": "customer_a",
		"lines": {"greet": ["Hi."], "insulted": ["No."], "far": ["Low."], "close": ["Almost."], "deal": ["Deal."], "walk": ["Bye."]},
	}


func _write_items(items: Array) -> void:
	_write_json("items.json", {
		"defects": {"sticky_shutter": {"name": "Sticky shutter", "value_mult": 0.6}},
		"items": items,
	})


func _load_items_errors() -> PackedStringArray:
	var loader: DataLoader = DataLoader.new()
	loader.load_items(_fixture_dir.path_join("items.json"))
	return loader.errors


func _write_json(file_name: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(_fixture_dir.path_join(file_name), FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()


## True when one error names the file and contains the field path.
func _has_error(errors: PackedStringArray, file_name: String, field: String) -> bool:
	for error: String in errors:
		if error.begins_with(file_name) and (field.is_empty() or error.contains(field)):
			return true
	return false


func _clear_fixtures() -> void:
	if not DirAccess.dir_exists_absolute(_fixture_dir):
		return
	for file_name: String in DirAccess.get_files_at(_fixture_dir):
		DirAccess.remove_absolute(_fixture_dir.path_join(file_name))
	DirAccess.remove_absolute(_fixture_dir)
