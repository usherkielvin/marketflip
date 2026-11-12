extends GutTest
## Milestone 0 smoke test: the eight manager autoloads exist and expose the
## persistence contract from docs/ARCHITECTURE.md section 4.

const MANAGER_NAMES: Array[String] = [
	"GameManager",
	"CustomerManager",
	"TradingManager",
	"InventoryManager",
	"EconomyManager",
	"FinanceManager",
	"StoryManager",
	"SaveManager",
]

const CONTRACT_METHODS: Array[String] = ["reset", "to_dict", "from_dict"]


func test_every_manager_is_an_autoload() -> void:
	var root: Window = get_tree().root
	for manager_name: String in MANAGER_NAMES:
		assert_not_null(root.get_node_or_null(manager_name), "%s autoload is missing" % manager_name)


func test_every_manager_has_the_persistence_contract() -> void:
	var root: Window = get_tree().root
	for manager_name: String in MANAGER_NAMES:
		var manager: Node = root.get_node_or_null(manager_name)
		if manager == null:
			fail_test("%s autoload is missing" % manager_name)
			continue
		for method_name: String in CONTRACT_METHODS:
			assert_true(manager.has_method(method_name), "%s.%s() is missing" % [manager_name, method_name])


func test_to_dict_returns_a_dictionary() -> void:
	var root: Window = get_tree().root
	for manager_name: String in MANAGER_NAMES:
		var manager: Node = root.get_node_or_null(manager_name)
		if manager == null:
			continue
		var data: Variant = manager.call("to_dict")
		assert_typeof(data, TYPE_DICTIONARY, "%s.to_dict() must return a Dictionary" % manager_name)


# Two checkouts share one user:// folder, so each test run writes only into
# a folder named after its own process.
func test_test_scratch_folders_are_unique_to_this_run() -> void:
	var run_dir: String = TestFixtures.RUN_DIR
	assert_true(run_dir.ends_with(str(OS.get_process_id())), "run folder carries the process id")
	assert_true(TestFixtures.TEST_SAVE_DIR.begins_with(run_dir))
	assert_true(TestFixtures.scratch_dir("x").begins_with(run_dir))
	assert_eq(SaveManager.save_dir, TestFixtures.TEST_SAVE_DIR)


# Android back opens the pause panel (docs/ARCHITECTURE.md section 11), so
# the engine must not quit the app on a back request by itself.
func test_android_back_does_not_quit_the_app() -> void:
	assert_false(ProjectSettings.get_setting("application/config/quit_on_go_back"))
	assert_false(get_tree().quit_on_go_back)
