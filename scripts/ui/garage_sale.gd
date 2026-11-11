extends Node2D
## The garage-sale hub of v0.1: top bar, one customer at a time, the trade
## dialog and the shelf strip. It displays manager state and forwards input;
## it changes nothing by itself (docs/ARCHITECTURE.md sections 2 and 7).

const CUSTOMER_SCENE: PackedScene = preload("res://scenes/customer.tscn")
const ITEM_CARD_SCENE: PackedScene = preload("res://scenes/ui/item_card.tscn")
const ICON_DAY: Texture2D = preload("res://assets/ui/icons/icon_day.png")
const ICON_CASH: Texture2D = preload("res://assets/ui/icons/icon_cash.png")

const TEXT_DAY: String = "Day %d"
const TEXT_SHELF_COUNT: String = "%d/%d"
const TEXT_CUSTOMER_COMING: String = "A customer is coming."
const TEXT_CUSTOMER_LEAVING: String = "The customer is leaving."
const TEXT_NO_CUSTOMERS: String = "No more customers today."
const TEXT_SHELF_FULL_NO_SELLERS: String = "Your shelf is full, so no sellers are coming."
const TEXT_CLEAN: String = "Verified clean."
const TEXT_DEFECT_FOUND: String = "Defect found: %s. The price dropped."
const REFUSAL_TEXT: Dictionary = {
	TradingManager.REFUSED_NOT_ENOUGH_CASH: "Not enough cash.",
	TradingManager.REFUSED_SHELF_FULL: "Your shelf is full.",
	TradingManager.REFUSED_ALREADY_SETTLED: "That trade is already done.",
	TradingManager.REFUSED_ALREADY_INSPECTED: "You already inspected this item.",
}
const REACTION_LINE: Dictionary = {
	Negotiation.Reaction.INSULTED: "insulted",
	Negotiation.Reaction.FAR: "far",
	Negotiation.Reaction.CLOSE: "close",
}
const LINE_GREET: String = "greet"
const LINE_DEAL: String = "deal"
const LINE_WALK: String = "walk"

var _actor: CustomerActor = null
var _profile: CustomerProfile = null
var _turn: int = 0
var _session_started: bool = false
var _screens: MarketScreens

@onready var _spawn: Marker2D = %SpawnPoint
@onready var _counter: Marker2D = %CounterPoint
@onready var _exit: Marker2D = %ExitPoint
@onready var _customers: Node2D = %Customers
@onready var _day_chip: StatChip = %DayChip
@onready var _cash_chip: StatChip = %CashChip
@onready var _bubble: SpeechBubble = %SpeechBubble
@onready var _day_prompt: Control = %DayPrompt
@onready var _day_prompt_text: Label = %DayPromptText
@onready var _shelf_items: HBoxContainer = %ShelfItems
@onready var _shelf_count: Label = %ShelfCount
@onready var _toast: Toast = %Toast


func _ready() -> void:
	get_viewport().size_changed.connect(_align_world)
	_align_world()
	_day_chip.set_icon(ICON_DAY)
	_cash_chip.set_icon(ICON_CASH)
	FinanceManager.cash_changed.connect(_on_cash_changed)
	InventoryManager.inventory_changed.connect(_refresh_shelf)
	CustomerManager.customer_ready.connect(_on_customer_ready)
	TradingManager.trade_opened.connect(_on_trade_opened)
	TradingManager.trade_updated.connect(_on_trade_updated)
	TradingManager.trade_closed.connect(_on_trade_closed)
	TradingManager.inspection_done.connect(_on_inspection_done)
	TradingManager.action_refused.connect(_on_action_refused)
	_screens = MarketScreens.new()
	_screens.name = "MarketScreens"
	_screens.process_mode = Node.PROCESS_MODE_ALWAYS
	$UI.add_child(_screens)
	_screens.attach_tabs($UI/SafeArea/ScreenMargin/Layout)
	_screens.session_requested.connect(start_session)
	$UI/SafeArea/ScreenMargin/Layout/TopBar/MenuButton.pressed.connect(_screens.show_menu)
	$UI/SafeArea/ScreenMargin/Layout/TopBar/MenuButton.pressed.connect(SoundService.play_click)
	_bubble.speech_started.connect(_on_speech_started)
	_bubble.speech_completed.connect(_on_speech_completed)
	$UI/SafeArea.hide()


func start_session(new_run: bool = false) -> void:
	get_tree().paused = false
	_screens.hide_menu()
	$UI/SafeArea.show()
	$World.show()
	if _session_started and not new_run:
		return
	if _actor != null:
		_actor.free()
		_actor = null
	_profile = null
	_bubble.clear()
	%TradeDialog.hide()
	_session_started = true
	if new_run:
		GameManager.new_game()
		SaveManager.save_game()
	else:
		GameManager.launch()
	_day_chip.set_text(TEXT_DAY % GameManager.day)
	_on_cash_changed(FinanceManager.cash())
	_refresh_shelf()
	_request_next_customer()


func show_inventory() -> bool:
	return _screens.show_inventory()


func _align_world() -> void:
	# Match the cover-scaled backdrop on both standard and taller phones.
	var design: Vector2 = Vector2(
		ProjectSettings.get_setting("display/window/size/viewport_width"),
		ProjectSettings.get_setting("display/window/size/viewport_height"))
	var view: Vector2 = get_viewport_rect().size
	var factor: float = maxf(view.x / design.x, view.y / design.y)
	$World.scale = Vector2.ONE * 2.0 * factor
	$World.position = (view - design * factor) / 2.0


func _request_next_customer() -> void:
	if CustomerManager.has_next():
		_show_prompt(TEXT_CUSTOMER_COMING)
		CustomerManager.next_customer()
	elif InventoryManager.is_full():
		_show_prompt(TEXT_SHELF_FULL_NO_SELLERS)
	else:
		_show_prompt(TEXT_NO_CUSTOMERS)


func _show_prompt(text: String) -> void:
	_day_prompt_text.text = text
	_day_prompt.visible = true


func _on_customer_ready(profile: CustomerProfile) -> void:
	_profile = profile
	_turn = 0
	_actor = CUSTOMER_SCENE.instantiate() as CustomerActor
	_customers.add_child(_actor)
	_actor.set_character(_screens.customer_appearance if profile.sprite == "customer_a" else profile.sprite)
	if _actor is IllustratedCustomer:
		(_actor as IllustratedCustomer).set_held_item(profile.item)
	_actor.arrived.connect(_on_customer_arrived)
	_actor.left.connect(_on_customer_left)
	_actor.enter(_spawn.position, _counter.position)


func _on_customer_arrived() -> void:
	_bubble.say(_profile.line(LINE_GREET))
	TradingManager.open_trade(_profile)


func _on_speech_started() -> void:
	if _actor != null:
		_actor.start_talking()


func _on_speech_completed() -> void:
	if _actor != null:
		_actor.stop_talking()


func _on_trade_opened(_negotiation: Negotiation) -> void:
	_day_prompt.visible = false
	$UI/SafeArea/ScreenMargin/Layout/ShelfStrip.hide()
	if _actor != null:
		_actor.start_trading()


func _on_trade_updated(negotiation: Negotiation, reaction: Negotiation.Reaction) -> void:
	_turn += 1
	if REACTION_LINE.has(reaction):
		_bubble.say(negotiation.profile.line(REACTION_LINE[reaction], _turn))


func _on_inspection_done(found_defect: bool) -> void:
	if found_defect and _profile != null:
		_toast.show_message(TEXT_DEFECT_FOUND % DataLoader.shared().defect_name(_profile.item.defect_id))
	else:
		_toast.show_message(TEXT_CLEAN)


func _on_action_refused(reason: String) -> void:
	_toast.show_message(String(REFUSAL_TEXT.get(reason, reason)))


func _on_trade_closed(negotiation: Negotiation, outcome: Negotiation.State) -> void:
	$UI/SafeArea/ScreenMargin/Layout/ShelfStrip.show()
	if outcome == Negotiation.State.DEAL and _actor is IllustratedCustomer:
		(_actor as IllustratedCustomer).clear_held_item()
	_show_prompt(TEXT_CUSTOMER_LEAVING)
	match outcome:
		Negotiation.State.DEAL:
			_bubble.say(negotiation.profile.line(LINE_DEAL))
		Negotiation.State.WALKED:
			_bubble.say(negotiation.profile.line(LINE_WALK))
		_:
			_bubble.clear()
	if _actor == null:
		_on_customer_left()
		return
	var happy: bool = outcome != Negotiation.State.WALKED
	var emote: bool = outcome != Negotiation.State.PASSED
	_actor.leave(happy, _exit.position, emote)


func _on_customer_left() -> void:
	if _actor != null:
		_actor.queue_free()
		_actor = null
	_profile = null
	_bubble.clear()
	_request_next_customer()


func _on_cash_changed(cash: int) -> void:
	_cash_chip.set_text(Money.format(cash))


func _refresh_shelf() -> void:
	# Freed at once so the strip never shows a stale card. Safe because this
	# runs from a manager signal, never from a card's own signal.
	for card: Node in _shelf_items.get_children():
		_shelf_items.remove_child(card)
		card.free()
	var shelf: Array[ItemInstance] = InventoryManager.items()
	for item: ItemInstance in shelf:
		var card: ItemCard = ITEM_CARD_SCENE.instantiate() as ItemCard
		_shelf_items.add_child(card)
		card.set_item(item)
	_shelf_count.text = TEXT_SHELF_COUNT % [shelf.size(), InventoryManager.capacity()]
