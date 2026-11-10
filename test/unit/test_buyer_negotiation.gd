extends GutTest
## Negotiation, buyer side (roadmap task 2.1). NEG-8, NEG-9, NEG-10, TRD-5.
## Following docs/GAME_DESIGN.md section 6:
## - limit = min(willing, budget)
## - if asking_price > limit * 1.5, buyer leaves without offer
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
