extends Node
## GameManager autoload: the game state machine of docs/GAME_FLOW.md
## section 4, the day, the chapter, starting and resuming a run, and the
## autosave triggers (docs/ARCHITECTURE.md section 9). Reputation and shop
## level growth arrive in Milestone 3, story scenes and chapter failure in
## Milestone 5.

signal state_changed(state: State)
signal day_started(day: int)
## `day` is the day that just closed; `summary` holds the SUMMARY_* keys.
signal day_ended(day: int, summary: Dictionary)

enum State { MENU, STORY, DAY_IDLE, DAY_OPEN, TRADING, DAY_SUMMARY, CHAPTER_FAILED }

## docs/GAME_FLOW.md section 4: the only transitions change_state() accepts.
## Returning to MENU is not a transition: new_game(), continue_game() and
## quit_to_menu() start from it.
const TRANSITIONS: Dictionary = {
	State.MENU: [State.STORY, State.DAY_IDLE],
	State.STORY: [State.DAY_IDLE],
	State.DAY_IDLE: [State.DAY_OPEN],
	State.DAY_OPEN: [State.TRADING, State.DAY_SUMMARY],
	State.TRADING: [State.DAY_OPEN],
	State.DAY_SUMMARY: [State.DAY_IDLE, State.STORY, State.CHAPTER_FAILED],
	State.CHAPTER_FAILED: [State.DAY_IDLE],
}

const KEY_RUN_SEED: String = "run_seed"
const KEY_DAY: String = "day"
const KEY_CHAPTER: String = "chapter"
const KEY_SERVED: String = "customers_served_today"
const KEY_LAST_SETTLED: String = "last_settled_trade_id"
const FIRST_DAY: int = 1

## Keys of the daily summary. Bills, debt, the living expense and defects
## found join them in Milestones 4 and 5.
const _FINANCE: GDScript = preload("res://scripts/finance_manager.gd")
const SUMMARY_DAY: String = "day"
const SUMMARY_REVENUE: String = _FINANCE.TOTAL_REVENUE
const SUMMARY_PURCHASES: String = _FINANCE.TOTAL_PURCHASES
const SUMMARY_INSPECTIONS: String = _FINANCE.TOTAL_INSPECTIONS
const SUMMARY_PROFIT: String = _FINANCE.TOTAL_PROFIT

var state: State = State.MENU
var run_seed: int = 0
var day: int = FIRST_DAY
var chapter: int = 1
var customers_served_today: int = 0
var last_settled_trade_id: String = ""
## The summary of the most recently closed day, for a screen that opens late.
var last_summary: Dictionary = {}
## v0.1 compatibility: while true, new_game() and continue_game() open the
## day themselves, because the garage scene has no Open Shop button yet.
## The task 2.4 scene sets it to false and calls open_day() from its button.
var opens_day_on_start: bool = true


func _ready() -> void:
	TradingManager.trade_opened.connect(_on_trade_opened)
	TradingManager.trade_closed.connect(_on_trade_closed)


## Autosave when the app is paused (sent to the background on Android) or closed.
func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST:
			if state != State.MENU:
				SaveManager.save_game()


func reset(new_run_seed: int) -> void:
	state = State.MENU
	run_seed = new_run_seed
	day = FIRST_DAY
	chapter = 1
	customers_served_today = 0
	last_settled_trade_id = ""
	last_summary = {}


## True when GAME_FLOW section 4 lists the move from one state to the other.
func is_allowed(from: State, to: State) -> bool:
	return (TRANSITIONS.get(from, []) as Array).has(to)


## Moves to another state if the table allows it. Returns false, with
## nothing changed and no signal, otherwise. Play moves through open_day(),
## close_day() and next_day(); the STORY and CHAPTER_FAILED states are
## entered this way until Milestone 5 adds their own methods.
func change_state(to: State) -> bool:
	if not is_allowed(state, to):
		return false
	state = to
	state_changed.emit(state)
	return true


## Customers per day (GAME_DESIGN section 2): customers_base plus
## customers_per_level for each shop level.
func customers_today() -> int:
	var shop: Dictionary = DataLoader.shared().balance["shop"]
	return int(shop["customers_base"]) + int(shop["customers_per_level"]) * shop_level()


## The shop level. Fixed at its starting value until reputation arrives in
## Milestone 3 (task 3.3).
func shop_level() -> int:
	return int(DataLoader.shared().balance["start"]["shop_level"])


## v0.1 entry point, kept for the current garage scene: resume the save or
## begin a new run, then open the day.
func launch() -> void:
	if not continue_game():
		new_game()
	if state == State.DAY_IDLE:
		open_day()


## Starts a new run at DAY_IDLE on day 1 (DAY_OPEN while opens_day_on_start).
## The intro story scene arrives in Milestone 5.
func new_game(new_run_seed: int = RngStreams.new_run_seed()) -> void:
	reset(new_run_seed)
	CustomerManager.reset(new_run_seed)
	TradingManager.reset(new_run_seed)
	InventoryManager.reset(new_run_seed)
	EconomyManager.reset(new_run_seed)
	FinanceManager.reset(new_run_seed)
	StoryManager.reset(new_run_seed)
	chapter = StoryManager.starting_chapter()
	FinanceManager.start_with(StoryManager.starting_cash())
	_enter_day()


## Resumes the save at its day. A day with customers already served resumes
## with the shop open; otherwise at DAY_IDLE (DAY_OPEN while
## opens_day_on_start). Returns false when there is no usable save.
func continue_game() -> bool:
	if not SaveManager.load_game():
		return false
	state = State.MENU
	last_summary = {}
	_enter_day()
	return true


## Saves and returns to the menu. An open negotiation is not saved and its
## customer is not counted as served: they come back on Continue.
func quit_to_menu() -> void:
	if state == State.MENU:
		return
	SaveManager.save_game()
	state = State.MENU
	state_changed.emit(state)


## Opens the shop: today's customers start coming. Only from DAY_IDLE.
func open_day() -> bool:
	if not change_state(State.DAY_OPEN):
		return false
	CustomerManager.begin_day(run_seed, day, customers_served_today, customers_today(), chapter, shop_level())
	day_started.emit(day)
	return true


## Closes the shop, by choice or after the last customer. Only from DAY_OPEN
## or TRADING. A trade still open ends as a pass (TRD-12). Following the
## end-of-day order of GAME_DESIGN section 9 as far as it exists today: build
## the summary, advance the day, autosave. Then DAY_SUMMARY and day_ended.
func close_day() -> bool:
	if state != State.DAY_OPEN and state != State.TRADING:
		return false
	if TradingManager.current() != null:
		TradingManager.pass_trade()
	if state == State.TRADING:
		change_state(State.DAY_OPEN)
	CustomerManager.end_day()
	var closed_day: int = day
	last_summary = _build_summary(closed_day)
	day += 1
	customers_served_today = 0
	FinanceManager.set_day(day)
	SaveManager.save_game()
	change_state(State.DAY_SUMMARY)
	day_ended.emit(closed_day, last_summary)
	return true


## Leaves the summary for the new day, at DAY_IDLE. Only from DAY_SUMMARY.
func next_day() -> bool:
	if state != State.DAY_SUMMARY:
		return false
	return change_state(State.DAY_IDLE)


func to_dict() -> Dictionary:
	return {
		KEY_RUN_SEED: run_seed,
		KEY_DAY: day,
		KEY_CHAPTER: chapter,
		KEY_SERVED: customers_served_today,
		KEY_LAST_SETTLED: last_settled_trade_id,
	}


func from_dict(data: Dictionary) -> void:
	run_seed = int(data.get(KEY_RUN_SEED, 0))
	day = maxi(FIRST_DAY, int(data.get(KEY_DAY, FIRST_DAY)))
	chapter = maxi(1, int(data.get(KEY_CHAPTER, 1)))
	customers_served_today = maxi(0, int(data.get(KEY_SERVED, 0)))
	last_settled_trade_id = String(data.get(KEY_LAST_SETTLED, ""))


## From MENU into the current day: DAY_IDLE, then DAY_OPEN when the day is
## already under way or the scene cannot open it yet.
func _enter_day() -> void:
	FinanceManager.set_day(day)
	change_state(State.DAY_IDLE)
	if customers_served_today > 0 or opens_day_on_start:
		open_day()


func _build_summary(closed_day: int) -> Dictionary:
	var summary: Dictionary = FinanceManager.day_totals(closed_day)
	summary[SUMMARY_DAY] = closed_day
	return summary


func _on_trade_opened(_negotiation: Negotiation) -> void:
	if state == State.DAY_OPEN:
		change_state(State.TRADING)


## A served customer never returns, so the count is saved whatever the outcome.
func _on_trade_closed(negotiation: Negotiation, outcome: Negotiation.State) -> void:
	customers_served_today += 1
	if outcome == Negotiation.State.DEAL:
		last_settled_trade_id = negotiation.trade_id
	if state == State.TRADING:
		change_state(State.DAY_OPEN)
	SaveManager.save_game()
