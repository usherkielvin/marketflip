extends GutTest
## SaveManager: atomic write, backup, version, load (roadmap task 1.4).
## SAV-1 to SAV-4 and SAV-7. Files go to the scratch folder set by
## test/support/pre_run.gd.

const START_CASH: int = 5000


func before_each() -> void:
	assert_eq(SaveManager.save_dir, TestFixtures.TEST_SAVE_DIR, "tests must never write the real save")
	TestFixtures.clear_saves()
	TestFixtures.reset_managers(START_CASH, 77)


func after_all() -> void:
	TestFixtures.clear_saves()


func _path(file_name: String) -> String:
	return TestFixtures.TEST_SAVE_DIR.path_join(file_name)


func _write(file_name: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(_path(file_name), FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _read_save() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(_path(SaveManager.SAVE_FILE)))


## Buys an inspected, defective camera so every item field is in play.
func _play_one_trade() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "d1-c0", "sticky_shutter")
	camera.day_acquired = 1
	TradingManager.open_trade(TestFixtures.seller("d1-c0", camera, 1800, 1000))
	TradingManager.inspect()
	TradingManager.accept()


# SAV-2
func test_no_save_at_first() -> void:
	assert_false(SaveManager.has_save())
	watch_signals(SaveManager)
	assert_false(SaveManager.load_game())
	assert_signal_not_emitted(SaveManager, "load_failed")
	assert_eq(FinanceManager.cash(), START_CASH, "a failed load changes nothing")


func test_save_writes_the_file_and_signals() -> void:
	watch_signals(SaveManager)
	assert_true(SaveManager.save_game())
	assert_true(FileAccess.file_exists(_path(SaveManager.SAVE_FILE)))
	assert_true(SaveManager.has_save())
	assert_signal_emit_count(SaveManager, "saved", 1)


func test_save_file_has_the_documented_header() -> void:
	_play_one_trade()
	SaveManager.save_game()
	var root: Dictionary = _read_save()
	assert_eq(int(root["version"]), SaveManager.VERSION)
	assert_eq(int(root["run_seed"]), 77)
	assert_eq(int(root["version"]), 2)
	for key: String in ["day", "chapter", "customers_served_today", "day_open", "last_settled_trade_id"]:
		assert_true(root.has(key), "missing header key %s" % key)
	for block: String in ["customers", "trading", "inventory", "economy", "finance", "story"]:
		assert_typeof(root.get(block), TYPE_DICTIONARY, "missing block %s" % block)


# SAV-1
func test_save_then_load_restores_everything() -> void:
	EconomyManager.from_dict({"demand": {"appliances": 1.23}})
	_play_one_trade()
	var cash: int = FinanceManager.cash()
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	var game: Dictionary = GameManager.to_dict()
	assert_true(SaveManager.save_game())

	TestFixtures.reset_managers(1, 5)
	assert_true(SaveManager.load_game())

	assert_eq(FinanceManager.cash(), cash)
	assert_typeof(FinanceManager.cash(), TYPE_INT)
	assert_eq(FinanceManager.ledger(), ledger)
	assert_eq(GameManager.to_dict(), game)
	assert_eq(GameManager.run_seed, 77)
	assert_typeof(GameManager.day, TYPE_INT)
	assert_almost_eq(EconomyManager.demand("appliances"), 1.23, 0.000001)
	assert_true(TradingManager.is_settled("d1-c0"))
	var shelf: Array[ItemInstance] = InventoryManager.items()
	assert_eq(shelf.size(), 1)
	var camera: ItemInstance = shelf[0]
	assert_eq(camera.uid, "d1-c0")
	assert_eq(camera.def.id, "film_camera")
	assert_eq(camera.condition, "good")
	assert_eq(camera.defect_id, "sticky_shutter")
	assert_true(camera.defect_known)
	assert_true(camera.inspected)
	assert_eq(camera.cost_paid, 1100)
	assert_eq(camera.asking_price, 1200)
	assert_eq(camera.day_acquired, 1)
	assert_typeof(camera.cost_paid, TYPE_INT)


func test_second_save_keeps_the_first_as_backup_and_leaves_no_temp_file() -> void:
	SaveManager.save_game()
	var first: String = FileAccess.get_file_as_string(_path(SaveManager.SAVE_FILE))
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	SaveManager.save_game()
	assert_eq(FileAccess.get_file_as_string(_path(SaveManager.BACKUP_FILE)), first)
	assert_ne(FileAccess.get_file_as_string(_path(SaveManager.SAVE_FILE)), first)
	assert_false(FileAccess.file_exists(_path(SaveManager.TEMP_FILE)))


# SAV-3
func test_corrupt_save_falls_back_to_the_backup() -> void:
	SaveManager.save_game()
	FinanceManager.spend(100, FinanceManager.TYPE_INSPECTION)
	SaveManager.save_game()
	_write(SaveManager.SAVE_FILE, "{ \"version\": 1, \"run_se")
	TestFixtures.reset_managers(1, 5)
	assert_true(SaveManager.has_save())
	assert_true(SaveManager.load_game())
	assert_eq(FinanceManager.cash(), START_CASH, "the backup holds the first save")
	assert_eq(GameManager.run_seed, 77)


# SAV-3: the main file vanished mid-write, the backup is intact
func test_missing_save_with_a_backup_loads_the_backup() -> void:
	SaveManager.save_game()
	SaveManager.save_game()
	DirAccess.remove_absolute(_path(SaveManager.SAVE_FILE))
	TestFixtures.reset_managers(1, 5)
	assert_true(SaveManager.has_save())
	assert_true(SaveManager.load_game())
	assert_eq(FinanceManager.cash(), START_CASH)


# SAV-4
func test_both_files_corrupt_fails_cleanly() -> void:
	_write(SaveManager.SAVE_FILE, "not json at all")
	_write(SaveManager.BACKUP_FILE, "[1, 2, 3]")
	watch_signals(SaveManager)
	assert_false(SaveManager.has_save())
	assert_false(SaveManager.load_game())
	assert_signal_emit_count(SaveManager, "load_failed", 1)
	assert_eq(FinanceManager.cash(), START_CASH)
	assert_eq(GameManager.run_seed, 77)


# SAV-4
func test_newer_unknown_version_is_refused() -> void:
	SaveManager.save_game()
	var root: Dictionary = _read_save()
	root["version"] = SaveManager.VERSION + 1
	root["finance"]["cash"] = 999999
	_write(SaveManager.SAVE_FILE, JSON.stringify(root))
	assert_false(SaveManager.has_save())
	assert_false(SaveManager.load_game())
	assert_eq(FinanceManager.cash(), START_CASH)


# SAV-4: parses, but is not a save
func test_save_with_missing_or_wrong_typed_parts_is_refused() -> void:
	SaveManager.save_game()
	var good: Dictionary = _read_save()
	var broken: Array[Dictionary] = []
	for key: String in ["version", "run_seed", "day", "day_open", "finance", "inventory", "trading"]:
		var copy: Dictionary = good.duplicate(true)
		copy.erase(key)
		broken.append(copy)
	var wrong_type: Dictionary = good.duplicate(true)
	wrong_type["finance"] = "lots of money"
	broken.append(wrong_type)
	var fractional: Dictionary = good.duplicate(true)
	fractional["day"] = 1.5
	broken.append(fractional)
	var zero_version: Dictionary = good.duplicate(true)
	zero_version["version"] = 0
	broken.append(zero_version)
	for root: Dictionary in broken:
		_write(SaveManager.SAVE_FILE, JSON.stringify(root))
		assert_false(SaveManager.load_game(), "accepted a broken save: %s" % [root.keys()])
		assert_eq(FinanceManager.cash(), START_CASH)


func test_delete_save_removes_every_file() -> void:
	SaveManager.save_game()
	SaveManager.save_game()
	SaveManager.delete_save()
	assert_false(SaveManager.has_save())
	assert_false(FileAccess.file_exists(_path(SaveManager.SAVE_FILE)))
	assert_false(FileAccess.file_exists(_path(SaveManager.BACKUP_FILE)))


## A version 1 save as Milestone 1 wrote it: no day_open, no day or cost on
## ledger entries.
func _version_1_save() -> Dictionary:
	return {
		"version": 1, "run_seed": 77, "day": 3, "chapter": 2,
		"customers_served_today": 1, "last_settled_trade_id": "d3-c0",
		"customers": {}, "trading": {"settled_trade_ids": ["d3-c0"]},
		"inventory": {"items": []}, "economy": {"demand": {}},
		"finance": {"cash": 3200, "ledger": [
			{"type": "purchase", "amount": -1800},
			{"type": "sale", "amount": 500},
		]},
		"story": {},
	}


# SAV-7
func test_a_version_1_save_is_upgraded_on_load() -> void:
	_write(SaveManager.SAVE_FILE, JSON.stringify(_version_1_save()))
	assert_true(SaveManager.has_save())
	assert_true(SaveManager.load_game())
	assert_eq(GameManager.day, 3)
	assert_false(GameManager.day_open, "the day is not open")
	assert_eq(FinanceManager.cash(), 3200)
	var ledger: Array[Dictionary] = FinanceManager.ledger()
	assert_eq(ledger.size(), 2)
	for entry: Dictionary in ledger:
		assert_eq(entry["day"], 3, "every ledger entry carries the saved day")
		assert_typeof(entry["day"], TYPE_INT)
	assert_eq(ledger[1]["cost"], 0, "a sale gets cost 0")
	assert_true(TradingManager.is_settled("d3-c0"))


# SAV-7: once loaded, the next save is written as version 2
func test_an_upgraded_save_is_written_back_as_version_2() -> void:
	_write(SaveManager.SAVE_FILE, JSON.stringify(_version_1_save()))
	SaveManager.load_game()
	SaveManager.save_game()
	var root: Dictionary = _read_save()
	assert_eq(int(root["version"]), SaveManager.VERSION)
	assert_eq(root["day_open"], false)


func test_continue_from_a_version_1_save_lands_at_the_open_shop_prompt() -> void:
	_write(SaveManager.SAVE_FILE, JSON.stringify(_version_1_save()))
	assert_true(GameManager.continue_game())
	assert_eq(GameManager.state, GameState.Id.DAY_IDLE)
	assert_eq(GameManager.day, 3)
