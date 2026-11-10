extends GutTest
## Negotiation, seller side (roadmap task 1.3). NEG-1 to NEG-7 and NEG-11.
## Numbers follow docs/GAME_DESIGN.md section 6 with the shipped balance:
## insulted below 0.60 of the limit, close from 0.85.

const ASK: int = 1800
const LIMIT: int = 1000


func before_each() -> void:
	EconomyManager.reset(1)


func _rules() -> Dictionary:
	return DataLoader.shared().balance["negotiation"]


func _open(ask: int = ASK, limit: int = LIMIT, patience: int = 3, concession: float = 0.5) -> Negotiation:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "t-1")
	return Negotiation.for_seller(TestFixtures.seller("t-1", camera, ask, limit, patience, concession), _rules())


func test_opens_at_the_sellers_ask() -> void:
	var n: Negotiation = _open()
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.price, ASK)
	assert_eq(n.patience, 3)
	assert_eq(n.trade_id, "t-1")


# NEG-1
func test_accept_closes_at_the_current_price() -> void:
	var n: Negotiation = _open()
	assert_true(n.accept())
	assert_eq(n.state, Negotiation.State.DEAL)
	assert_eq(n.deal_price, ASK)


# NEG-2
func test_counter_at_the_limit_is_a_deal_at_the_counter_price() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(LIMIT), Negotiation.Reaction.DEAL)
	assert_eq(n.state, Negotiation.State.DEAL)
	assert_eq(n.deal_price, LIMIT)


# NEG-2
func test_counter_above_the_limit_is_a_deal_at_the_counter_price() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(1250), Negotiation.Reaction.DEAL)
	assert_eq(n.deal_price, 1250)


# NEG-3: 700 / 1000 = 0.70, closeness 0.25, ask drops 0.5 x 0.25 x 800 = 100.
func test_far_counter_costs_one_patience_and_moves_the_ask() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(700), Negotiation.Reaction.FAR)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.patience, 2)
	assert_eq(n.price, 1700)


# NEG-3: 900 / 1000 = 0.90, closeness 0.75, ask drops 0.5 x 0.75 x 800 = 300.
func test_close_counter_costs_one_patience_and_moves_the_ask_further() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(900), Negotiation.Reaction.CLOSE)
	assert_eq(n.patience, 2)
	assert_eq(n.price, 1500)


func test_counter_exactly_at_the_insult_ratio_is_far_not_insulted() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(600), Negotiation.Reaction.FAR)
	assert_eq(n.patience, 2)
	assert_eq(n.price, ASK, "closeness is zero at the threshold")


func test_counter_exactly_at_the_close_ratio_is_close() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(850), Negotiation.Reaction.CLOSE)


# NEG-3: rounding must never take the ask under the limit.
func test_ask_never_drops_below_the_limit() -> void:
	var n: Negotiation = _open(1050, 1020, 3, 1.0)
	assert_eq(n.counter(1015), Negotiation.Reaction.CLOSE)
	assert_eq(n.price, 1020)


# NEG-4
func test_insulting_counter_costs_two_patience_and_leaves_the_ask() -> void:
	var n: Negotiation = _open()
	assert_eq(n.counter(500), Negotiation.Reaction.INSULTED)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.patience, 1)
	assert_eq(n.price, ASK)


# NEG-4: after the insult, 900 moves the ask by 0.25 x 0.75 x 800 = 150, not 300.
func test_insult_halves_the_concession_for_the_rest_of_the_trade() -> void:
	var n: Negotiation = _open(ASK, LIMIT, 5, 0.5)
	n.counter(500)
	assert_almost_eq(n.concession, 0.25, 0.0001)
	n.counter(900)
	assert_eq(n.price, 1650)


# NEG-5
func test_customer_walks_when_patience_runs_out() -> void:
	var n: Negotiation = _open(ASK, LIMIT, 1)
	assert_eq(n.counter(900), Negotiation.Reaction.CLOSE)
	assert_eq(n.state, Negotiation.State.WALKED)
	assert_eq(n.price, ASK, "no concession from a customer who is leaving")


# NEG-5
func test_insult_can_end_the_trade_at_once() -> void:
	var n: Negotiation = _open(ASK, LIMIT, 2)
	assert_eq(n.counter(500), Negotiation.Reaction.INSULTED)
	assert_eq(n.state, Negotiation.State.WALKED)


# NEG-6
func test_invalid_counters_change_nothing() -> void:
	var n: Negotiation = _open()
	for bad: int in [0, -5, ASK, ASK + 700]:
		assert_eq(n.counter(bad), Negotiation.Reaction.INVALID, "counter %d" % bad)
		assert_eq(n.state, Negotiation.State.OPEN)
		assert_eq(n.price, ASK)
		assert_eq(n.patience, 3)
		assert_almost_eq(n.concession, 0.5, 0.0001)


func test_pass_ends_the_trade() -> void:
	var n: Negotiation = _open()
	assert_true(n.pass_trade())
	assert_eq(n.state, Negotiation.State.PASSED)


# NEG-7
func test_nothing_happens_after_a_deal() -> void:
	var n: Negotiation = _open()
	n.accept()
	_assert_frozen(n, Negotiation.State.DEAL)


# NEG-7
func test_nothing_happens_after_a_pass() -> void:
	var n: Negotiation = _open()
	n.pass_trade()
	_assert_frozen(n, Negotiation.State.PASSED)


# NEG-7
func test_nothing_happens_after_a_walk_away() -> void:
	var n: Negotiation = _open(ASK, LIMIT, 1)
	n.counter(900)
	_assert_frozen(n, Negotiation.State.WALKED)


func _assert_frozen(n: Negotiation, expected: Negotiation.State) -> void:
	var price: int = n.price
	var deal_price: int = n.deal_price
	var patience: int = n.patience
	assert_false(n.accept())
	assert_eq(n.counter(LIMIT + 100), Negotiation.Reaction.INVALID)
	assert_false(n.pass_trade())
	n.apply_inspection(600)
	assert_eq(n.state, expected)
	assert_eq(n.price, price)
	assert_eq(n.deal_price, deal_price)
	assert_eq(n.patience, patience)


# Factors here are 0.9 and 0.5 of the 2000 apparent value. True value 1200
# gives an ask of 1100 (1080 rounded) and a limit of 600.
func test_inspection_defect_recomputes_ask_and_limit_from_true_value() -> void:
	var n: Negotiation = _open()
	n.apply_inspection(1200)
	assert_eq(n.price, 1100)
	assert_eq(n.limit, 600)
	assert_eq(n.state, Negotiation.State.OPEN)
	assert_eq(n.patience, 3)


func test_inspection_never_raises_a_price_already_conceded() -> void:
	var n: Negotiation = _open(ASK, LIMIT, 5)
	n.counter(990)
	n.counter(990)
	var conceded: int = n.price
	n.apply_inspection(1950)
	assert_lte(n.price, conceded)
	assert_lte(n.limit, n.price)


# NEG-11
func test_ask_never_goes_below_the_limit_over_1000_seeded_trades() -> void:
	var broken: int = 0
	for i: int in 1000:
		var rng: RandomNumberGenerator = RngStreams.for_customer(20261110, 1, i)
		var ask: int = Money.nice(rng.randf_range(300.0, 6000.0))
		var limit: int = mini(ask, Money.nice(float(ask) * rng.randf_range(0.45, 0.95)))
		var n: Negotiation = _open(ask, limit, rng.randi_range(2, 6), rng.randf_range(0.2, 0.65))
		while n.state == Negotiation.State.OPEN:
			var before: int = n.price
			n.counter(rng.randi_range(1, maxi(1, n.price - 1)))
			if n.price < n.limit or n.price > before:
				broken += 1
		if n.state == Negotiation.State.DEAL and n.deal_price < n.limit:
			broken += 1
	assert_eq(broken, 0)
