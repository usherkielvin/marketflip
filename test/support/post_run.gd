extends GutHookScript
## Runs once after the tests. Removes this run's scratch folder.


func run() -> void:
	TestFixtures.remove_dir(TestFixtures.RUN_DIR)
