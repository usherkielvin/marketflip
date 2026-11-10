extends GutTest
## MON-1 to MON-3 (docs/TEST_PLAN.md). Rounding rules from GAME_DESIGN section 7:
## step 5 below 200, step 10 below 1,000, step 50 from 1,000 up, nearest step.

## Same layout as the "valuation" block of data/balance.json.
const VALUATION: Dictionary = {
	"nice_low_limit": 200,
	"nice_mid_limit": 1000,
	"nice_step_below_low": 5,
	"nice_step_below_mid": 10,
	"nice_step_from_mid": 50,
}


func before_each() -> void:
	Money.configure(VALUATION)


# MON-1
func test_format_groups_thousands_with_peso_sign() -> void:
	assert_eq(Money.format(12000), "₱12,000")
	assert_eq(Money.format(1234567), "₱1,234,567")
	assert_eq(Money.format(999), "₱999")
	assert_eq(Money.format(1000), "₱1,000")


# MON-2
func test_format_zero_and_negative() -> void:
	assert_eq(Money.format(0), "₱0")
	assert_eq(Money.format(-1500), "-₱1,500")
	assert_eq(Money.format(-5), "-₱5")


# MON-3: step 5 just below 200
func test_nice_below_low_limit_uses_step_5() -> void:
	assert_eq(Money.nice(199.0), 200)
	assert_eq(Money.nice(197.0), 195)
	assert_eq(Money.nice(198.0), 200)
	assert_eq(Money.nice(12.4), 10)


# MON-3: step 10 from 200 up to 999
func test_nice_from_low_to_mid_limit_uses_step_10() -> void:
	assert_eq(Money.nice(200.0), 200)
	assert_eq(Money.nice(203.0), 200)
	assert_eq(Money.nice(205.0), 210)
	assert_eq(Money.nice(994.0), 990)
	assert_eq(Money.nice(999.0), 1000)


# MON-3: step 50 from 1,000 up
func test_nice_from_mid_limit_uses_step_50() -> void:
	assert_eq(Money.nice(1000.0), 1000)
	assert_eq(Money.nice(1024.0), 1000)
	assert_eq(Money.nice(1025.0), 1050)
	assert_eq(Money.nice(1074.9), 1050)


func test_nice_returns_int() -> void:
	assert_typeof(Money.nice(1440.0), TYPE_INT)


# GAME_DESIGN section 7 worked example: base 2,200 x demand 1.16 x Good 0.90
# gives an estimated value of 2,300; 80% of a 1,800 ask gives 1,450.
func test_nice_matches_film_camera_example() -> void:
	assert_eq(Money.nice(2200.0 * 1.16 * 0.90), 2300)
	assert_eq(Money.nice(1800.0 * 0.80), 1450)


func test_shipped_balance_matches_design_steps() -> void:
	var loader: DataLoader = DataLoader.new()
	assert_true(loader.load_all(), "data files failed to load: %s" % [loader.errors])
	Money.configure(loader.balance["valuation"])
	assert_eq(Money.nice(197.0), 195)
	assert_eq(Money.nice(994.0), 990)
	assert_eq(Money.nice(1024.0), 1000)
