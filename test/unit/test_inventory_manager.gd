extends GutTest
## InventoryManager with capacity (roadmap task 1.2). INV-1, INV-2, INV-4.


func before_each() -> void:
	EconomyManager.reset(1)
	InventoryManager.reset(1)


func _capacity() -> int:
	return int(DataLoader.shared().balance["shop"]["shelf_capacity"])


func _fill() -> void:
	for i: int in _capacity():
		InventoryManager.add(TestFixtures.item("film_camera", "good", "fill-%d" % i))


func test_reset_gives_an_empty_shelf_with_capacity_from_balance() -> void:
	assert_eq(InventoryManager.items().size(), 0)
	assert_eq(InventoryManager.capacity(), _capacity())
	assert_false(InventoryManager.is_full())


func test_add_puts_the_item_on_the_shelf() -> void:
	watch_signals(InventoryManager)
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "a")
	assert_true(InventoryManager.add(camera))
	assert_eq(InventoryManager.items().size(), 1)
	assert_same(InventoryManager.get_item("a"), camera)
	assert_signal_emit_count(InventoryManager, "inventory_changed", 1)


# INV-1
func test_add_beyond_capacity_is_refused() -> void:
	_fill()
	assert_true(InventoryManager.is_full())
	watch_signals(InventoryManager)
	assert_false(InventoryManager.add(TestFixtures.item("film_camera", "good", "one-too-many")))
	assert_eq(InventoryManager.items().size(), _capacity())
	assert_null(InventoryManager.get_item("one-too-many"))
	assert_signal_not_emitted(InventoryManager, "inventory_changed")


func test_add_refuses_a_uid_already_on_the_shelf() -> void:
	InventoryManager.add(TestFixtures.item("film_camera", "good", "a"))
	assert_false(InventoryManager.add(TestFixtures.item("old_radio", "fair", "a")))
	assert_eq(InventoryManager.items().size(), 1)


func test_add_refuses_null() -> void:
	assert_false(InventoryManager.add(null))
	assert_eq(InventoryManager.items().size(), 0)


# INV-2
func test_remove_frees_the_slot_and_signals_once() -> void:
	_fill()
	watch_signals(InventoryManager)
	assert_true(InventoryManager.remove("fill-3"))
	assert_eq(InventoryManager.items().size(), _capacity() - 1)
	assert_null(InventoryManager.get_item("fill-3"))
	assert_false(InventoryManager.is_full())
	assert_signal_emit_count(InventoryManager, "inventory_changed", 1)
	assert_true(InventoryManager.add(TestFixtures.item("film_camera", "good", "new")))


# INV-4
func test_remove_unknown_uid_changes_nothing() -> void:
	InventoryManager.add(TestFixtures.item("film_camera", "good", "a"))
	watch_signals(InventoryManager)
	assert_false(InventoryManager.remove("ghost"))
	assert_eq(InventoryManager.items().size(), 1)
	assert_signal_not_emitted(InventoryManager, "inventory_changed")


func test_items_returned_to_callers_cannot_change_the_shelf() -> void:
	InventoryManager.add(TestFixtures.item("film_camera", "good", "a"))
	InventoryManager.items().clear()
	assert_eq(InventoryManager.items().size(), 1)


func test_shelf_survives_to_dict_and_from_dict_in_order() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "a", "lens_fungus")
	camera.cost_paid = 1450
	camera.asking_price = 2000
	camera.day_acquired = 1
	camera.inspected = true
	camera.defect_known = true
	InventoryManager.add(camera)
	InventoryManager.add(TestFixtures.item("old_radio", "fair", "b"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(InventoryManager.to_dict()))
	InventoryManager.reset(1)
	InventoryManager.from_dict(saved)
	var shelf: Array[ItemInstance] = InventoryManager.items()
	assert_eq(shelf.size(), 2)
	assert_eq(shelf[0].uid, "a")
	assert_eq(shelf[0].def.id, "film_camera")
	assert_eq(shelf[0].defect_id, "lens_fungus")
	assert_true(shelf[0].inspected)
	assert_true(shelf[0].defect_known)
	assert_eq(shelf[0].cost_paid, 1450)
	assert_eq(shelf[0].asking_price, 2000)
	assert_eq(shelf[1].uid, "b")
	assert_eq(shelf[1].condition, "fair")


func test_loading_more_items_than_capacity_keeps_only_what_fits() -> void:
	var rows: Array = []
	for i: int in _capacity() + 3:
		rows.append(TestFixtures.item("film_camera", "good", "x-%d" % i).to_dict())
	InventoryManager.from_dict({"items": rows})
	assert_eq(InventoryManager.items().size(), _capacity())
