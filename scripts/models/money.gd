class_name Money
extends RefCounted
## Whole-peso money helpers. All money in the game is int pesos and is shown
## only through format(). Rounding steps for nice() come from the "valuation"
## block of data/balance.json and must be set with configure() first.

const SYMBOL: String = "₱"
const GROUP_SEPARATOR: String = ","
const GROUP_SIZE: int = 3

static var _low_limit: float = 0.0
static var _mid_limit: float = 0.0
static var _step_below_low: int = 0
static var _step_below_mid: int = 0
static var _step_from_mid: int = 0
static var _configured: bool = false


## Takes the "valuation" block of balance.json (already validated by DataLoader).
static func configure(valuation: Dictionary) -> void:
	_low_limit = float(valuation["nice_low_limit"])
	_mid_limit = float(valuation["nice_mid_limit"])
	_step_below_low = int(valuation["nice_step_below_low"])
	_step_below_mid = int(valuation["nice_step_below_mid"])
	_step_from_mid = int(valuation["nice_step_from_mid"])
	_configured = true


static func is_configured() -> bool:
	return _configured


## "₱12,000", "₱0", "-₱1,500".
static func format(pesos: int) -> String:
	var digits: String = str(absi(pesos))
	var grouped: String = ""
	var count: int = 0
	for i: int in range(digits.length() - 1, -1, -1):
		if count > 0 and count % GROUP_SIZE == 0:
			grouped = GROUP_SEPARATOR + grouped
		grouped = digits[i] + grouped
		count += 1
	var sign_text: String = "-" if pesos < 0 else ""
	return sign_text + SYMBOL + grouped


## Rounds a peso amount to the nearest step for its size (halves round up).
static func nice(value: float) -> int:
	if not _configured:
		push_error("Money.nice() called before Money.configure()")
		return roundi(value)
	var step: int = step_for(value)
	return roundi(value / step) * step


## The rounding step that applies to an amount of this size.
static func step_for(value: float) -> int:
	if not _configured:
		push_error("Money.step_for() called before Money.configure()")
		return 1
	if value < _low_limit:
		return _step_below_low
	if value < _mid_limit:
		return _step_below_mid
	return _step_from_mid
