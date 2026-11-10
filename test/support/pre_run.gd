extends GutHookScript
## Runs once before the tests. Points SaveManager at a scratch folder so a
## test run can never overwrite the save of someone playing the game.


func run() -> void:
	SaveManager.save_dir = TestFixtures.TEST_SAVE_DIR
	TestFixtures.clear_saves()
