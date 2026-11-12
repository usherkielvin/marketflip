extends GutTest
## Negotiation, buyer side (roadmap task 2.1). NEG-8, NEG-9, NEG-10, TRD-5.
## Following docs/GAME_DESIGN.md section 6:
## - limit = min(willing, budget)
## - if asking_price > limit * overpriced_factor (balance.json), buyer leaves without offer
## - counter valid only if offer < p <= asking_price
## - if p <= limit -> deal at p
## - otherwise ratio = limit / p, with far (< 0.85) and close (>= 0.85)

const OFFER: int = 1000
const LIMIT: int = 1500
const ASKING_PRICE: int = 2000


func before_each() -> void:
	TestFixtures.reset_managers(5000, 1)


func _rules() -> Dictionary:
	return DataLoader.shared().balance["negotiation"]


func _open_buyer(offer: int = OFFER, limit: int = LIMIT, asking_price: int = ASKING_PRICE, patience: int = 3, concession: float = 0.5) -> Negotiation:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	camera.asking_price = asking_price
	var b: CustomerProfile = TestFixtures.buyer("trade-b1", camera, offer, limit, patience, concession)
	return Negotiation.for_buyer(b, _rules(), asking_price)


# NEG-8
func test_counter_at_the_limit_is_a_deal() -> void:
	var n: Negotiation = _open_buyer()
	assert_eq(n.counter(LIMIT), Negotiation.Reaction.DEAL)
	assert_eq(n.state, Negotiation.State.DEAL)
	assert_eq(n.deal_price, LIMIT)


# NEG-8
func test_counter_below_the_limit_is_a_deal() -> void:
	var n: Negotiation = _open_buyer()
	assert_eq(n.counter(1200), Negotiation.Reaction.DEAL)
	assert_eq(n.state, Negotiation.State.DEAL)
	assert_eq(n.deal_price, 1200)


# NEG-9
func test_asking_price_far_above_limit_leaves_without_an_offer() -> void:
	# Limit is 1000, 1.5 * limit is 1500. Asking price is 1600.
	var n: Negotiation = _open_buyer(800, 1000, 1600)
	assert_eq(n.state, Negotiation.State.WALKED)
	assert_false(n.is_open())
	assert_eq(n.price, 0)
	assert_eq(n.no_offer, Negotiation.NO_OFFER_TOO_EXPENSIVE, "the budget covers the item, so the price is the obstacle")


# Proposal C: when the budget is below what the item is worth to the buyer,
# the budget is the obstacle and the buyer browses.
func test_out_of_reach_with_a_small_budget_is_browsing() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	var b: CustomerProfile = TestFixtures.buyer("trade-b1", camera, 200, 300, 3, 0.5, 300)
	b.willing = 1900
	var n: Negotiation = Negotiation.for_buyer(b, _rules(), 1600)
	assert_eq(n.state, Negotiation.State.WALKED)
	assert_eq(n.no_offer, Negotiation.NO_OFFER_BROWSE)


func test_an_offering_buyer_has_no_no_offer_reason() -> void:
	assert_eq(_open_buyer().no_offer, Negotiation.NO_OFFER_NONE)


# The item may be repriced while the buyer walks in: the offer never starts
# above the asking price.
func test_opening_offer_is_capped_by_the_asking_price_at_open() -> void:
	var n: Negotiation = _open_buyer(1400, 1500, 1200)
	assert_true(n.is_open())
	assert_eq(n.price, 1200)


# NEG-9: the threshold is negotiation.overpriced_factor from balance.json
func test_too_expensive_threshold_comes_from_balance() -> void:
	var rules: Dictionary = _rules().duplicate()
	rules["overpriced_factor"] = 2.0
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	var b: CustomerProfile = TestFixtures.buyer("trade-b1", camera, 800, 1000)
	# 1,900 is above 1.5 x 1,000 but below 2.0 x 1,000.
	assert_true(Negotiation.for_buyer(b, rules, 1900).is_open())
	assert_false(Negotiation.for_buyer(b, rules, 2100).is_open())
	# Exactly at the threshold the buyer still makes an offer.
	assert_true(Negotiation.for_buyer(b, rules, 2000).is_open())


func test_counter_above_asking_price_or_below_offer_is_invalid() -> void:
	var n: Negotiation = _open_buyer()
	assert_eq(n.counter(ASKING_PRICE + 100), Negotiation.Reaction.INVALID)
	assert_eq(n.counter(OFFER), Negotiation.Reaction.INVALID)
	assert_eq(n.counter(OFFER - 100), Negotiation.Reaction.INVALID)
	assert_eq(n.counter(0), Negotiation.Reaction.INVALID)
	assert_eq(n.counter(-50), Negotiation.Reaction.INVALID)
	assert_eq(n.state, Negotiation.State.OPEN)


func test_counter_in_far_band_raises_offer() -> void:
	# limit = 1500, asking_price = 2000 (<= 1500 * 1.5 = 2250). Counter p = 1900.
	# limit / p = 1500 / 1900 = 0.789 (< 0.85 far band)
	var n: Negotiation = _open_buyer(1000, 1500, 2000, 3, 0.5)
	var reaction: Negotiation.Reaction = n.counter(1900)
	assert_eq(reaction, Negotiation.Reaction.FAR)
	assert_eq(n.patience, 2)
	assert_gt(n.price, 1000)
	assert_lte(n.price, 1500)


func test_counter_in_close_band_raises_offer() -> void:
	# limit = 1500, asking_price = 2000. Counter p = 1700.
	# limit / p = 1500 / 1700 = 0.882 (>= 0.85 close band)
	var n: Negotiation = _open_buyer(1000, 1500, 2000, 3, 0.5)
	var reaction: Negotiation.Reaction = n.counter(1700)
	assert_eq(reaction, Negotiation.Reaction.CLOSE)
	assert_eq(n.patience, 2)
	assert_gt(n.price, 1000)
	assert_lte(n.price, 1500)


func test_patience_depletion_causes_buyer_to_walk() -> void:
	var n: Negotiation = _open_buyer(1000, 1500, 2000, 1, 0.5)
	var reaction: Negotiation.Reaction = n.counter(1900)
	assert_eq(reaction, Negotiation.Reaction.FAR)
	assert_eq(n.patience, 0)
	assert_eq(n.state, Negotiation.State.WALKED)
	assert_false(n.is_open())


# TRD-5
func test_successful_sale_through_trading_manager() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	camera.cost_paid = 1200
	camera.asking_price = 2000
	InventoryManager.add(camera)
	assert_true(InventoryManager.has_item("item-cam"))

	var initial_cash: int = FinanceManager.cash()
	var b: CustomerProfile = TestFixtures.buyer("trade-b1", camera, 1400, 1800)

	TradingManager.open_trade(b)
	assert_not_null(TradingManager.current())
	assert_true(TradingManager.current().is_open())

	TradingManager.accept() # accept buyer's offer of 1400

	assert_null(TradingManager.current())
	assert_true(TradingManager.is_settled("trade-b1"))
	assert_false(InventoryManager.has_item("item-cam"))
	assert_eq(FinanceManager.cash(), initial_cash + 1400)
	var entry: Dictionary = FinanceManager.ledger().back()
	assert_eq(entry["type"], FinanceManager.TYPE_SALE)
	assert_eq(entry["cost"], 1200, "TRD-5: the cost is recorded with the sale")
	assert_eq(int(entry["amount"]) - int(entry["cost"]), 200, "TRD-5: profit")


# TRD-5 with a belonging: cost 0, so the whole price is profit
func test_selling_a_belonging_records_the_whole_price_as_profit() -> void:
	var fan: ItemInstance = TestFixtures.item("desk_fan", "good", "item-fan")
	fan.asking_price = 600
	InventoryManager.add(fan)
	TradingManager.open_trade(TestFixtures.buyer("trade-b2", fan, 450, 550))
	TradingManager.accept()
	assert_eq(FinanceManager.ledger().back()["cost"], 0)


# TRD-13 and NEG-9 through the manager: no offer, so no dialog; the trade
# closes at once and nothing is left open
func test_too_expensive_buyer_closes_without_opening_a_trade() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	camera.asking_price = 5000
	InventoryManager.add(camera)
	watch_signals(TradingManager)
	TradingManager.open_trade(TestFixtures.buyer("trade-b3", camera, 800, 1000))
	assert_null(TradingManager.current())
	assert_signal_not_emitted(TradingManager, "trade_opened")
	assert_signal_emit_count(TradingManager, "trade_closed", 1)
	var closed: Negotiation = get_signal_parameters(TradingManager, "trade_closed", 0)[0]
	assert_eq(closed.state, Negotiation.State.WALKED)
	assert_eq(closed.no_offer, Negotiation.NO_OFFER_TOO_EXPENSIVE)
	assert_eq(FinanceManager.cash(), 5000)
	assert_true(InventoryManager.has_item("item-cam"))
	assert_eq(InventoryManager.items().size(), 1)
	assert_false(TradingManager.is_settled("trade-b3"))
	# Nothing is stuck: the next trade can open.
	TradingManager.open_trade(TestFixtures.seller("trade-s1", TestFixtures.item("old_radio", "fair", "radio"), 500, 300))
	assert_not_null(TradingManager.current())


func test_abandon_trade_drops_the_trade_without_any_signal() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	camera.asking_price = 2000
	InventoryManager.add(camera)
	TradingManager.open_trade(TestFixtures.buyer("trade-b6", camera, 1400, 1800))
	watch_signals(TradingManager)
	TradingManager.abandon_trade()
	assert_null(TradingManager.current())
	assert_signal_not_emitted(TradingManager, "trade_closed")
	assert_false(TradingManager.is_settled("trade-b6"))
	assert_eq(FinanceManager.cash(), 5000)
	assert_true(InventoryManager.has_item("item-cam"))


# NEG-10: over 1,000 generated buyers, haggled at random, the offer never
# exceeds the limit and the limit never exceeds the budget.
func test_offer_never_exceeds_the_limit_or_the_budget() -> void:
	var haggle: RandomNumberGenerator = RandomNumberGenerator.new()
	haggle.seed = 10
	var deals: int = 0
	for run_seed: int in 1000:
		TestFixtures.reset_managers(5000, run_seed)
		# A full shelf only brings buyers.
		for i: int in InventoryManager.capacity():
			var stock: ItemInstance = TestFixtures.item("film_camera", "good", "stock-%d" % i)
			stock.asking_price = 1500 + 100 * i
			InventoryManager.add(stock)
		CustomerManager.begin_day(2, 0, 1, 2, 1)
		var buyer: CustomerProfile = CustomerManager.next_customer()
		assert_eq(buyer.intent, CustomerProfile.INTENT_BUY)
		assert_lte(buyer.limit, buyer.budget)
		assert_lte(buyer.opening_price, buyer.limit)
		TradingManager.open_trade(buyer)
		var n: Negotiation = TradingManager.current()
		while n != null and n.is_open():
			assert_lte(n.price, n.limit)
			var low: int = n.price + 1
			var high: int = n.asking_price
			if low > high:
				TradingManager.accept()
			else:
				TradingManager.counter(haggle.randi_range(low, high))
			n = TradingManager.current()
		if TradingManager.is_settled(buyer.trade_id):
			deals += 1
			var sale: Dictionary = FinanceManager.ledger().back()
			assert_lte(int(sale["amount"]), buyer.limit)
			assert_lte(int(sale["amount"]), buyer.budget)
	assert_gt(deals, 0, "some haggles end in a sale")


func test_sale_refused_if_item_not_on_shelf() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	camera.asking_price = 2000
	# Do not add camera to inventory

	var b: CustomerProfile = TestFixtures.buyer("trade-b1", camera, 1400, 1800)
	TradingManager.open_trade(b)
	assert_null(TradingManager.current())


func test_sale_refused_if_already_settled() -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "item-cam")
	camera.asking_price = 2000
	InventoryManager.add(camera)

	var b: CustomerProfile = TestFixtures.buyer("trade-b1", camera, 1400, 1800)
	TradingManager.open_trade(b)
	TradingManager.accept()

	# Attempt to open same trade again
	InventoryManager.add(camera)
	TradingManager.open_trade(b)
	assert_null(TradingManager.current())


# Buyers already judge by true value (GAME_DESIGN section 7), so inspecting
# the shelf item during a sale reveals the defect but never moves the offer.
func test_inspecting_during_a_sale_does_not_change_the_buyers_prices() -> void:
	var lemon: ItemInstance = TestFixtures.item("film_camera", "good", "item-lemon", "lens_fungus")
	lemon.asking_price = 1000
	InventoryManager.add(lemon)
	TradingManager.open_trade(TestFixtures.buyer("trade-b5", lemon, 700, 900))
	TradingManager.inspect()
	var n: Negotiation = TradingManager.current()
	assert_true(lemon.defect_known)
	assert_eq(n.price, 700)
	assert_eq(n.limit, 900)
	assert_true(n.is_open())
