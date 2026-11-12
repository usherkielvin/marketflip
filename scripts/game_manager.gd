extends Node
## GameManager autoload: the game state (GameState), the day, the chapter,
## starting, resuming and quitting a run, the day summary and the autosave
## triggers (docs/M2_CONTRACT.md sections 3, 4 and 9). Reputation and shop
## level growth arrive in Milestone 3, story scenes and chapter failure in
## Milestone 5.

signal state_changed(state: GameState.Id)
signal day_started(day: int)
## `day` is the day that just ended; `summary` holds exactly the SUMMARY_* keys.
signal day_ended(day: int, summary: Dictionary)

const KEY_RUN_SEED: String = "run_seed"
const KEY_DAY: String = "day"
const KEY_CHAPTER: String = "chapter"
const KEY_SERVED: String = "customers_served_today"
const KEY_DAY_OPEN: String = "day_open"
const KEY_LAST_SETTLED: String = "last_settled_trade_id"
const FIRST_DAY: int = 1

## The day summary keys (M2_CONTRACT section 9). Every value is an int.
## Later milestones add keys and never rename or remove one.
const _FINANCE: GDScript = preload("res://scripts/finance_manager.gd")
const SUMMARY_DAY: String = "day"
const SUMMARY_CUSTOMERS_SERVED: String = "customers_served"
const SUMMARY_ITEMS_BOUGHT: String = "items_bought"
const SUMMARY_ITEMS_SOLD: String = "items_sold"
const SUMMARY_REVENUE: String = _FINANCE.TOTAL_REVENUE
const SUMMARY_PURCHASES: String = _FINANCE.TOTAL_PURCHASES
const SUMMARY_INSPECTION_FEES: String = _FINANCE.TOTAL_INSPECTIONS
const SUMMARY_PROFIT: String = _FINANCE.TOTAL_PROFIT
const SUMMARY_CASH_START: String = "cash_start"
const SUMMARY_CASH_END: String = "cash_end"

## Read-only for scenes.
var state: GameState.Id = GameState.Id.MENU
var run_seed: int = 0
var day: int = FIRST_DAY
var chapter: int = 1
var shop_level: int = 1
var customers_served_today: int = 0
## True from open_day() until the day is closed. Saved, so a continue
## returns to a day already under way.
var day_open: bool = false
var last_settled_trade_id: String = ""

## The summary of the last closed day in this session. Not saved.
var _last_summary: Dictionary = {}


func _ready() -> void:
	TradingManager.trade_opened.connect(_on_trade_opened)
	TradingManager.trade_closed.connect(_on_trade_closed)
	CustomerManager.queue_empty.connect(_on_queue_empty)


## Autosave when the app is paused or sent to the background.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and state != GameState.Id.MENU:
		SaveManager.save_game()


func reset(new_run_seed: int) -> void:
	state = GameState.Id.MENU
	run_seed = new_run_seed
	day = FIRST_DAY
	chapter = 1
	shop_level = int(DataLoader.shared().balance["start"]["shop_level"])
	customers_served_today = 0
	day_open = false
	last_settled_trade_id = ""
	_last_summary = {}


## Customers per day: customers_base plus customers_per_level for each shop level.
func customers_today() -> int:
	var shop: Dictionary = DataLoader.shared().balance["shop"]
	return int(shop["customers_base"]) + int(shop["customers_per_level"]) * shop_level


## The summary of the last day closed in this session, or empty.
func last_summary() -> Dictionary:
	return _last_summary.duplicate()


## Shim for the current hub scene (M2_CONTRACT section 4): resume the save or
## begin a new run, then open the day. Deleted once the wave B screens call
## the day methods themselves.
func launch() -> void:
	if not continue_game():
		new_game()
	if state == GameState.Id.DAY_IDLE:
		open_day()


## Any state. Resets every manager, applies the starting state and ends in
## DAY_IDLE on day 1, then saves.
func new_game(new_run_seed: int = RngStreams.new_run_seed()) -> void:
	_return_to_menu()
	reset(new_run_seed)
	CustomerManager.reset(new_run_seed)
	TradingManager.reset(new_run_seed)
	InventoryManager.reset(new_run_seed)
	EconomyManager.reset(new_run_seed)
	FinanceManager.reset(new_run_seed)
	StoryManager.reset(new_run_seed)
	chapter = StoryManager.starting_chapter()
	FinanceManager.start_with(StoryManager.starting_cash())
	FinanceManager.set_day(day)
	_go(GameState.Id.DAY_IDLE)
	SaveManager.save_game()


## Any state. Loads the save and ends in DAY_IDLE, or in DAY_OPEN with the
## served customers skipped when the saved day was open. Returns false and
## changes nothing when there is no usable save.
func continue_game() -> bool:
	if not SaveManager.has_save():
		return false
	_return_to_menu()
	if not SaveManager.load_game():
		return false
	state = GameState.Id.MENU
	shop_level = int(DataLoader.shared().balance["start"]["shop_level"])
	_last_summary = {}
	CustomerManager.reset(run_seed)
	FinanceManager.set_day(day)
	_go(GameState.Id.DAY_IDLE)
	if day_open:
		_start_queue()
		_go(GameState.Id.DAY_OPEN)
		day_started.emit(day)
	return true


## DAY_IDLE only. Builds the day's queue, moves to DAY_OPEN, saves and emits
## day_started.
func open_day() -> bool:
	if state != GameState.Id.DAY_IDLE:
		return false
	day_open = true
	_start_queue()
	_go(GameState.Id.DAY_OPEN)
	SaveManager.save_game()
	day_started.emit(day)
	return true


## DAY_OPEN or TRADING. An open trade ends as a pass (TRD-12). Ends the queue,
## builds the summary, moves to DAY_SUMMARY, advances the day, saves, then
## emits day_ended(ended_day, summary).
func close_day() -> bool:
	if state != GameState.Id.DAY_OPEN and state != GameState.Id.TRADING:
		return false
	if TradingManager.current() != null:
		TradingManager.pass_trade()
	CustomerManager.end_day()
	var ended_day: int = day
	var summary: Dictionary = _build_summary(ended_day)
	_go(GameState.Id.DAY_SUMMARY)
	day += 1
	customers_served_today = 0
	day_open = false
	FinanceManager.set_day(day)
	_last_summary = summary
	SaveManager.save_game()
	day_ended.emit(ended_day, summary.duplicate())
	return true


## DAY_SUMMARY only. The day number was already advanced by close_day().
func next_day() -> bool:
	if state != GameState.Id.DAY_SUMMARY:
		return false
	return _go(GameState.Id.DAY_IDLE)


## Any state but MENU. Abandons an open trade without counting its customer
## as served, ends the queue, saves and moves to MENU.
func quit_to_menu() -> bool:
	if state == GameState.Id.MENU:
		return false
	TradingManager.abandon_trade()
	CustomerManager.end_day()
	SaveManager.save_game()
	return _go(GameState.Id.MENU)


func to_dict() -> Dictionary:
	return {
		KEY_RUN_SEED: run_seed,
		KEY_DAY: day,
		KEY_CHAPTER: chapter,
		KEY_SERVED: customers_served_today,
		KEY_DAY_OPEN: day_open,
		KEY_LAST_SETTLED: last_settled_trade_id,
	}


func from_dict(data: Dictionary) -> void:
	run_seed = int(data.get(KEY_RUN_SEED, 0))
	day = maxi(FIRST_DAY, int(data.get(KEY_DAY, FIRST_DAY)))
	chapter = maxi(1, int(data.get(KEY_CHAPTER, 1)))
	customers_served_today = maxi(0, int(data.get(KEY_SERVED, 0)))
	day_open = data.get(KEY_DAY_OPEN) == true
	last_settled_trade_id = String(data.get(KEY_LAST_SETTLED, ""))


## Changes state when GameState allows it. Returns false, with nothing
## changed and no signal, otherwise.
func _go(to: GameState.Id) -> bool:
	if not GameState.can_go(state, to):
		return false
	state = to
	state_changed.emit(state)
	return true


## new_game() and continue_game() start from MENU whatever the state; an open
## trade is dropped without settling.
func _return_to_menu() -> void:
	if state == GameState.Id.MENU:
		return
	TradingManager.abandon_trade()
	CustomerManager.end_day()
	_go(GameState.Id.MENU)


func _start_queue() -> void:
	CustomerManager.begin_day(day, customers_served_today, customers_today(), chapter, shop_level)


func _build_summary(ended_day: int) -> Dictionary:
	var summary: Dictionary = FinanceManager.day_totals(ended_day)
	var bought: int = 0
	var sold: int = 0
	var net: int = 0
	for entry: Dictionary in FinanceManager.ledger():
		if int(entry[FinanceManager.KEY_DAY]) != ended_day:
			continue
		net += int(entry[FinanceManager.KEY_AMOUNT])
		match String(entry[FinanceManager.KEY_TYPE]):
			FinanceManager.TYPE_PURCHASE:
				bought += 1
			FinanceManager.TYPE_SALE:
				sold += 1
	summary[SUMMARY_DAY] = ended_day
	summary[SUMMARY_CUSTOMERS_SERVED] = customers_served_today
	summary[SUMMARY_ITEMS_BOUGHT] = bought
	summary[SUMMARY_ITEMS_SOLD] = sold
	summary[SUMMARY_CASH_END] = FinanceManager.cash()
	summary[SUMMARY_CASH_START] = FinanceManager.cash() - net
	return summary


func _on_trade_opened(_negotiation: Negotiation) -> void:
	if state == GameState.Id.DAY_OPEN:
		_go(GameState.Id.TRADING)


## A served customer never returns, so the count is saved whatever the outcome.
func _on_trade_closed(negotiation: Negotiation, outcome: Negotiation.State) -> void:
	customers_served_today += 1
	if outcome == Negotiation.State.DEAL:
		last_settled_trade_id = negotiation.trade_id
	if state == GameState.Id.TRADING:
		_go(GameState.Id.DAY_OPEN)
	SaveManager.save_game()


func _on_queue_empty() -> void:
	if state == GameState.Id.DAY_OPEN:
		close_day()
