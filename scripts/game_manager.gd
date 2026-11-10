extends Node
## GameManager autoload. Milestone 1 holds the v0.1 session: start a new run
## or resume the saved one on launch, and save after every closed trade.
## The state machine, the day queue and reputation arrive in Milestones 2 and 3.

const KEY_RUN_SEED: String = "run_seed"
const KEY_DAY: String = "day"
const KEY_CHAPTER: String = "chapter"
const KEY_SERVED: String = "customers_served_today"
const KEY_LAST_SETTLED: String = "last_settled_trade_id"
const FIRST_DAY: int = 1

var run_seed: int = 0
var day: int = FIRST_DAY
var chapter: int = 1
var customers_served_today: int = 0
var last_settled_trade_id: String = ""


func _ready() -> void:
	TradingManager.trade_closed.connect(_on_trade_closed)


func reset(new_run_seed: int) -> void:
	run_seed = new_run_seed
	day = FIRST_DAY
	chapter = 1
	customers_served_today = 0
	last_settled_trade_id = ""


## Called once when the game starts: resume the save, or begin a new run.
func launch() -> void:
	if not continue_game():
		new_game()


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
	_begin_session()


## Returns false when there is no usable save.
func continue_game() -> bool:
	if not SaveManager.load_game():
		return false
	_begin_session()
	return true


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


func _begin_session() -> void:
	CustomerManager.reset(run_seed)
	CustomerManager.begin_day(day, customers_served_today, StoryManager.customers_per_session())


## A served customer never returns, so the count is saved whatever the outcome.
func _on_trade_closed(negotiation: Negotiation, outcome: Negotiation.State) -> void:
	customers_served_today += 1
	if outcome == Negotiation.State.DEAL:
		last_settled_trade_id = negotiation.trade_id
	SaveManager.save_game()
