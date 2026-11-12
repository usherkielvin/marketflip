extends GutTest
## data/prototype_v0_1.json: the v0.1 starting state from docs/ROADMAP.md
## (Milestone 1). Same rules as DAT-1 to DAT-3 for the other data files.

var _fixture_dir: String = TestFixtures.scratch_dir("prototype_data")
const FILE_NAME: String = "prototype_v0_1.json"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(_fixture_dir)


func after_all() -> void:
	if DirAccess.dir_exists_absolute(_fixture_dir):
		for file_name: String in DirAccess.get_files_at(_fixture_dir):
			DirAccess.remove_absolute(_fixture_dir.path_join(file_name))
		DirAccess.remove_absolute(_fixture_dir)


func _valid() -> Dictionary:
	return {
		"start": {"cash": 5000, "chapter": 2},
		"session": {"customers_per_launch": 1},
		"customer": {"archetype": "desperate_seller", "item": "film_camera", "condition": "good", "ask": 1800},
	}


## Loads the shipped data, then the given prototype block in place of the shipped one.
func _errors_for(prototype: Dictionary) -> PackedStringArray:
	var file: FileAccess = FileAccess.open(_fixture_dir.path_join(FILE_NAME), FileAccess.WRITE)
	file.store_string(JSON.stringify(prototype))
	file.close()
	var loader: DataLoader = DataLoader.new()
	loader.load_all()
	loader.errors.clear()
	loader.load_prototype(_fixture_dir.path_join(FILE_NAME))
	return loader.errors


func _has_error(errors: PackedStringArray, field: String) -> bool:
	for message: String in errors:
		if message.contains(FILE_NAME) and message.contains(field):
			return true
	return false


# DAT-1
func test_shipped_file_loads_with_the_roadmap_values() -> void:
	var loader: DataLoader = DataLoader.new()
	assert_true(loader.load_all(), "errors: %s" % [loader.errors])
	assert_eq(loader.prototype["start"]["cash"], 5000)
	assert_eq(loader.prototype["customer"]["archetype"], "desperate_seller")
	assert_eq(loader.prototype["customer"]["item"], "film_camera")
	assert_eq(loader.prototype["customer"]["condition"], "good")
	assert_eq(loader.prototype["customer"]["ask"], 1800)


# DAT-3
func test_money_and_counts_are_int() -> void:
	var loader: DataLoader = DataLoader.new()
	loader.load_all()
	assert_typeof(loader.prototype["start"]["cash"], TYPE_INT)
	assert_typeof(loader.prototype["start"]["chapter"], TYPE_INT)
	assert_typeof(loader.prototype["session"]["customers_per_launch"], TYPE_INT)
	assert_typeof(loader.prototype["customer"]["ask"], TYPE_INT)


func test_valid_fixture_has_no_errors() -> void:
	assert_eq(_errors_for(_valid()).size(), 0)


# DAT-2
func test_missing_key_names_file_and_field() -> void:
	var data: Dictionary = _valid()
	data["start"].erase("cash")
	assert_true(_has_error(_errors_for(data), "start.cash"))


# DAT-2
func test_wrong_type_names_file_and_field() -> void:
	var data: Dictionary = _valid()
	data["customer"]["ask"] = "cheap"
	assert_true(_has_error(_errors_for(data), "customer.ask"))


func test_unknown_item_is_an_error() -> void:
	var data: Dictionary = _valid()
	data["customer"]["item"] = "gold_bar"
	assert_true(_has_error(_errors_for(data), "customer.item"))


func test_unknown_archetype_is_an_error() -> void:
	var data: Dictionary = _valid()
	data["customer"]["archetype"] = "time_traveller"
	assert_true(_has_error(_errors_for(data), "customer.archetype"))


func test_archetype_that_does_not_sell_is_an_error() -> void:
	var data: Dictionary = _valid()
	data["customer"]["archetype"] = "bargain_hunter"
	assert_true(_has_error(_errors_for(data), "customer.archetype"))


func test_unknown_condition_is_an_error() -> void:
	var data: Dictionary = _valid()
	data["customer"]["condition"] = "sparkling"
	assert_true(_has_error(_errors_for(data), "customer.condition"))


func test_zero_ask_is_an_error() -> void:
	var data: Dictionary = _valid()
	data["customer"]["ask"] = 0
	assert_true(_has_error(_errors_for(data), "customer.ask"))
