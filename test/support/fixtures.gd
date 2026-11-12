class_name TestFixtures
extends RefCounted
## Shared builders for unit tests. Not part of the game; test/ is excluded
## from the Android export.

const CAMERA_ID: String = "film_camera"
const CONDITION_GOOD: String = "good"
const RUN_DIR_FORMAT: String = "user://test_run_%d"

## Scratch folder of this test run. Every checkout of the project shares the
## same user:// folder, so the process id keeps two suites running at the
## same time out of each other's files. post_run.gd removes it.
## Static vars, not constants, because the name is only known at run time;
## the upper-case names are kept so callers read them like the constants they were.
static var RUN_DIR: String = RUN_DIR_FORMAT % OS.get_process_id()
static var TEST_SAVE_DIR: String = RUN_DIR.path_join("saves")


## Removes every file the save tests may have written.
static func clear_saves() -> void:
	if not DirAccess.dir_exists_absolute(TEST_SAVE_DIR):
		return
	for file_name: String in DirAccess.get_files_at(TEST_SAVE_DIR):
		DirAccess.remove_absolute(TEST_SAVE_DIR.path_join(file_name))


## A scratch folder for one test file inside this run's folder.
static func scratch_dir(folder: String) -> String:
	return RUN_DIR.path_join(folder)


## Deletes a folder and everything in it. Only for folders under RUN_DIR.
static func remove_dir(path: String) -> void:
	if not path.begins_with(RUN_DIR) or not DirAccess.dir_exists_absolute(path):
		return
	for sub: String in DirAccess.get_directories_at(path):
		remove_dir(path.path_join(sub))
	for file_name: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file_name))
	DirAccess.remove_absolute(path)


static func loader() -> DataLoader:
	return DataLoader.shared()


## A shop item built from the shipped data.
static func item(def_id: String = CAMERA_ID, condition: String = CONDITION_GOOD, uid: String = "item-1", defect_id: String = "") -> ItemInstance:
	var instance: ItemInstance = ItemInstance.new()
	instance.uid = uid
	instance.def = DataLoader.shared().item_def(def_id)
	instance.condition = condition
	instance.defect_id = defect_id
	return instance


## A seller profile with explicit hidden values, so tests do not depend on rolls.
static func seller(trade_id: String, sold_item: ItemInstance, ask: int, limit: int, patience: int = 3, concession: float = 0.5) -> CustomerProfile:
	var profile: CustomerProfile = CustomerProfile.new()
	profile.trade_id = trade_id
	profile.archetype_id = "desperate_seller"
	profile.display_name = "Desperate Seller"
	profile.intent = CustomerProfile.INTENT_SELL
	profile.item = sold_item
	profile.opening_price = ask
	profile.limit = limit
	profile.patience = patience
	profile.concession = concession
	var apparent: int = EconomyManager.apparent_value(sold_item)
	profile.ask_factor = float(ask) / float(apparent)
	profile.limit_factor = float(limit) / float(apparent)
	return profile


## A buyer profile with explicit hidden values, so tests do not depend on rolls.
static func buyer(trade_id: String, wanted_item: ItemInstance, opening_offer: int, limit: int, patience: int = 3, concession: float = 0.5, budget: int = 10000) -> CustomerProfile:
	var profile: CustomerProfile = CustomerProfile.new()
	profile.trade_id = trade_id
	profile.archetype_id = "bargain_hunter"
	profile.display_name = "Bargain Hunter"
	profile.intent = CustomerProfile.INTENT_BUY
	profile.item = wanted_item
	profile.opening_price = opening_offer
	profile.limit = limit
	profile.patience = patience
	profile.concession = concession
	profile.budget = budget
	return profile


## Puts every manager back to a known new-run state with the given cash.
static func reset_managers(cash: int, run_seed: int = 1) -> void:
	GameManager.reset(run_seed)
	CustomerManager.reset(run_seed)
	TradingManager.reset(run_seed)
	InventoryManager.reset(run_seed)
	EconomyManager.reset(run_seed)
	FinanceManager.reset(run_seed)
	StoryManager.reset(run_seed)
	FinanceManager.start_with(cash)
