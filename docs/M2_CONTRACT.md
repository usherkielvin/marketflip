# MARKETFLIP: Milestone 2 Interface Contract

> Status: written by the planner on 2026-11-11 from the code on `main` at `b944fd6`. The interfaces in sections 2 to 10 are fixed for Milestone 2. Four game rules in section 13 are proposals and wait for the owner's approval.
> Nothing here has been compiled. If a signature cannot be written this way in Godot 4.7.2, the lead developer changes this file first, then the code.

## 1. What this file is for

Milestone 2 is built by several models at once. This file fixes every name that crosses between them: the game states, the manager methods and signals, the day summary, the save changes and who owns which file. A model that needs something not written here asks; it does not invent it.

In Milestone 2: a full day in both directions, repricing, closing the day, the summary, the menu, pause, quit and continue.

Not in Milestone 2, even where the code leaves room for it: reputation and shop level changes, mood, the four other archetypes (Milestone 3); demand drift, events, defect reveal at day end, living expense, debt (Milestone 4); story scenes, bills, chapters (Milestone 5).

## 2. Starting state

Milestone 2 keeps the v0.1 start from `data/prototype_v0_1.json`: ₱5,000, chapter 2, an empty shelf.

- Shop level is `balance.start.shop_level` (1) and does not change until Milestone 3.
- Customers per day is `shop.customers_base + shop.customers_per_level x shop level`, which is 4.
- The `session` block of `prototype_v0_1.json` is no longer read. Task 2.2 removes it, its validation in `DataLoader`, and `StoryManager.customers_per_session()`.
- `StoryManager.scripted_customer(day, index)` returns an empty Dictionary when that position has no scripted customer.

## 3. Game states

A new model holds the states and the transition table, so the rule is pure and has a type that scenes can name.

```gdscript
# scripts/models/game_state.gd
class_name GameState
extends RefCounted

enum Id { MENU, STORY, DAY_IDLE, DAY_OPEN, TRADING, DAY_SUMMARY, CHAPTER_FAILED }

static func can_go(from: Id, to: Id) -> bool
```

| From | Allowed next | Caused by |
|---|---|---|
| `MENU` | `DAY_IDLE` | `new_game()`, `continue_game()` |
| `DAY_IDLE` | `DAY_OPEN`, `MENU` | `open_day()`, or a continue into a day that was already open |
| `DAY_OPEN` | `TRADING`, `DAY_SUMMARY`, `MENU` | `trade_opened`; `close_day()` or the queue running out |
| `TRADING` | `DAY_OPEN`, `MENU` | `trade_closed` |
| `DAY_SUMMARY` | `DAY_IDLE`, `MENU` | `next_day()` |

`new_game()` and `continue_game()` can be called in any state: they return to `MENU` first, then move on.

`STORY` and `CHAPTER_FAILED` are in the enum and in `can_go` with the transitions from GAME_FLOW section 4, but nothing enters them before Milestone 5. `MENU` is reached from every other state by `quit_to_menu()` only. Any other transition is refused and changes nothing (GAM-1).

## 4. GameManager

Read-only for scenes: `state: GameState.Id`, `day: int`, `chapter: int`, `shop_level: int`, `customers_served_today: int`, `day_open: bool`.

```gdscript
signal state_changed(state: GameState.Id)
signal day_started(day: int)
signal day_ended(day: int, summary: Dictionary)

func new_game(new_run_seed: int = RngStreams.new_run_seed()) -> void
func continue_game() -> bool
func open_day() -> bool
func close_day() -> bool
func next_day() -> bool
func quit_to_menu() -> bool
func customers_today() -> int
func last_summary() -> Dictionary
```

| Method | Allowed in | What it does |
|---|---|---|
| `new_game` | Any state | Resets every manager, applies the starting state, ends in `DAY_IDLE` on day 1, saves |
| `continue_game` | Any state | Loads the save. Returns false and changes nothing when there is no usable save. Ends in `DAY_IDLE`. If the saved day was open, it rebuilds the queue without the customers already served, moves to `DAY_OPEN` and emits `day_started` |
| `open_day` | `DAY_IDLE` | Builds the day's queue, moves to `DAY_OPEN`, emits `day_started(day)`, saves. Does not reset `customers_served_today` |
| `close_day` | `DAY_OPEN`, `TRADING` | Ends an open trade as a pass (TRD-12), ends the queue, builds the summary, moves to `DAY_SUMMARY`, then advances the day (`day += 1`, `customers_served_today = 0`, `day_open = false`), saves, and emits `day_ended(ended_day, summary)` |
| `next_day` | `DAY_SUMMARY` | Moves to `DAY_IDLE`. The day number was already advanced by `close_day` |
| `quit_to_menu` | Any state except `MENU` | Abandons an open trade without counting that customer as served, ends the queue, saves, moves to `MENU` |
| `customers_today` | Any | The day's total, from the formula in section 2 |
| `last_summary` | Any | The summary of the last closed day in this session, or empty. Not saved |

The four methods that return `bool` return false and change nothing when called in a state that does not allow them.

What `GameManager` listens to:

- `TradingManager.trade_opened`: moves to `TRADING`.
- `TradingManager.trade_closed`: adds 1 to `customers_served_today`, records a deal's trade ID, moves from `TRADING` back to `DAY_OPEN`, saves. A customer who leaves without an offer (section 7) arrives here with no `trade_opened` before it, so the state simply stays `DAY_OPEN`.
- `CustomerManager.queue_empty`: calls `close_day()` when the state is `DAY_OPEN`.
- `NOTIFICATION_APPLICATION_PAUSED`: saves, unless the state is `MENU`.

`GameManager.launch()` stays through wave A as a shim (continue or new game, then `open_day()`) so the current hub keeps working. It is deleted when wave B's wiring is merged.

## 5. One day, as the hub scene sees it

1. `DAY_IDLE`: the day prompt shows **Open Shop**. The tap calls `GameManager.open_day()`.
2. On `day_started(day)` the hub calls `CustomerManager.next_customer()`.
3. On `customer_ready(profile)` the actor walks in. At the counter the hub shows the greeting and calls `TradingManager.open_trade(profile)`.
4. Either `trade_opened(n)` arrives and the trade dialog runs until `trade_closed(n, outcome)`, or `trade_closed(n, WALKED)` arrives at once with `n.no_offer` set and no dialog is shown.
5. When the actor has left, the hub calls `CustomerManager.next_customer()` again, but only if `GameManager.state` is `DAY_OPEN`.
6. When nobody is left, `next_customer()` emits `queue_empty` and `GameManager` closes the day by itself. The hub never calls `close_day()` for this. `day_ended` can be emitted before `next_customer()` returns.
7. On `day_ended(day, summary)` the hub shows the Daily Summary. **Next Day** calls `GameManager.next_day()`.
8. **Close Shop** calls `GameManager.close_day()` after a confirmation.

When a session starts or the state changes, the hub draws whatever `GameManager.state` says. It keeps no day state of its own.

A scene may call only these: the `GameManager` methods in section 4, `CustomerManager.next_customer()`, the five `TradingManager` actions (`open_trade`, `inspect`, `accept`, `counter`, `pass_trade`), `InventoryManager.set_asking_price()`, and read-only getters on any manager. A scene never calls `SaveManager.save_game()`.

## 6. CustomerManager

```gdscript
signal customer_ready(profile: CustomerProfile)   # unchanged
signal queue_empty()                              # unchanged

func begin_day(day: int, already_served: int, total: int, chapter: int, shop_level: int) -> void
func end_day() -> void
func has_next() -> bool
func customers_left() -> int
func next_customer() -> CustomerProfile
```

- `total` is the whole day's count. The queue holds `total - already_served` customers, starting at index `already_served`.
- `end_day()` empties the queue. `has_next()` is false until the next `begin_day`.
- `has_next()` is true exactly when `next_customer()` would produce a customer.
- `next_customer()` emits `customer_ready` and returns the profile, or emits `queue_empty` and returns null.

How customer `(day, index)` is made. Every roll comes from `RngStreams.for_customer(run_seed, day, index)`, in a fixed order:

1. If `StoryManager.scripted_customer(day, index)` is not empty, build that customer as today.
2. Otherwise the eligible archetypes are those with `min_chapter <= chapter` whose intent can come right now: a seller needs room on the shelf (CUS-3) and at least one item that passes the seller rule below; a buyer needs at least one item on the shelf (CUS-2).
3. If both intents are eligible, each is equally likely. Within the intent, the archetype is drawn by `weight`.
4. If no archetype is eligible, the queue is over for the day.

Seller: item and condition as in proposal B (section 13), then `ask = nice(apparent x ask_factor)`, `limit = min(ask, nice(apparent x limit_factor))`, patience, concession and the defect roll from the archetype's ranges. The item must pass `apparent <= max(cash x negotiation.seller_cash_multiple, negotiation.seller_min_apparent)`.

Buyer: one roll each for `want_factor`, `opening_factor`, patience and concession, and a budget of `roll(budget) x (1 + shop.buyer_budget_per_level_bonus x (shop_level - 1))` as an `int`. The item is chosen as in proposal C. For that item: `willing = nice(true_value x want_factor)`, `limit = min(willing, budget)`, `opening_price = nice(min(asking_price, limit) x opening_factor)`.

`CustomerProfile` gains one field: `willing: int` (buyers only).

The same `(run_seed, day, index)` with the same chapter, shop level, cash and shelf always gives the same customer (CUS-1). `CustomerManager` still saves nothing.

## 7. TradingManager and Negotiation

```gdscript
# Negotiation
const NO_OFFER_NONE: String = ""
const NO_OFFER_TOO_EXPENSIVE: String = "too_expensive"
const NO_OFFER_BROWSE: String = "browse"
var no_offer: String = NO_OFFER_NONE

# TradingManager
func abandon_trade() -> void
```

- **Leaving without an offer.** When a buyer's item costs more than `limit x negotiation.overpriced_factor` at the moment the trade is opened, `open_trade` does not open anything. It emits `trade_closed(n, Negotiation.State.WALKED)` once, with `n.no_offer` set, and `current()` stays null. No `trade_opened`, no cash or shelf change. The two values of `no_offer` are also the names of the line lists in `customer_types.json`.
- **Repricing during the walk-in.** The check above and the cap on counters use the item's asking price when the trade opens, not when the customer was generated. The opening offer is `min(profile.opening_price, asking_price)`.
- `abandon_trade()` drops the open negotiation. Nothing settles and no signal is emitted, so the customer is not counted as served and returns on continue.
- A sale records its cost: `FinanceManager.earn(deal_price, FinanceManager.TYPE_SALE, item.cost_paid)`.

Two defects in the current code that task 2.2 fixes as part of the above:

- `TradingManager.open_trade` emits `trade_opened` for a buyer who has already walked and keeps that negotiation as `current()`. No action can close it, so the game is stuck.
- `Negotiation.for_buyer` compares against a literal `1.5`. It must read `negotiation.overpriced_factor`.

## 8. InventoryManager

```gdscript
func set_asking_price(uid: String, price: int) -> bool
```

Returns false and changes nothing when the uid is not on the shelf or `price < 1` (INV-3). On a change it emits `inventory_changed` once. Setting the price it already has returns true and emits nothing. The new price is saved by the next autosave; repricing does not save by itself.

## 9. FinanceManager and the day summary

```gdscript
func set_day(day: int) -> void
func earn(amount: int, type: String, cost: int = 0) -> bool
func day_totals(day: int) -> Dictionary
```

- `GameManager` calls `set_day` whenever its day changes: new game, load, and the advance in `close_day`.
- Every ledger entry gains `"day": int`. A sale entry also carries `"cost": int`, the item's `cost_paid`.
- `day_totals(day)` adds up that day's ledger entries into the money keys below.

The summary passed to `day_ended` is a `Dictionary` with exactly these keys in Milestone 2. Every value is an `int`.

| Key | Meaning |
|---|---|
| `day` | The day that just ended |
| `customers_served` | Customers who came to the counter, whatever the outcome |
| `items_bought` | Purchases settled |
| `items_sold` | Sales settled |
| `revenue` | Total of the day's sales |
| `purchases` | Total paid to sellers, as a positive number |
| `inspection_fees` | Total inspection fees, as a positive number |
| `profit` | For each sale, sale price minus cost paid, added up (FIN-9) |
| `cash_start` | Cash when the day began |
| `cash_end` | Cash now |

`cash_end - cash_start = revenue - purchases - inspection_fees` always holds in Milestone 2. Later milestones add keys (living expense, debt, defects, bill status) and never rename or remove one.

Sample for screens built before the managers exist:

```gdscript
{ "day": 1, "customers_served": 4, "items_bought": 1, "items_sold": 1,
  "revenue": 2100, "purchases": 1450, "inspection_fees": 100, "profit": 650,
  "cash_start": 5000, "cash_end": 5550 }
```

## 10. Save format, version 2

- The header gains `day_open: bool`.
- Finance ledger entries gain `day`, and sale entries gain `cost`.
- `SaveManager.VERSION` becomes 2. A version 1 save is upgraded on load: `day_open = false`, every ledger entry gets the saved `day`, sale entries get `cost = 0`.
- The summary is not saved. A game closed while the summary is showing continues at the next day's Open Shop prompt.
- A negotiation in progress is still not saved (GAME_FLOW section 8).

## 11. Screens

Screens follow ARCHITECTURE section 3 and GAME_FLOW section 2: each is a scene file with one script. The menu, inventory list and settings stub that `scripts/ui/market_screens.gd` builds in code are converted to scenes when their task touches them, and that script is retired at the end of wave B. The owner can overrule this; the documents change first if so.

| Screen | Reads | Calls | Redraws on |
|---|---|---|---|
| Day prompt (panel slot) | `GameManager.state`, `CustomerManager.customers_left()` | `open_day()`; `close_day()` after a `ConfirmDialog` | `state_changed` |
| Inventory, `scenes/inventory.tscn` | `InventoryManager.items()`, `EconomyManager.estimated_value(item)` | `InventoryManager.set_asking_price(uid, price)` | `inventory_changed` |
| Daily Summary, `scenes/daily_summary.tscn` | The summary Dictionary | `next_day()` | `day_ended` |
| Main Menu, `scenes/main_menu.tscn` | `SaveManager.has_save()` | `new_game()` after a confirmation when a save exists; `continue_game()` | `state_changed` to `MENU` |
| Pause panel (modal layer) | `GameManager.state` | `quit_to_menu()`; `close_day()` after a confirmation, offered while the day is open | Opened by the pause button or Android back |

- Tabs are enabled only in `DAY_IDLE` and `DAY_OPEN`.
- Each inventory row shows name, condition, cost paid, estimated value, asking price, and the defect or verified badge. The price is edited with an `OfferStepper` and applied on a confirm tap. Its range is proposal D.
- The summary shows one `LedgerRow` per money key, then the counts, then **Next Day**.
- Continue is shown only when `SaveManager.has_save()` is true. If `continue_game()` still returns false, hide Continue and show a toast.
- A customer who leaves without an offer says the line named by `n.no_offer` and uses the same exit as a pass.
- Android back: the hub handles `NOTIFICATION_WM_GO_BACK_REQUEST`. It closes the top panel if one is open, otherwise opens the pause panel. In `MENU` it quits the app. The Escape key does the same on Windows. This needs `application/config/quit_on_go_back=false` in `project.godot`. Both names were checked against the installed 4.7.2 engine.
- Saving when the app goes to the background belongs to `GameManager`, not to a scene.

Components built in wave A stand alone. They do not call manager methods that do not exist yet; they expose signals that the hub connects in wave B:

| New file | Interface |
|---|---|
| `scenes/daily_summary.tscn` | `show_summary(summary: Dictionary)`, `next_day_requested()` |
| `scenes/ui/ledger_row.tscn` | `set_row(label: String, amount: int, kind: StringName)` |
| `scenes/ui/confirm_dialog.tscn` | `ask(text: String)`, `confirmed()`, `cancelled()` |
| `scenes/ui/price_editor.tscn` | `set_item(item: ItemInstance, min_price: int, max_price: int, step: int)`, `price_confirmed(uid: String, price: int)` |

## 12. Who writes what

One writer per file per wave. Each writing session uses its own worktree and branch.

**Wave A**

| Model | Branch | Files |
|---|---|---|
| Opus | `m2/day-loop` | `scripts/*.gd`, `scripts/models/**`, `project.godot`, `data/prototype_v0_1.json`, `data/balance.json`, the manager and model tests, `test/` fixtures. Also the smallest edit to `scripts/ui/garage_sale.gd` and the existing UI tests that keeps `tools/check.ps1` green (a new run must also open the day). No `.tscn` edits |
| Sonnet | `m2/summary-screen` | Only the four new scenes in section 11, their scripts in `scripts/ui/` and their tests. Nothing that exists today |
| Haiku | `m3/archetypes-data` | `data/customer_types.json` only. This branch is not merged during Milestone 2: the generator would start drawing archetypes whose rules arrive in task 3.2 |
| Codex Terra | `m2/review-m1` | New test files only. Tests go through `TradingManager`, `Negotiation`, `InventoryManager`, `FinanceManager` and `SaveManager`, not through `GameManager.launch()`, which is going away |

The prototype data already has the Bargain Hunter with its buy block and all eight line lists, so Milestone 2 needs no data work from Haiku.

**Wave B**, after `m2/day-loop` is merged

| Model | Branch | Files |
|---|---|---|
| Sonnet | `m2/screens` | Tasks 2.3, 2.4, 2.5 in that order, in one session: `scenes/garage_sale.tscn`, `scripts/ui/garage_sale.gd`, `scripts/ui/market_screens.gd`, `scenes/inventory.tscn`, `scenes/main_menu.tscn`, the pause panel, and the UI tests |
| Opus | `m2/day-loop-fixes`, then Milestone 3 | Answers gaps Sonnet finds in this contract. Deletes the `launch()` shim once `m2/screens` is merged |

**Wave C**: Codex Terra reviews Milestone 2 (task 2.6); the owner plays the checklist in TEST_PLAN section 4 in the editor and on the phone, then merges.

Tests each task must bring (IDs from TEST_PLAN):

| Task | Tests |
|---|---|
| 2.2 and manager work, Opus | GAM-1, GAM-4, GAM-5, CUS-1, CUS-2, CUS-3, INV-3, FIN-9, FIN-10, TRD-12, TRD-13, SAV-5, SAV-7 |
| 2.3 to 2.5, Sonnet | Component tests for each new scene; hub tests for open, close, summary, quit and continue |
| 2.6, Terra | Adversarial tests on day closing, double settlement across a quit, and save upgrade |

## 13. Proposals waiting for the owner

The documents do not decide these four rules. Everything else in this file can be built now; these touch only customer generation (A, B, C) and the price editor (D).

| # | Proposal | Why | Alternative |
|---|---|---|---|
| A | On day 1 the first customer is the scripted camera seller from `prototype_v0_1.json`. Every other customer is generated | Keeps the v0.1 scene and the demo script working, and gives a new game something to buy with an empty shelf | Generate every customer |
| B | A generated seller brings one `(item, condition)` pair drawn with equal chance from every pair that is shop stock (`belonging: false`), allowed at the shop level (`min_level`), and passes the seller rule in section 6. Rarity does not weight the draw yet | GAME_DESIGN gives no condition or rarity odds. Equal chance adds no new numbers; weights can come with tuning in Milestone 4 | Condition and rarity weights in `balance.json` now |
| C | A buyer looks for shelf items within reach (`asking_price <= limit x overpriced_factor`) and picks one of them with equal chance. If none is within reach, the buyer points at one shelf item and leaves without an offer: `too_expensive` when the buyer's budget covers what the item is worth to them (the price is the obstacle), `browse` when it does not (their budget is the obstacle) | GAME_DESIGN says the buyer "picks one shelf item" and separately mentions "no affordable item". This reading keeps trades frequent and makes each line tell the player something different | The buyer picks any shelf item at random and leaves if it is out of reach |
| D | The asking-price editor runs from one price step up to `shop.asking_price_max_factor x estimated value`, a new `balance.json` key with the value 2.5 | The stepper needs an upper bound. No buyer in GAME_DESIGN pays more than 1.5 x 1.5 = 2.25 times true value, so nothing above 2.5 can sell | No upper bound in data; a fixed large range in the editor |

When approved, each moves into DECISIONS.md and GAME_DESIGN.md in the same change, and CUS-8 (a buyer makes an offer whenever a shelf item is within reach) is added to TEST_PLAN.

## 14. Known gaps left for review

- An inspection fee is saved only by the next autosave. On Windows, closing the window right after an inspection keeps the knowledge and returns the fee. On Android the pause save normally covers it. Task 2.6 decides whether to save after an inspection.
- `open_trade` answers a refusal (`already_settled`, `item_not_on_shelf`) with `action_refused` and no closing signal. Neither can happen in the normal flow. Task 2.6 checks that claim.
- The customer appearance selector on the current menu is a development aid that no document mentions. The owner decides in wave B whether it stays.
