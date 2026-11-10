class_name Negotiation
extends RefCounted
## One negotiation, following docs/GAME_DESIGN.md section 6. Milestone 1
## covers a customer selling to the shop; the buyer side arrives in Milestone 2.
## Once the state is not OPEN, nothing changes it.

enum State { OPEN, DEAL, WALKED, PASSED }
enum Reaction { INVALID, DEAL, INSULTED, FAR, CLOSE }

var trade_id: String = ""
var profile: CustomerProfile = null
## The customer's current price.
var price: int = 0
## Hidden limit: the lowest price a seller accepts.
var limit: int = 0
var patience: int = 0
var start_patience: int = 0
var concession: float = 0.0
var state: State = State.OPEN
## The agreed price once the state is DEAL.
var deal_price: int = 0
var last_reaction: Reaction = Reaction.INVALID

## The "negotiation" block of balance.json.
var _rules: Dictionary = {}


static func for_seller(seller: CustomerProfile, rules: Dictionary) -> Negotiation:
	var n: Negotiation = Negotiation.new()
	n.profile = seller
	n.trade_id = seller.trade_id
	n.price = seller.opening_price
	n.limit = mini(seller.limit, seller.opening_price)
	n.patience = seller.patience
	n.start_patience = seller.patience
	n.concession = seller.concession
	n._rules = rules
	return n


func is_open() -> bool:
	return state == State.OPEN


## Buy at the customer's current price.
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


## The player offers `p`. Valid only while open and when 1 <= p < price; the
## cash check belongs to TradingManager. An invalid counter changes nothing.
func counter(p: int) -> Reaction:
	if state != State.OPEN or p < 1 or p >= price:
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


## A defect was found: the ask and the limit are recomputed from the true
## value. The price only ever drops; a price already conceded is kept.
func apply_inspection(true_value: int) -> void:
	if state != State.OPEN or profile == null:
		return
	var new_ask: int = maxi(1, Money.nice(float(true_value) * profile.ask_factor))
	var new_limit: int = Money.nice(float(true_value) * profile.limit_factor)
	price = mini(price, new_ask)
	limit = mini(mini(limit, new_limit), price)
