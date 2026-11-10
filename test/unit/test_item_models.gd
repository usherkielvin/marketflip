extends GutTest
## ItemDef and ItemInstance (roadmap task 1.1).


func _camera_row() -> Dictionary:
	# Whole numbers arrive from JSON as float; the model must convert them.
	return {
		"id": "film_camera", "name": "Used Film Camera", "category": "electronics",
		"base_value": 2200.0, "rarity": "common", "min_level": 1.0, "belonging": false,
		"icon": "res://assets/items/film_camera.png",
		"description": "A working film camera with minor wear.",
		"defects": ["sticky_shutter", "lens_fungus"],
	}


func test_item_def_reads_every_field_of_a_row() -> void:
	var def: ItemDef = ItemDef.from_dict(_camera_row())
	assert_eq(def.id, "film_camera")
	assert_eq(def.name, "Used Film Camera")
	assert_eq(def.category, "electronics")
	assert_eq(def.base_value, 2200)
	assert_eq(def.rarity, "common")
	assert_eq(def.min_level, 1)
	assert_false(def.belonging)
	assert_eq(def.icon, "res://assets/items/film_camera.png")
	assert_eq(def.description, "A working film camera with minor wear.")
	assert_eq(def.defects, ["sticky_shutter", "lens_fungus"] as Array[String])


func test_item_def_money_and_level_are_int() -> void:
	var def: ItemDef = ItemDef.from_dict(_camera_row())
	assert_typeof(def.base_value, TYPE_INT)
	assert_typeof(def.min_level, TYPE_INT)


func test_item_def_belonging_defaults_to_false_when_absent() -> void:
	var row: Dictionary = _camera_row()
	row.erase("belonging")
	assert_false(ItemDef.from_dict(row).belonging)


func test_loader_returns_the_same_item_def_for_an_id() -> void:
	var loader: DataLoader = DataLoader.shared()
	var def: ItemDef = loader.item_def("film_camera")
	assert_not_null(def)
	assert_eq(def.base_value, 2200)
	assert_same(def, loader.item_def("film_camera"))


func test_loader_returns_null_for_an_unknown_item_id() -> void:
	assert_null(DataLoader.shared().item_def("no_such_item"))


func test_item_instance_round_trips_every_field() -> void:
	var item: ItemInstance = TestFixtures.item("film_camera", "good", "d1-c0", "sticky_shutter")
	item.defect_known = true
	item.inspected = true
	item.cost_paid = 1450
	item.asking_price = 2100
	item.day_acquired = 3
	# Through JSON, as a save file would carry it.
	var text: String = JSON.stringify(item.to_dict())
	var parsed: Dictionary = JSON.parse_string(text)
	var copy: ItemInstance = ItemInstance.from_dict(parsed, DataLoader.shared().item_defs())
	assert_not_null(copy)
	assert_eq(copy.uid, "d1-c0")
	assert_same(copy.def, item.def)
	assert_eq(copy.condition, "good")
	assert_eq(copy.defect_id, "sticky_shutter")
	assert_true(copy.defect_known)
	assert_true(copy.inspected)
	assert_eq(copy.cost_paid, 1450)
	assert_eq(copy.asking_price, 2100)
	assert_eq(copy.day_acquired, 3)
	assert_typeof(copy.cost_paid, TYPE_INT)
	assert_typeof(copy.asking_price, TYPE_INT)
	assert_typeof(copy.day_acquired, TYPE_INT)


func test_item_instance_with_unknown_definition_is_rejected() -> void:
	var data: Dictionary = TestFixtures.item().to_dict()
	data["def_id"] = "no_such_item"
	assert_null(ItemInstance.from_dict(data, DataLoader.shared().item_defs()))


func test_item_instance_with_missing_field_is_rejected() -> void:
	var data: Dictionary = TestFixtures.item().to_dict()
	data.erase("cost_paid")
	assert_null(ItemInstance.from_dict(data, DataLoader.shared().item_defs()))
