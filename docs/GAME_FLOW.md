# MARKETFLIP: Game Flow

> Status: approved plan (2026-11-10). Screen names match the scenes in [ARCHITECTURE.md](ARCHITECTURE.md).

## 1. Navigation map

```
App launch
  └─ Main Menu
       ├─ New Game ──(confirm if a save exists)──> Story Scene: intro ──> Garage Sale
       ├─ Continue (shown only when a valid save exists) ──> Garage Sale, at the saved day
       └─ Settings (panel over the menu)

Garage Sale (the hub; everything below opens on top of it)
  ├─ idle: "Open Shop" button
  ├─ day open: customer walks in ──> Trade Dialog ──> customer leaves ──> next customer
  ├─ tabs (available whenever no trade is open):
  │     Inventory | Prices/Trends | Supplies | Goals
  ├─ pause button or Android back ──> Pause panel (Resume, Settings, Save and Quit to Menu)
  └─ last customer done, or "Close Shop" ──> Daily Summary
                                               ├─ bill paid and chapter complete ──> Story Scene: chapter transition
                                               ├─ bill failed after grace ──> Chapter Failed panel ──> reload checkpoint
                                               └─ Next Day ──> Garage Sale (idle, new day)
```

## 2. Screens

| Screen | Scene | Purpose | Leaves to |
|---|---|---|---|
| Main Menu | `scenes/main_menu.tscn` | New Game, Continue, Settings | Story Scene, Garage Sale |
| Story Scene | `scenes/story_scene.tscn` | Illustrated dialogue for the intro and chapter transitions | Garage Sale |
| Garage Sale | `scenes/garage_sale.tscn` | The hub: stall, customers, top bar, shelf strip, tabs | Daily Summary, Main Menu |
| Trade Dialog | `scenes/trade_dialog.tscn` | One negotiation | Back to hub |
| Inventory | `scenes/inventory.tscn` | Shelf items, cost, value, asking price editing | Back to hub |
| Prices/Trends | `scenes/trends.tscn` | Demand per category, active event, rumor | Back to hub |
| Supplies | `scenes/supplies.tscn` | Buy and use the Cleaning Kit | Back to hub |
| Goals | `scenes/goals.tscn` | Current bill, due day, pay early, chapter goal, shop level | Back to hub |
| Daily Summary | `scenes/daily_summary.tscn` | The day's financial report | Next day, Story Scene, Chapter Failed |
| Settings | `scenes/ui/settings_panel.tscn` | Music and sound volume, reset save | Wherever it was opened |

The Trade Dialog, Inventory, Prices/Trends, Supplies, Goals and Daily Summary panels are instanced inside the Garage Sale scene, not loaded as separate scenes, so no state is lost when switching between them.

## 3. Garage Sale screen layout (portrait)

Top to bottom, following the mockup:

1. **Top bar:** logo, Day chip, Cash chip.
2. **Shop level bar:** level and REP progress.
3. **Scene area:** the stall, the shopkeeper behind the counter, the customer in front, a speech bubble.
4. **Panel slot:** shows the Trade Dialog during a trade. Otherwise shows the day prompt ("Open Shop", or "Next customer is coming").
5. **Shelf strip:** horizontally scrolling item cards with asking prices and an item count.
6. **Tab bar:** Inventory, Prices/Trends, Supplies, Goals.

On taller phones the extra height goes to the scene area. Nothing else stretches.

## 4. Game states

`GameManager` owns one state at a time:

| State | Meaning | Allowed next |
|---|---|---|
| `MENU` | Main menu | `STORY`, `DAY_IDLE` |
| `STORY` | A story scene is playing | `DAY_IDLE` |
| `DAY_IDLE` | Day not opened yet | `DAY_OPEN` |
| `DAY_OPEN` | Waiting for or walking in the next customer | `TRADING`, `DAY_SUMMARY` |
| `TRADING` | A negotiation is open | `DAY_OPEN` |
| `DAY_SUMMARY` | Summary is showing | `DAY_IDLE`, `STORY`, `CHAPTER_FAILED` |
| `CHAPTER_FAILED` | Bill missed after grace | `DAY_IDLE` (after reloading the checkpoint) |

Tabs are disabled in `TRADING`. Pause is available in every state except `MENU`.

Returning to `MENU` (Save and Quit to Menu) is not a transition in this table: it leaves the running game, and New Game or Continue starts the machine again from `MENU`. Continue lands in `DAY_IDLE`, or in `DAY_OPEN` when customers were already served that day.

Closing the day (`close_day`) builds the summary, advances the day and autosaves before `DAY_SUMMARY` is shown, so quitting on the summary resumes at the next day.

## 5. Customer actor states

The customer on screen follows a small state machine. Movement is a tween between three markers; there is no physics or pathfinding.

```
ENTERING ──> AT_COUNTER ──> TRADING ──> LEAVING_HAPPY ──┐
                                   └──> LEAVING_ANNOYED ─┴──> GONE
```

| State | Animation | Ends when |
|---|---|---|
| `ENTERING` | walk | Reaches the counter marker |
| `AT_COUNTER` | idle, greeting bubble | Trade dialog opens (immediately, after the greeting) |
| `TRADING` | talk, mood icon updates | Trade closes |
| `LEAVING_HAPPY` | happy, then walk | Reaches the exit marker |
| `LEAVING_ANNOYED` | annoyed, then walk | Reaches the exit marker |
| `GONE` | none | Actor is freed, next customer is requested |

## 6. Trade interaction flow

```
Trade opens: item, description, trend badge, customer price, offer stepper, estimated value
  ├─ Inspect (if not yet inspected, and cash covers the fee)
  │     └─ result shown: verified clean, or defect found (price drops)
  ├─ Buy / Sell ──> settled ──> cash and shelf update ──> autosave ──> customer leaves happy
  ├─ Counter ──> deal            ──> settled (as above)
  │         ──> customer counters ──> reaction line, new price, mood update, stay in trade
  │         ──> customer walks    ──> customer leaves annoyed
  └─ Pass ──> customer leaves
```

Refusals (not enough cash, shelf full) appear as a short toast and leave the trade open.

## 7. Story flow in the prototype

1. **Intro** (New Game): the diagnosis, the first hospital quote, the decision to sell belongings.
2. **Day 1 tutorial:** a scripted Regular Shopper teaches Sell, a scripted Bargain Hunter teaches Counter.
3. **Bill reminder:** a short hospital call two days before a bill is due.
4. **Chapter 1 complete:** the first payment is made; "The First Flip" transition introduces buying.
5. **Chapter 2 start tutorial:** a scripted Desperate Seller with the film camera teaches Buy and Inspect. This is the v0.1 scene reused.
6. **End of prototype card** when the first Chapter 2 bill is paid.

## 8. Saving and resuming

- Autosave after every settled trade, at the end of every day, and when the app is paused or sent to the background.
- Continue returns to the Garage Sale at the saved day. Customers already served that day do not return.
- A negotiation in progress is not saved. On resume the same customer comes back with the same hidden values.
- A missing, corrupt or unknown-version save never crashes the game: Continue is hidden and New Game works.
