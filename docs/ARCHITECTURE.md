# MARKETFLIP: Architecture

> Status: approved plan (2026-11-10). Nothing here is implemented yet. Godot 4.7.2 is installed at `D:\Godot_v4.7.2-stable_win64_console.exe` (D14), but no engine-specific detail in this document (setting names, command-line flags, the Android export) has been run against it. Milestone 0 confirms them.

## 1. Tech stack

| Component | Choice |
|---|---|
| Engine | Godot 4.7.2, Compatibility renderer |
| Language | GDScript with static typing everywhere |
| Characters | AnimatedSprite2D with sprite sheets |
| Scene backdrop | Layered Sprite2D. TileMapLayer is not needed for a fixed side-view stall (P1) |
| UI | Control nodes, one shared Theme resource |
| Customer behavior | Small enum state machines |
| Simulation | Plain GDScript, seeded random streams |
| Data | JSON files in `data/` |
| Saves | JSON in `user://` |
| Audio | AudioStreamPlayer, one music bus and one sound bus |
| Art | Aseprite, exported as sprite sheets |
| Tests | GUT, development only, excluded from the Android export (P3) |
| Version control | Git, GitHub remote when the owner creates one |

Dependencies are limited to GUT. No other plugins, no event-bus library, no dialogue plugin, no state-machine addon.

## 2. Layering rule

```
Scenes and UI scripts   display state, play animation, forward input
        │ call methods on, and connect to signals of
        ▼
Managers (autoloads)    own game state, enforce rules, emit signals
        │ use
        ▼
Models (RefCounted)     data classes and pure rule code, no nodes
        │ read
        ▼
Data (JSON)             items, customer types, events, balance, story
```

- Nothing below a line knows about anything above it. Managers never reference a scene or a UI node. Models never reference a manager.
- The whole game can run headless: tests drive managers directly and never need a scene.
- Scenes never change state by themselves. They call a manager method and redraw when a signal arrives.

## 3. Folder and file structure

```
marketflip/
├── project.godot
├── CLAUDE.md, AGENTS.md, README.md
├── scenes/
│   ├── main_menu.tscn
│   ├── story_scene.tscn
│   ├── garage_sale.tscn
│   ├── customer.tscn
│   ├── trade_dialog.tscn
│   ├── inventory.tscn
│   ├── trends.tscn
│   ├── supplies.tscn
│   ├── goals.tscn
│   ├── daily_summary.tscn
│   └── ui/                      reusable components (see DESIGN_SYSTEM.md)
├── scripts/
│   ├── game_manager.gd          autoloads, one per system
│   ├── customer_manager.gd
│   ├── trading_manager.gd
│   ├── inventory_manager.gd
│   ├── economy_manager.gd
│   ├── finance_manager.gd
│   ├── story_manager.gd
│   ├── save_manager.gd
│   ├── models/                  pure typed classes
│   │   ├── money.gd
│   │   ├── item_def.gd
│   │   ├── item_instance.gd
│   │   ├── customer_profile.gd
│   │   ├── negotiation.gd
│   │   ├── market_event.gd
│   │   ├── data_loader.gd
│   │   └── rng_streams.gd
│   ├── actors/
│   │   ├── customer_actor.gd
│   │   └── shopkeeper.gd
│   └── ui/                      one script per scene or component
├── data/
│   ├── items.json               item definitions and defect definitions
│   ├── customer_types.json      archetypes and their dialogue lines
│   ├── market_events.json
│   ├── balance.json             every tuning constant
│   ├── prototype_v0_1.json      the v0.1 starting state (Milestone 1 only)
│   └── story.json               chapters, bills, dialogue, tutorial steps
├── assets/
│   ├── characters/  items/  environments/  ui/  audio/
├── test/
│   ├── unit/                    one test file per model and manager
│   └── sim/                     economy balance simulation
├── tools/
│   └── check.ps1                import the project, then run all tests
├── android/                     export notes; keystores are never committed
└── docs/
```

This keeps the owner's layout and adds four things: `story_manager.gd`, subfolders under `scripts/`, the `balance.json` and `story.json` data files, and scenes for the Trends, Supplies, Goals and story screens (P4).

## 4. Managers

All eight are autoloads. Each has `reset(run_seed: int) -> void`, `to_dict() -> Dictionary` and `from_dict(data: Dictionary) -> void`.

| Manager | Owns | Key methods | Signals |
|---|---|---|---|
| `GameManager` | State machine, day, chapter, REP, shop level | `new_game()`, `continue_game()`, `open_day()`, `close_day()`, `next_day()`, `quit_to_menu()`, `change_state(state)` | `state_changed(state)`, `day_started(day)`, `day_ended(day, summary)`, `reputation_changed(rep, level)` |
| `CustomerManager` | Today's queue, archetype data | `begin_day(...)`, `end_day()`, `has_next()`, `next_customer() -> CustomerProfile`, `customers_left() -> int` | `customer_ready(profile)`, `queue_empty()` |
| `TradingManager` | The one open negotiation | `open_trade(profile)`, `inspect()`, `accept()`, `counter(price)`, `pass_trade()` | `trade_opened(n)`, `trade_updated(n, reaction)`, `trade_closed(n, outcome)`, `inspection_done(found_defect)`, `action_refused(reason)` |
| `InventoryManager` | Shelf items, capacity | `add(item) -> bool`, `remove(uid)`, `set_asking_price(uid, price)`, `items()`, `is_full()` | `inventory_changed()` |
| `EconomyManager` | Demand per category, events, history | `demand(category)`, `trend(category)`, `apparent_value(item)`, `true_value(item)`, `advance_day()` | `market_updated()`, `event_announced(event)`, `event_started(event)`, `event_ended(event)` |
| `FinanceManager` | Cash, debt, bills, ledger | `can_afford(amount)`, `spend(amount, type) -> bool`, `earn(amount, type)`, `record_sale(price, cost_paid) -> bool`, `day_totals(day)`, `pay_bill(id) -> bool`, `end_of_day()` | `cash_changed(cash)`, `bill_paid(bill)`, `bill_overdue(bill)` |
| `StoryManager` | Chapter script, flags, goals | `start_chapter(n)`, `scripted_customer(day, index)`, `current_goal()` | `story_requested(scene_id)`, `goal_updated(goal)`, `chapter_completed(chapter)` |
| `SaveManager` | Reading and writing files | `has_save()`, `save_game()`, `load_game() -> bool`, `save_checkpoint(chapter)`, `load_checkpoint(chapter)`, `delete_save()` | `saved()`, `load_failed(reason)` |

Allowed calls between managers (a manager may only call those to its right):

`GameManager` → all. `TradingManager` → `InventoryManager`, `FinanceManager`, `EconomyManager`. `CustomerManager` → `InventoryManager`, `FinanceManager`, `EconomyManager`, `StoryManager` (read only). `SaveManager` → all, but only through `to_dict` and `from_dict`. The rest call no one.

## 5. Models

| Class | Role |
|---|---|
| `Money` | `format(pesos: int) -> String` giving `₱12,000`, and `nice(value: float) -> int` rounding |
| `ItemDef` | One row of `items.json` |
| `ItemInstance` | `uid`, `def`, `condition`, `defect_id`, `defect_known`, `inspected`, `cost_paid`, `asking_price`, `day_acquired` |
| `CustomerProfile` | Archetype ID, intent, item, opening price, hidden limit, patience, concession, budget, sprite, lines, `trade_id` |
| `Negotiation` | The rules in GAME_DESIGN section 6. Holds `price`, `patience`, `state` (`OPEN`, `DEAL`, `WALKED`, `PASSED`). Methods `accept()`, `counter(p) -> Reaction`, `pass_trade()`, `apply_inspection(true_value)`. Does nothing once the state is not `OPEN`. A buyer who makes no offer starts as `WALKED` with `last_reaction` `TOO_EXPENSIVE` or `BROWSE`; `TradingManager` then emits `trade_closed` without `trade_opened` |
| `MarketEvent` | One row of `market_events.json` |
| `DataLoader` | Reads and validates every JSON file. A missing key, wrong type or out-of-range value is a load error with the file and field named |
| `RngStreams` | `for_customer(run_seed, day, index)` and `for_market(run_seed, day)` return seeded generators |

## 6. Determinism

No random state is saved. Every random result is regenerated from `(run_seed, day, index, stream)`. This makes tests repeatable, makes a resumed day identical to the interrupted one, and removes the incentive to reload for a better customer.

## 7. Scene and node trees

### `garage_sale.tscn`

```
GarageSale (Node2D)                     garage_sale.gd
├── World (Node2D)                      scaled 2x, anchored to the top of the screen
│   ├── Background (Sprite2D)           painted taller than the screen for tall phones
│   ├── Stall (Sprite2D)
│   ├── Shopkeeper (AnimatedSprite2D)   shopkeeper.gd
│   ├── Lane (Node2D)
│   │   ├── SpawnPoint (Marker2D)
│   │   ├── CounterPoint (Marker2D)
│   │   └── ExitPoint (Marker2D)
│   ├── Customers (Node2D)              customer.tscn instances, at most 1 in the prototype
│   └── Foreground (Sprite2D)           plants and props drawn in front
├── Music (AudioStreamPlayer)
└── UI (CanvasLayer)
    ├── SafeArea (MarginContainer)      margins set from the display safe area
    │   └── Layout (VBoxContainer)
    │       ├── TopBar                  logo, DayChip, CashChip, pause button
    │       ├── ShopLevelBar
    │       ├── SceneArea (Control)     expands; holds the SpeechBubble
    │       ├── PanelSlot (Control)     DayPrompt or TradeDialog
    │       ├── ShelfStrip              ItemCard list
    │       └── TabBar
    ├── ScreenLayer (Control)           Inventory, Trends, Supplies, Goals, DailySummary
    └── ModalLayer (Control)            DialogueBox, ConfirmDialog, Toast, PausePanel
```

### `customer.tscn`

```
Customer (Node2D)                       customer_actor.gd, states from GAME_FLOW section 5
├── Sprite (AnimatedSprite2D)           walk, idle, talk, happy, annoyed
└── MoodIcon (Sprite2D)
```

### `trade_dialog.tscn`

```
TradeDialog (PanelContainer)            trade_dialog.gd
└── VBox
    ├── Header (Label)                  "Trade Offer"
    ├── ItemRow                         ItemIcon, name, description, InspectButton, TrendBadge
    ├── PriceRow                        CustomerPrice | OfferStepper | EstimatedValue
    └── ActionRow                       AcceptButton, CounterButton, PassButton
```

The other screens are a header, a scrolling list of rows and a close button; their trees are left to the implementer within the component set in DESIGN_SYSTEM.md.

### One trade, end to end

1. `garage_sale.gd` hears `customer_ready(profile)`, instances `customer.tscn` and starts the walk-in.
2. The actor reaches the counter. `garage_sale.gd` calls `TradingManager.open_trade(profile)`.
3. `trade_dialog.gd` hears `trade_opened` and fills itself in. Button taps call `inspect()`, `accept()`, `counter(price)` or `pass_trade()`.
4. On a deal, `TradingManager` moves cash through `FinanceManager`, moves the item through `InventoryManager`, records the trade ID as settled, and emits `trade_closed`. `GameManager` hears it, updates REP and calls `SaveManager.save_game()`.
5. `garage_sale.gd` hears `trade_closed`, plays the leave animation, frees the actor and asks `CustomerManager` for the next customer.

## 8. Data formats

Each file has one top-level key that holds its list or table. Ranges are two-element arrays `[min, max]`; `DataLoader` rejects `[max, min]`.

```json
// items.json
{ "defects": { "sticky_shutter": { "name": "Sticky shutter", "value_mult": 0.60 } },
  "items": [ { "id": "film_camera", "name": "Used Film Camera", "category": "electronics",
               "base_value": 2200, "rarity": "common", "min_level": 1, "belonging": false,
               "icon": "res://assets/items/film_camera.png",
               "description": "A working film camera with minor wear.",
               "defects": ["sticky_shutter", "lens_fungus"] } ] }
```

- `category` is one of `electronics`, `appliances`, `books_media`, `home_goods`, `collectibles`.
- `belonging` is `true` for the Chapter 1 starting belongings and `false` for shop stock.
- `rarity` is `common`, `uncommon` or `rare`.

```json
// customer_types.json  { "customer_types": [ ... ] }
{ "id": "desperate_seller", "name": "Desperate Seller", "intent": "sell", "weight": 3, "min_chapter": 2,
  "sell": { "ask_factor": [0.75, 0.90], "limit_factor": [0.45, 0.60], "defect_chance": 0.25 },
  "patience": [2, 3], "concession": [0.45, 0.65], "sprite": "customer_a",
  "lines": { "greet": ["..."], "insulted": ["..."], "far": ["..."], "close": ["..."],
             "deal": ["..."], "walk": ["..."] } }

{ "id": "bargain_hunter", "name": "Bargain Hunter", "intent": "buy", "weight": 3, "min_chapter": 1,
  "buy": { "want_factor": [0.85, 1.00], "opening_factor": [0.70, 0.85], "budget": [200, 3000] },
  "patience": [3, 4], "concession": [0.20, 0.35], "sprite": "customer_b",
  "lines": { "greet": ["..."], "insulted": ["..."], "far": ["..."], "close": ["..."],
             "deal": ["..."], "walk": ["..."], "too_expensive": ["..."], "browse": ["..."] } }
```

- `intent` is `sell` (block `sell`) or `buy` (block `buy`). Only the block for the intent is present.
- Sellers use `greet`, `insulted`, `far`, `close`, `deal`, `walk`. Buyers also use `too_expensive` (asking price above the limit times 1.5) and `browse` (no affordable item).
- `weight` is the archetype's relative chance when customers are drawn. The value 3 on both prototype archetypes is a placeholder, to be set when customer generation is built and tuned in Milestone 4.

```json
// market_events.json  { "events": [ ... ] }
{ "id": "brownout_season", "title": "Brownout season", "text": "Everyone wants a fan.",
  "category": "appliances", "multiplier": 1.30, "duration_days": 3, "weight": 2, "min_day": 3 }
```

```json
// balance.json  (grouped tables; every key is a tuning value, never a rule)
{ "start": { "cash": 500, "shop_level": 1, "reputation": 0 },
  "shop": { "level_2_rep": 200, "level_3_rep": 600, "prototype_max_level": 3, "shelf_capacity": 8,
            "customers_base": 3, "customers_per_level": 1, "buyer_budget_per_level_bonus": 0.25 },
  "reputation": { "per_deal": 10, "happy_bonus": 5, "insult_walkaway": -5, "overdue_penalty": -20 },
  "negotiation": { "insult_ratio": 0.60, "close_ratio": 0.85, "insult_patience_loss": 2,
                   "far_patience_loss": 1, "close_patience_loss": 1, "insult_concession_factor": 0.5, "offer_start_share": 0.80,
                   "overpriced_factor": 1.5, "happy_patience_share": 0.5,
                   "seller_cash_multiple": 1.5, "seller_min_apparent": 300 },
  "valuation": { "condition_multiplier": { "poor": 0.45, "fair": 0.70, "good": 0.90, "mint": 1.10 },
                 "nice_low_limit": 200, "nice_mid_limit": 1000,
                 "nice_step_below_low": 5, "nice_step_below_mid": 10, "nice_step_from_mid": 50 },
  "inspection": { "min_fee": 20, "fee_share_of_apparent": 0.05 },
  "market": { "demand_start": 1.00, "demand_min": 0.70, "demand_max": 1.40, "daily_drift": 0.05,
              "pull_to_one": 0.10, "event_chance_per_day": 0.25, "max_active_events": 1,
              "rumor_lead_days": 1, "trend_window_days": 3, "trend_high": 0.10, "trend_low": -0.10 },
  "finance": { "living_expense": 100, "grace_days": 2, "safety_net_cash_below": 50,
               "safety_net_gift": 1000, "safety_net_uses_per_chapter": 1 },
  "supplies": { "cleaning_kit_price": 80 } }
```

Treatment bill amounts and due days are not in `balance.json`. They live in `story.json` with the chapters.

```json
// prototype_v0_1.json  (the v0.1 starting state from ROADMAP Milestone 1)
{ "start": { "cash": 5000, "chapter": 2 },
  "session": { "customers_per_launch": 1 },
  "customer": { "archetype": "desperate_seller", "item": "film_camera", "condition": "good", "ask": 1800 } }
```

The v0.1 build reads its start from this file through `StoryManager`. The scripted customer's item, condition and ask are fixed here; the hidden limit, patience, concession and defect are rolled from the archetype's ranges with the seeded customer stream. From Milestone 2 the scripted customer is the first customer of day 1 only and everyone after is generated; `session.customers_per_launch` is no longer read, since the day queue holds `customers_base + customers_per_level x shop level` customers. The file is replaced by `story.json` in Milestone 5.

JSON numbers load as floats in Godot. `DataLoader` and `from_dict` convert every money, day and count value to `int` explicitly.

## 9. Save system

- `user://save.json`, one slot (P10). Settings are separate in `user://settings.json`.
- Contents: `version`, `run_seed`, `day`, `chapter`, `customers_served_today`, `last_settled_trade_id`, then one block per manager from `to_dict()`.
- The customers block holds only the customer last sent out and the player's cash when they arrived (`arrival`), so the seller affordability rule gives the same customer after a reload even if an inspection fee was paid during the trade. Ledger entries carry the `day` they were booked on, and sales carry their `profit`; entries from older saves without a day count as day 0.
- Writing: write `save.tmp`, then replace `save.json`, keeping the previous file as `save.bak`. A crash mid-write cannot destroy the save.
- Loading: if `save.json` fails to parse or validate, try `save.bak`. If both fail, report no save.
- `version` starts at 1. A newer unknown version is refused. Older versions are upgraded by small migration functions as the format changes.
- Checkpoints: a copy of the save at the start of each chapter, `user://checkpoint_ch1.json` and so on.
- Triggers: after each closed trade (settled or not, so a served customer never returns), at day end, on app pause or close, on quitting to the menu.

## 10. Coding standards

- Every variable, parameter and return value is typed. The project setting that reports untyped declarations is raised to an error.
- `class_name` on every model. Signals are declared with typed parameters.
- No tuning number in code. Read it from `balance.json`.
- All money is `int`. All display goes through `Money.format`.
- No `get_node` across scene boundaries. Scenes expose methods and signals.
- No physics bodies, no 3D nodes, no network classes.

## 11. Android strategy

| Area | Plan |
|---|---|
| Display | Design size 720x1280, portrait locked, stretch mode `canvas_items`, aspect `expand`. UI anchors to top and bottom, the scene area absorbs extra height. 9:16 is the target (D15); taller phones up to 9:21 must still lay out correctly |
| Safe areas | Top bar margin taken from the display safe area so notches and punch-holes never cover it |
| Pixel art | Nearest filtering, no mipmaps, lossless import. World art drawn on a 360x640 grid and shown at 2x (P12). On screens whose width is not a multiple of 360, pixels are slightly uneven; accepted |
| Performance | 60 FPS target. One background, one stall, at most a few animated sprites, no lights, no shaders beyond defaults, movement by tween. A low-end test phone must hold 60 FPS, with 30 as the documented floor |
| Memory and size | Sprite sheets, compressed OGG music, short WAV effects. Target install size under 60 MB |
| Input | Touch only. Targets at least 88 design pixels tall. Android back opens the pause panel |
| Lifecycle | Autosave when the app is paused or backgrounded. Resume lands in the same state |
| Builds | Debug APK for testing on a phone from Milestone 0 onward. The MVP deliverable is an APK installed directly on the phone (D13). Standard export templates; a custom Gradle build is not needed because no Android plugins are used |
| Identity | App name `MarketFlip`, developer `UP Softwares`, package `com.upsoftwares.marketflip` (D17) |
| Architectures | arm64-v8a and armeabi-v7a so older phones are covered |
| Export contents | `test/`, `addons/gut/`, `docs/` and `tools/` are excluded |
| Google Play | After the MVP. The game collects no data, shows no ads and needs no permissions. A signed AAB, the target API level, tester requirements for new developer accounts and the privacy policy requirement are checked against the current Play rules when that work starts |

## 12. Technical risks

| # | Risk | Mitigation |
|---|---|---|
| 1 | No detail here has been run against Godot 4.7.2, and the Android export requirements are not yet set up | Milestone 0 proves import, tests and export before any gameplay work |
| 2 | GUT may not have a release that supports 4.7.2 | Check in Milestone 0. Fallback: a small in-repo test runner script; the tests only need assertions |
| 3 | The UI font may lack the `₱` glyph | Checked: Nunito Sans (D18) includes it. Fallback if a future font changes: add a second font that has it as a fallback font |
| 4 | Art workload for one person | Placeholder art until the loop is fun. Side view needs one walk cycle per character. Customer variety comes from palette swaps |
| 5 | Scene files merge badly | Only Claude Code edits `.tscn` files. One branch per task. See AGENTS.md |
| 6 | The economy is too easy or impossible | All numbers in `balance.json`. Automated bot simulation in Milestone 4 |
| 7 | Save corruption or format changes | Atomic writes, backup file, version field, tests for corrupt and missing files |
| 8 | Google Play requirements could delay a store release | Not on the MVP path: the deliverable is an APK on a phone (D13). Play release is planned after the MVP |
| 9 | Scope creep | Prototype scope is fixed in GAME_DESIGN section 12. ROADMAP has a cut list |
| 10 | Low-end phone performance | First APK in Milestone 0, a device check at the end of every milestone |
| 11 | Agents writing code for the wrong Godot version | Every task ends with a headless import and test run. Agents consult current Godot documentation, not memory |
