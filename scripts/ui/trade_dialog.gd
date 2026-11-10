extends PanelContainer
## One negotiation on screen (docs/DESIGN_SYSTEM.md section 7). It shows what
## TradingManager reports and forwards button taps; it decides nothing.

const TEXT_BUY: String = "Buy"
const TEXT_COUNTER: String = "Counter"
const TEXT_PASS: String = "Pass"
const TEXT_INSPECT: String = "Inspect"
const TEXT_VERIFIED: String = "Verified"
const TEXT_DEFECT: String = "Defect: %s"
const PERCENT_PER_UNIT: float = 100.0

var _negotiation: Negotiation = null

@onready var _item_icon: TextureRect = %ItemIcon
@onready var _item_name: Label = %ItemName
@onready var _item_description: Label = %ItemDescription
@onready var _trend: TrendBadge = %TrendBadge
@onready var _inspect: PixelButton = %InspectButton
@onready var _inspect_result: Label = %InspectResult
@onready var _customer_price: PesoLabel = %CustomerPrice
@onready var _stepper: OfferStepper = %OfferStepper
@onready var _estimated: PesoLabel = %EstimatedValue
@onready var _verified: Label = %VerifiedBadge
@onready var _buy: PixelButton = %BuyButton
@onready var _counter: PixelButton = %CounterButton
@onready var _pass: PixelButton = %PassButton


func _ready() -> void:
	visible = false
	_buy.set_label(TEXT_BUY)
	_counter.set_label(TEXT_COUNTER)
	_pass.set_label(TEXT_PASS)
	_inspect.set_label(TEXT_INSPECT)
	_buy.pressed.connect(_on_buy_pressed)
	_counter.pressed.connect(_on_counter_pressed)
	_pass.pressed.connect(_on_pass_pressed)
	_inspect.pressed.connect(_on_inspect_pressed)
	_stepper.value_changed.connect(_on_offer_changed)
	TradingManager.trade_opened.connect(_on_trade_opened)
	TradingManager.trade_updated.connect(_on_trade_updated)
	TradingManager.trade_closed.connect(_on_trade_closed)
	TradingManager.inspection_done.connect(_on_inspection_done)
	TradingManager.action_refused.connect(_on_action_refused)
	FinanceManager.cash_changed.connect(_on_cash_changed)


func _on_trade_opened(negotiation: Negotiation) -> void:
	_negotiation = negotiation
	var item: ItemInstance = negotiation.profile.item
	_item_icon.texture = load(item.def.icon) as Texture2D if ResourceLoader.exists(item.def.icon) else null
	_item_name.text = item.def.name
	_item_description.text = item.condition.capitalize() + " condition"
	_item_description.tooltip_text = item.def.description
	_trend.set_trend(EconomyManager.trend(item.def.category) * PERCENT_PER_UNIT)
	_set_locked(false)
	_refresh()
	_stepper.set_value(TradingManager.suggested_counter())
	visible = true


func _on_trade_updated(_negotiation_now: Negotiation, _reaction: Negotiation.Reaction) -> void:
	_set_locked(false)
	_refresh()


func _on_inspection_done(_found_defect: bool) -> void:
	_set_locked(false)
	_refresh()


func _on_action_refused(_reason: String) -> void:
	_set_locked(false)


func _on_cash_changed(_cash: int) -> void:
	if _negotiation != null and _negotiation.is_open():
		_refresh()


func _on_trade_closed(_closed: Negotiation, _outcome: Negotiation.State) -> void:
	_negotiation = null
	visible = false


func _on_buy_pressed() -> void:
	if not _can_act():
		return
	_set_locked(true)
	TradingManager.accept()


func _on_counter_pressed() -> void:
	if not _can_act() or not _stepper.is_usable():
		return
	_set_locked(true)
	TradingManager.counter(_stepper.value())


func _on_pass_pressed() -> void:
	if not _can_act():
		return
	_set_locked(true)
	TradingManager.pass_trade()


func _on_inspect_pressed() -> void:
	if not _can_act():
		return
	_set_locked(true)
	TradingManager.inspect()


func _on_offer_changed(price: int) -> void:
	_counter.set_sub_label(Money.format(price) if price > 0 else "")


func _can_act() -> bool:
	return _negotiation != null and _negotiation.is_open() and not _buy.disabled


## Buttons lock on the first tap and unlock when the manager answers.
func _set_locked(locked: bool) -> void:
	for button: PixelButton in [_buy, _counter, _pass, _inspect]:
		button.set_busy(locked)


## Redraws everything that can change during a trade.
func _refresh() -> void:
	if _negotiation == null:
		return
	var item: ItemInstance = _negotiation.profile.item
	_customer_price.set_amount(_negotiation.price)
	_buy.set_sub_label(Money.format(_negotiation.price))
	_estimated.set_amount(EconomyManager.estimated_value(item))
	_inspect.visible = not item.inspected
	_inspect.set_sub_label(Money.format(TradingManager.inspection_fee(item)))
	_inspect_result.visible = item.inspected and item.defect_known
	if item.defect_known:
		_inspect_result.text = TEXT_DEFECT % DataLoader.shared().defect_name(item.defect_id)
	_verified.visible = item.inspected and not item.defect_known
	_verified.text = TEXT_VERIFIED
	var highest: int = TradingManager.max_counter()
	var step: int = TradingManager.counter_step()
	_stepper.set_range(step, highest, step)
	_counter.disabled = not _stepper.is_usable()
	_on_offer_changed(_stepper.value())
