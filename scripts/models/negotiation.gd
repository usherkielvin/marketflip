class_name Negotiation
extends RefCounted
## One negotiation, following docs/GAME_DESIGN.md section 6.
## Handles both a customer selling to the shop and a buyer buying from it.
## Once the state is not OPEN, nothing changes it.

enum State { OPEN, DEAL, WALKED, PASSED }
enum Reaction { INVALID, DEAL, INSULTED, FAR, CLOSE }

## Why a buyer left without making an offer. The values are also the names of
## the line lists in data/customer_types.json.
const NO_OFFER_NONE: String = ""
const NO_OFFER_TOO_EXPENSIVE: String = "too_expensive"
const NO_OFFER_BROWSE: String = "browse"

var trade_id: String = ""
var profile: CustomerProfile = null
var intent: String = CustomerProfile.INTENT_SELL
## The customer's current price (seller's ask or buyer's offer).
var price: int = 0
## Hidden limit: the lowest price a seller accepts or the highest a buyer pays.
var limit: int = 0
## Upper bound when selling to a buyer: the shelf item's asking price.
var asking_price: int = 0
var patience: int = 0
var start_patience: int = 0
var concession: float = 0.0
var state: State = State.OPEN
## The agreed price once the state is DEAL.
var deal_price: int = 0
var last_reaction: Reaction = Reaction.INVALID
## Set when a buyer left at once without an offer; the state is then WALKED.
var no_offer: String = NO_OFFER_NONE

## The "negotiation" block of balance.json.
var _rules: Dictionary = {}


static func for_seller(seller: CustomerProfile, rules: Dictionary) -> Negotiation:
	var n: Negotiation = Negotiation.new()
	n.profile = seller
	n.trade_id = seller.trade_id
	n.intent = CustomerProfile.INTENT_SELL
	n.price = seller.opening_price
	n.limit = mini(seller.limit, seller.opening_price)
	n.patience = seller.patience
	n.start_patience = seller.patience
	n.concession = seller.concession
	n._rules = rules
	return n


static func for_buyer(buyer: CustomerProfile, rules: Dictionary, item_asking_price: int) -> Negotiation:
	var n: Negotiation = Negotiation.new()
	n.profile = buyer
	n.trade_id = buyer.trade_id
	n.intent = CustomerProfile.INTENT_BUY
	n.limit = buyer.limit
	n.asking_price = item_asking_price
	n._rules = rules
	# Out of reach: the buyer leaves without an offer.
	if float(item_asking_price) > float(buyer.limit) * float(rules["overpriced_factor"]):
		n.state = State.WALKED
		n.price = 0
		n.patience = 0
		n.no_offer = _no_offer_reason(buyer)
		return n
	# The shop may have repriced the item while the buyer walked in.
	n.price = mini(buyer.opening_price, item_asking_price)
	n.patience = buyer.patience
	n.start_patience = buyer.patience
	n.concession = buyer.concession
	return n


## M2_CONTRACT proposal C (owner approval pending): the price is the
## obstacle when the budget covers what the item is worth to the buyer;
## otherwise their budget is.
static func _no_offer_reason(buyer: CustomerProfile) -> String:
	if buyer.budget >= buyer.willing:
		return NO_OFFER_TOO_EXPENSIVE
	return NO_OFFER_BROWSE


func is_open() -> bool:
	return state == State.OPEN


## Close deal at the customer's current price.
func accept() -> bool:
	if state != State.OPEN:
		return false
	deal_price = price
	state = State.DEAL
	return true


func pass_trade() -> bool:
	if state != State.OPEN:
		return false
	state = State.PASSED
	return true


## The player counters with price `p`.
## When buying from a seller: valid only if 1 <= p < price.
## When selling to a buyer: valid only if price < p <= asking_price.
func counter(p: int) -> Reaction:
	if state != State.OPEN:
		return Reaction.INVALID
	if intent == CustomerProfile.INTENT_BUY:
		return _counter_buyer(p)
	return _counter_seller(p)


func _counter_seller(p: int) -> Reaction:
	if p < 1 or p >= price:
		return Reaction.INVALID
	if p >= limit:
		deal_price = p
		state = State.DEAL
		last_reaction = Reaction.DEAL
		return last_reaction
	var insult_ratio: float = float(_rules["insult_ratio"])
	var ratio: float = float(p) / float(limit)
	if ratio < insult_ratio:
		last_reaction = Reaction.INSULTED
		patience -= int(_rules["insult_patience_loss"])
		concession *= float(_rules["insult_concession_factor"])
	elif ratio < float(_rules["close_ratio"]):
		last_reaction = Reaction.FAR
		patience -= int(_rules["far_patience_loss"])
	else:
		last_reaction = Reaction.CLOSE
		patience -= int(_rules["close_patience_loss"])
	if patience <= 0:
		patience = 0
		state = State.WALKED
		return last_reaction
	if last_reaction != Reaction.INSULTED:
		var closeness: float = (ratio - insult_ratio) / (1.0 - insult_ratio)
		var lowered: int = Money.nice(float(price) - concession * closeness * float(price - limit))
		price = clampi(lowered, limit, price)
	return last_reaction


func _counter_buyer(p: int) -> Reaction:
	if p <= price or p > asking_price:
		return Reaction.INVALID
	if p <= limit:
		deal_price = p
		state = State.DEAL
		last_reaction = Reaction.DEAL
		return last_reaction
	var insult_ratio: float = float(_rules["insult_ratio"])
	var ratio: float = float(limit) / float(p)
	if ratio < insult_ratio:
		last_reaction = Reaction.INSULTED
		patience -= int(_rules["insult_patience_loss"])
		concession *= float(_rules["insult_concession_factor"])
	elif ratio < float(_rules["close_ratio"]):
		last_reaction = Reaction.FAR
		patience -= int(_rules["far_patience_loss"])
	else:
		last_reaction = Reaction.CLOSE
		patience -= int(_rules["close_patience_loss"])
	if patience <= 0:
		patience = 0
		state = State.WALKED
		return last_reaction
	if last_reaction != Reaction.INSULTED:
		var closeness: float = (ratio - insult_ratio) / (1.0 - insult_ratio)
		var raised: int = Money.nice(float(price) + concession * closeness * float(limit - price))
		price = clampi(raised, price, limit)
	return last_reaction


## A defect was found: a seller's ask and limit are recomputed from the true
## value. The price only ever drops; a price already conceded is kept.
## A buyer already judged the item by its true value, so nothing changes.
func apply_inspection(true_value: int) -> void:
	if state != State.OPEN or profile == null or intent != CustomerProfile.INTENT_SELL:
		return
	var new_ask: int = maxi(1, Money.nice(float(true_value) * profile.ask_factor))
	var new_limit: int = Money.nice(float(true_value) * profile.limit_factor)
	price = mini(price, new_ask)
	limit = mini(mini(limit, new_limit), price)
