extends Node
## TradingManager autoload: the one open negotiation, inspection, and the
## single settlement of a deal (docs/GAME_DESIGN.md sections 6 and 7).
## Milestone 1 handles customers selling to the shop.
##
## Safety rules enforced here: no purchase or inspection without the cash, no
## purchase with a full shelf, no trade settled twice (also after a reload),
## and counters outside the valid range are ignored.

signal trade_opened(negotiation: Negotiation)
signal trade_updated(negotiation: Negotiation, reaction: Negotiation.Reaction)
signal trade_closed(negotiation: Negotiation, outcome: Negotiation.State)
signal inspection_done(found_defect: bool)
signal action_refused(reason: String)

const REFUSED_NOT_ENOUGH_CASH: String = "not_enough_cash"
const REFUSED_SHELF_FULL: String = "shelf_full"
const REFUSED_ALREADY_SETTLED: String = "already_settled"
const REFUSED_ALREADY_INSPECTED: String = "already_inspected"

const KEY_SETTLED: String = "settled_trade_ids"

var _current: Negotiation = null
var _settled: Dictionary[String, bool] = {}


func reset(_run_seed: int) -> void:
	_current = null
	_settled.clear()


## The open negotiation, or null.
func current() -> Negotiation:
	return _current


func is_settled(trade_id: String) -> bool:
	return _settled.has(trade_id)


## Starts a negotiation with a customer who is selling. Ignored while another
## trade is open; refused when this trade was already settled.
func open_trade(profile: CustomerProfile) -> void:
	if _current != null or profile == null or profile.item == null:
		return
	if profile.intent != CustomerProfile.INTENT_SELL:
		return
	if is_settled(profile.trade_id):
		action_refused.emit(REFUSED_ALREADY_SETTLED)
		return
	_current = Negotiation.for_seller(profile, DataLoader.shared().balance["negotiation"])
	trade_opened.emit(_current)


## What inspecting this item costs.
func inspection_fee(item: ItemInstance) -> int:
	var rules: Dictionary = DataLoader.shared().balance["inspection"]
	var share: float = float(rules["fee_share_of_apparent"])
	return maxi(int(rules["min_fee"]), Money.nice(share * float(EconomyManager.apparent_value(item))))


## The step between offers for the open trade; 0 with no trade open.
func counter_step() -> int:
	if _current == null:
		return 0
	return Money.step_for(float(_current.price))


## The highest counter that is still valid: below the customer's price, on
## the step grid and covered by cash. 0 when no counter is possible.
func max_counter() -> int:
	if _current == null:
		return 0
	var step: int = counter_step()
	var ceiling: int = mini(_current.price - 1, FinanceManager.cash())
	return maxi(0, ceiling - posmod(ceiling, step))


## Where the offer stepper starts: a share of the customer's price, kept
## inside the valid range. 0 when no counter is possible.
func suggested_counter() -> int:
	var highest: int = max_counter()
	if highest <= 0:
		return 0
	var share: float = float(DataLoader.shared().balance["negotiation"]["offer_start_share"])
	return clampi(Money.nice(share * float(_current.price)), counter_step(), highest)


## Pays the fee and reveals whether the item has a defect. Once per item.
func inspect() -> void:
	if _current == null:
		return
	var item: ItemInstance = _current.profile.item
	if item.inspected:
		action_refused.emit(REFUSED_ALREADY_INSPECTED)
		return
	if not FinanceManager.spend(inspection_fee(item), FinanceManager.TYPE_INSPECTION):
		action_refused.emit(REFUSED_NOT_ENOUGH_CASH)
		return
	item.inspected = true
	var found_defect: bool = item.has_defect()
	if found_defect:
		item.defect_known = true
		_current.apply_inspection(EconomyManager.true_value(item))
	inspection_done.emit(found_defect)


## Buy at the customer's current price.
func accept() -> void:
	if _current == null or not _can_buy_at(_current.price):
		return
	if _current.accept():
		_settle()


## Offer a different price. Ignored when it is not below the customer's price.
func counter(price: int) -> void:
	if _current == null or price < 1 or price >= _current.price:
		return
	if not _can_buy_at(price):
		return
	var reaction: Negotiation.Reaction = _current.counter(price)
	if reaction == Negotiation.Reaction.INVALID:
		return
	match _current.state:
		Negotiation.State.DEAL:
			_settle()
		Negotiation.State.WALKED:
			_close()
		_:
			trade_updated.emit(_current, reaction)


func pass_trade() -> void:
	if _current != null and _current.pass_trade():
		_close()


func to_dict() -> Dictionary:
	var ids: Array[String] = []
	ids.assign(_settled.keys())
	return {KEY_SETTLED: ids}


## An open negotiation is never saved; the same customer returns on resume.
func from_dict(data: Dictionary) -> void:
	_current = null
	_settled.clear()
	var saved: Variant = data.get(KEY_SETTLED)
	if saved is Array:
		var ids: Array = saved
		for id: Variant in ids:
			if id is String:
				_settled[id] = true


## Every check that must pass before any cash moves.
func _can_buy_at(price: int) -> bool:
	if is_settled(_current.trade_id):
		action_refused.emit(REFUSED_ALREADY_SETTLED)
		return false
	if InventoryManager.is_full():
		action_refused.emit(REFUSED_SHELF_FULL)
		return false
	if not FinanceManager.can_afford(price):
		action_refused.emit(REFUSED_NOT_ENOUGH_CASH)
		return false
	return true


## Moves the cash and the item exactly once for a negotiation that reached DEAL.
func _settle() -> void:
	var negotiation: Negotiation = _current
	var item: ItemInstance = negotiation.profile.item
	_settled[negotiation.trade_id] = true
	if not FinanceManager.spend(negotiation.deal_price, FinanceManager.TYPE_PURCHASE):
		push_error("TradingManager: settlement of %s could not take the cash" % negotiation.trade_id)
		_close()
		return
	item.cost_paid = negotiation.deal_price
	item.asking_price = EconomyManager.estimated_value(item)
	if not InventoryManager.add(item):
		push_error("TradingManager: settlement of %s could not shelve the item" % negotiation.trade_id)
	_close()


func _close() -> void:
	var negotiation: Negotiation = _current
	_current = null
	trade_closed.emit(negotiation, negotiation.state)
