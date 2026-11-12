extends Node
## SaveManager autoload: one save slot as JSON (docs/ARCHITECTURE.md section 9).
##
## Writing is atomic: the new save goes to a temp file, the previous save
## becomes the backup, then the temp file takes its place. Loading checks the
## whole file before any manager is touched, and falls back to the backup.
## Managers are reached only through to_dict() and from_dict().

signal saved()
signal load_failed(reason: String)

## Version 2 (Milestone 2) adds `day_open` and a day on every ledger entry.
## Older versions are upgraded on load by _upgrade().
const VERSION: int = 2
const VERSION_1: int = 1
const SAVE_FILE: String = "save.json"
const BACKUP_FILE: String = "save.bak"
const TEMP_FILE: String = "save.tmp"

const KEY_VERSION: String = "version"
const HEADER_INT_KEYS: Array[String] = ["run_seed", "day", "chapter", "customers_served_today"]
const HEADER_STRING_KEYS: Array[String] = ["last_settled_trade_id"]
const HEADER_BOOL_KEYS: Array[String] = ["day_open"]
const KEY_DAY: String = "day"
const KEY_DAY_OPEN: String = "day_open"
const KEY_LEDGER: String = "ledger"
const KEY_TYPE: String = "type"
const KEY_COST: String = "cost"
const TYPE_SALE: String = "sale"
const BLOCK_CUSTOMERS: String = "customers"
const BLOCK_TRADING: String = "trading"
const BLOCK_INVENTORY: String = "inventory"
const BLOCK_ECONOMY: String = "economy"
const BLOCK_FINANCE: String = "finance"
const BLOCK_STORY: String = "story"
const BLOCKS: Array[String] = [
	BLOCK_CUSTOMERS, BLOCK_TRADING, BLOCK_INVENTORY, BLOCK_ECONOMY, BLOCK_FINANCE, BLOCK_STORY,
]

const REASON_UNREADABLE: String = "unreadable"
const REASON_NOT_A_SAVE: String = "not_a_save"
const REASON_UNKNOWN_VERSION: String = "unknown_version"
const JSON_INDENT: String = "\t"

## Where the save files live. Tests point this at a scratch folder.
var save_dir: String = "user://"
## Why the last load attempt rejected a file.
var _last_reason: String = ""


func reset(_run_seed: int) -> void:
	pass


func to_dict() -> Dictionary:
	return {}


func from_dict(_data: Dictionary) -> void:
	pass


## True when the save or its backup can be loaded.
func has_save() -> bool:
	return not _read_first_valid().is_empty()


## Writes the current game. Returns false, leaving the old save in place,
## when the file could not be written.
func save_game() -> bool:
	var text: String = JSON.stringify(_collect(), JSON_INDENT, true, true)
	DirAccess.make_dir_recursive_absolute(save_dir)
	var temp_path: String = _path(TEMP_FILE)
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	var stored: bool = file.store_string(text)
	file.close()
	if not stored or FileAccess.get_file_as_string(temp_path) != text:
		DirAccess.remove_absolute(temp_path)
		return false
	var save_path: String = _path(SAVE_FILE)
	var backup_path: String = _path(BACKUP_FILE)
	if FileAccess.file_exists(save_path):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_path)
		if DirAccess.rename_absolute(save_path, backup_path) != OK:
			return false
	if DirAccess.rename_absolute(temp_path, save_path) != OK:
		return false
	saved.emit()
	return true


## Restores the game from the save, or from the backup when the save is
## missing or damaged. Nothing changes unless a whole valid file was found.
func load_game() -> bool:
	var root: Dictionary = _read_first_valid()
	if root.is_empty():
		if FileAccess.file_exists(_path(SAVE_FILE)) or FileAccess.file_exists(_path(BACKUP_FILE)):
			load_failed.emit(_last_reason)
		return false
	GameManager.from_dict(root)
	EconomyManager.from_dict(root[BLOCK_ECONOMY])
	FinanceManager.from_dict(root[BLOCK_FINANCE])
	InventoryManager.from_dict(root[BLOCK_INVENTORY])
	TradingManager.from_dict(root[BLOCK_TRADING])
	CustomerManager.from_dict(root[BLOCK_CUSTOMERS])
	StoryManager.from_dict(root[BLOCK_STORY])
	return true


func delete_save() -> void:
	for file_name: String in [SAVE_FILE, BACKUP_FILE, TEMP_FILE]:
		if FileAccess.file_exists(_path(file_name)):
			DirAccess.remove_absolute(_path(file_name))


func _path(file_name: String) -> String:
	return save_dir.path_join(file_name)


## The header from GameManager, then one block per manager.
func _collect() -> Dictionary:
	var root: Dictionary = {KEY_VERSION: VERSION}
	root.merge(GameManager.to_dict())
	root[BLOCK_CUSTOMERS] = CustomerManager.to_dict()
	root[BLOCK_TRADING] = TradingManager.to_dict()
	root[BLOCK_INVENTORY] = InventoryManager.to_dict()
	root[BLOCK_ECONOMY] = EconomyManager.to_dict()
	root[BLOCK_FINANCE] = FinanceManager.to_dict()
	root[BLOCK_STORY] = StoryManager.to_dict()
	return root


## The save if it is valid, else the backup if it is valid, else empty.
func _read_first_valid() -> Dictionary:
	_last_reason = ""
	for file_name: String in [SAVE_FILE, BACKUP_FILE]:
		var root: Dictionary = _read_valid(_path(file_name))
		if not root.is_empty():
			return root
	return {}


func _read_valid(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json: JSON = JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		_note_reason(REASON_UNREADABLE)
		return {}
	var root: Dictionary = _upgrade(json.data)
	var reason: String = _validate(root)
	if not reason.is_empty():
		_note_reason(reason)
		return {}
	return root


## Empty when the file has the shape of a save this build can read.
func _validate(root: Dictionary) -> String:
	if not _is_whole(root.get(KEY_VERSION)) or int(root[KEY_VERSION]) < 1:
		return REASON_NOT_A_SAVE
	if int(root[KEY_VERSION]) > VERSION:
		return REASON_UNKNOWN_VERSION
	for key: String in HEADER_INT_KEYS:
		if not _is_whole(root.get(key)):
			return REASON_NOT_A_SAVE
	for key: String in HEADER_STRING_KEYS:
		if not root.get(key) is String:
			return REASON_NOT_A_SAVE
	for key: String in HEADER_BOOL_KEYS:
		if not root.get(key) is bool:
			return REASON_NOT_A_SAVE
	for key: String in BLOCKS:
		if not root.get(key) is Dictionary:
			return REASON_NOT_A_SAVE
	return ""


## Brings an older save up to the current version. A version 1 save gets
## day_open = false, the saved day on every ledger entry and cost 0 on every
## sale. Anything that is not a version 1 save is returned as it is, for
## _validate() to judge.
func _upgrade(root: Dictionary) -> Dictionary:
	if not _is_whole(root.get(KEY_VERSION)) or int(root[KEY_VERSION]) != VERSION_1:
		return root
	var upgraded: Dictionary = root.duplicate(true)
	upgraded[KEY_VERSION] = VERSION
	upgraded[KEY_DAY_OPEN] = false
	var finance: Variant = upgraded.get(BLOCK_FINANCE)
	if finance is Dictionary and (finance as Dictionary).get(KEY_LEDGER) is Array:
		for row: Variant in (finance as Dictionary)[KEY_LEDGER]:
			if not row is Dictionary:
				continue
			var entry: Dictionary = row
			entry[KEY_DAY] = upgraded.get(KEY_DAY)
			if entry.get(KEY_TYPE) == TYPE_SALE:
				entry[KEY_COST] = 0
	return upgraded


## Keeps the reason from the main save when both files are bad.
func _note_reason(reason: String) -> void:
	if _last_reason.is_empty():
		_last_reason = reason


func _is_whole(value: Variant) -> bool:
	return value is int or (value is float and is_finite(value) and float(value) == floorf(value))
