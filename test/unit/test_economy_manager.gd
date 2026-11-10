extends GutTest
## Value math in EconomyManager (roadmap task 1.1). ECO-5 from docs/TEST_PLAN.md.
## Demand is fixed at its starting value until Milestone 4.


func before_each() -> void:
	EconomyManager.reset(1)


# ECO-5
func test_film_camera_example_is_2300() -> void:
	EconomyManager.from_dict({"demand": {"electronics": 1.16}})
	var camera: ItemInstance = TestFixtures.item("film_camera", "good")
	assert_eq(EconomyManager.apparent_value(camera), 2300)


func test_demand_is_fixed_at_the_starting_value() -> void:
	var start: float = float(DataLoader.shared().balance["market"]["demand_start"])
	for category: String in ["electronics", "appliances", "books_media", "home_goods", "collectibles"]:
		assert_almost_eq(EconomyManager.demand(category), start, 0.0001, category)


func test_apparent_value_uses_condition_multiplier() -> void:
	# 2200 x 1.00 gives 1980 at Good, 990 at Poor, 2420 at Mint, before rounding.
	assert_eq(EconomyManager.apparent_value(TestFixtures.item("film_camera", "good")), 2000)
	assert_eq(EconomyManager.apparent_value(TestFixtures.item("film_camera", "poor")), 990)
	assert_eq(EconomyManager.apparent_value(TestFixtures.item("film_camera", "mint")), 2400)


func test_true_value_without_defect_equals_apparent() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good")
	assert_eq(EconomyManager.true_value(camera), EconomyManager.apparent_value(camera))


func test_true_value_applies_the_defect_multiplier() -> void:
	# sticky_shutter is 0.60 in items.json: 2000 x 0.60 = 1200.
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "x", "sticky_shutter")
	assert_eq(EconomyManager.true_value(camera), 1200)
	assert_eq(EconomyManager.apparent_value(camera), 2000, "apparent value ignores the defect")


func test_estimated_value_hides_a_defect_nobody_has_found() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "x", "sticky_shutter")
	assert_eq(EconomyManager.estimated_value(camera), 2000)


func test_estimated_value_shows_true_value_once_the_defect_is_known() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "x", "sticky_shutter")
	camera.defect_known = true
	assert_eq(EconomyManager.estimated_value(camera), 1200)


func test_values_are_int() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "x", "lens_fungus")
	assert_typeof(EconomyManager.apparent_value(camera), TYPE_INT)
	assert_typeof(EconomyManager.true_value(camera), TYPE_INT)
	assert_typeof(EconomyManager.estimated_value(camera), TYPE_INT)


func test_demand_survives_to_dict_and_from_dict() -> void:
	EconomyManager.from_dict({"demand": {"electronics": 1.16, "appliances": 0.9}})
	var saved: Dictionary = JSON.parse_string(JSON.stringify(EconomyManager.to_dict()))
	EconomyManager.reset(1)
	EconomyManager.from_dict(saved)
	assert_almost_eq(EconomyManager.demand("electronics"), 1.16, 0.0001)
	assert_almost_eq(EconomyManager.demand("appliances"), 0.9, 0.0001)


func test_demand_outside_the_allowed_band_is_clamped_on_load() -> void:
	EconomyManager.from_dict({"demand": {"electronics": 9.0, "appliances": 0.01}})
	var market: Dictionary = DataLoader.shared().balance["market"]
	assert_almost_eq(EconomyManager.demand("electronics"), float(market["demand_max"]), 0.0001)
	assert_almost_eq(EconomyManager.demand("appliances"), float(market["demand_min"]), 0.0001)


func test_reset_restores_starting_demand() -> void:
	EconomyManager.from_dict({"demand": {"electronics": 1.16}})
	EconomyManager.reset(1)
	assert_almost_eq(EconomyManager.demand("electronics"), 1.0, 0.0001)
