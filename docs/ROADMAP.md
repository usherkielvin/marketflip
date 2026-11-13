# MARKETFLIP: MVP Scope and Phased Roadmap

> Status: Approved working plan. Side project scope (see [DECISIONS.md](file:///d:/marketflip/docs/DECISIONS.md), D12). Milestones are ordered; each one ends with something playable.

## 1. MVP scope

The MVP is the prototype:

- Chapter 1 complete and the beginning of Chapter 2, ending on an "end of prototype" card.
- All three innovation mechanics working and easy to demonstrate.
- Runs on an Android phone from an installed APK, offline, with save and resume.

Not in the MVP: Chapters 3 and 4, store upgrades, recurring customers, achievements, more than one save slot. A Google Play release is not part of the MVP and comes after it (D13).

## 2. Working rules

- Vertical slice first. v0.1 proves the whole chain (scene, trade, cash, shelf, save, phone) with one customer before anything is widened.
- One task at a time, each with tests written first and `tools/check.ps1` passing at the end.
- An APK goes on a real phone in Milestone 0 and again at the end of every milestone.
- Each task below names its owner: **O** Claude Opus (foundation and systems), **S** Claude Sonnet (screens and features), **H** Claude Haiku (data files), **X** Codex (Terra for tests & QA; Astra for architecture review; Sol for secondary support), **You** (the owner: installs, art, playtesting, merge to main).

## 3. Milestones

### Milestone 0: Foundation

Goal: the toolchain works end to end before any gameplay exists.

| # | Task | Owner |
|---|---|---|
| 0.1 | Godot 4.7.2 is installed (D14). Install the Android export requirements: export templates, Android SDK, Java | You |
| 0.2 | Project settings: typed-code errors, autoload stubs for the eight managers, portrait settings confirmed in the editor | O |
| 0.3 | Add the test tool and `tools/check.ps1` (import, then tests) with one passing smoke test | O |
| 0.4 | `Money` and `DataLoader` with validation, tests MON and DAT | O |
| 0.5 | First data files: 8 belongings, the film camera and about 10 more items; 2 customer types; 3 market events; `balance.json` | H |
| 0.6 | Theme resource, font with the `₱` sign confirmed, `PesoLabel`, `PixelButton`, `StatChip` | S |
| 0.7 | Android export preset with the app name and package from D17; debug APK showing a placeholder screen on the phone, portrait, safe area respected | O, You |
| 0.8 | Review of structure and settings | X |

Accepted when: `tools/check.ps1` passes, the project opens in the editor with no errors, and the APK launches on the phone.

### Milestone 1: v0.1 Garage Sale Prototype

Goal: "One garage. One customer. One transaction."

| # | Task | Owner |
|---|---|---|
| 1.1 | `ItemDef`, `ItemInstance` and the value math in `EconomyManager` (fixed demand for now) | O |
| 1.2 | `FinanceManager` cash and ledger; `InventoryManager` with capacity | O |
| 1.3 | `Negotiation` seller side, inspection, `TradingManager` with single settlement | O |
| 1.4 | `SaveManager`: atomic write, backup, version, load on launch | O |
| 1.5 | `garage_sale.tscn` with placeholder art, top bar, shelf strip | S |
| 1.6 | `customer.tscn` actor: walk in, idle, talk, leave | S |
| 1.7 | `trade_dialog.tscn` with `OfferStepper`, `TrendBadge`, `ItemCard`, `Toast` | S |
| 1.8 | Wire the scripted camera customer, autosave after settlement, resume on launch | O |
| 1.9 | Review, plus adversarial tests on double settlement and save integrity | X |
| 1.10 | Play the v0.1 checklist in the editor and on the phone | You |

Accepted when: the ten-step v0.1 checklist in TEST_PLAN passes in the editor and on the phone, and all tests marked M1 pass.

Starting state for v0.1 only: ₱5,000, an empty shelf, one Desperate Seller with a Good-condition film camera asking ₱1,800.

### Milestone 2: Buy-and-sell loop

Goal: a full day can be played, in both directions.

The names shared between tasks, the file owners and the build order for this milestone are fixed in [M2_CONTRACT.md](M2_CONTRACT.md). Read it before starting any task below.

| # | Task | Owner |
|---|---|---|
| 2.1 | `Negotiation` buyer side; selling through `TradingManager` | O |
| 2.2 | `GameManager` states and the day queue; `CustomerManager` generating two archetypes | O |
| 2.3 | Inventory screen with asking-price editing | S |
| 2.4 | Day prompt, Close Shop, basic `daily_summary.tscn` | S |
| 2.5 | Main menu with New Game and Continue; pause panel; Android back button | S |
| 2.6 | Review and tests | X |

Accepted when: the player can open a day, buy from sellers, reprice, sell to buyers, close the day, read the summary, quit mid-day and continue where they left off.

### Milestone 3: Customer AI (innovation 1)

| # | Task | Owner |
|---|---|---|
| 3.1 | All six archetypes in `customer_types.json` with dialogue lines | H |
| 3.2 | Reaction bands, mood, concession changes; Collector and Shady Hustler special rules | O |
| 3.3 | Reputation, shop level, customers per day, budget scaling | O |
| 3.4 | Mood icon, speech bubble reactions, happy and annoyed exits, palette-swap variety | S |
| 3.5 | Review; 1,000-roll range tests for every archetype | X |

Accepted when: two customers of different archetypes offering the same item behave visibly differently, and a tester can tell from mood and lines whether a counter was insulting, far or close.

### Milestone 4: Economy (innovations 2 and 3)

| # | Task | Owner |
|---|---|---|
| 4.1 | Demand drift, events, rumors, history in `EconomyManager` | O |
| 4.2 | Hidden-defect reveal at day end and by buyers | O |
| 4.3 | Living expense, debt, full ledger; complete daily summary | O |
| 4.4 | Prices/Trends screen; news line at day start | S |
| 4.5 | Supplies screen with the Cleaning Kit (first item on the cut list) | S |
| 4.6 | Remaining items and events to reach about 20 items and 8 events | H |
| 4.7 | Simulation bots and balance tuning in `balance.json` | X |

Accepted when: prices visibly move with events, an uninspected lemon costs the player money in a way the summary explains, and the three bots land in their required bands.

### Milestone 5: Story and progression

| # | Task | Owner |
|---|---|---|
| 5.1 | `StoryManager`, `story.json`, scripted customers, goals | O |
| 5.2 | Bills, early payment, overdue, grace, chapter failure, checkpoints, safety net | O |
| 5.3 | `story_scene.tscn` and `DialogueBox`; intro and chapter transition | S |
| 5.4 | Chapter 1 start (belongings, buyers only) and day 1 tutorial; Chapter 2 tutorial | S |
| 5.5 | Goals screen; Settings (volume, reset save); music and sound effects | S |
| 5.6 | End-of-prototype card | S |
| 5.7 | Review; full playthrough by bot and by hand | X, You |

Accepted when: a new player can go from New Game through Chapter 1 into Chapter 2 and reach the end card without help, and missing a bill leads to the grace period and then a clean chapter restart.

### Milestone 6: Polish and release preparation

| # | Task | Owner |
|---|---|---|
| 6.1 | Replace placeholders with Aseprite art as it becomes available | You, S |
| 6.2 | Performance pass on the lowest-end phone available; fix anything under 60 FPS | O |
| 6.3 | Layout pass on short and tall phones; readability and touch-target pass | S |
| 6.4 | Release APK built and installed on the demo phone | You, O |
| 6.5 | Final review | X |

Accepted when: the demo build is installed on the demo phone and the demo script below runs cleanly twice in a row.

### After the MVP

Store Upgrade Manager, Chapter 3 (rented store, operating costs), Chapter 4 (ending), recurring customers and relationships, Google Play release (signed AAB, store listing, testing track).

## 4. Where each innovation is demonstrated

| Innovation | Built in | How to show it |
|---|---|---|
| Personality-based customer AI | Milestones 1 to 3 | Offer the same lowball to a Desperate Seller and a Declutterer and compare reactions |
| Risk-based inspection | Milestones 1 and 4 | Buy from a Shady Hustler without inspecting, then with; show the day-end defect report |
| Dynamic market and financial pressure | Milestones 4 and 5 | Show a rumor, the price change the next day, and the bill countdown forcing an early sale |

## 5. Demo script (about five minutes)

1. Continue a prepared save at the start of Chapter 2 with a bill due in two days.
2. A Desperate Seller offers the camera: inspect, counter, buy.
3. A Shady Hustler offers a radio: skip inspection, buy cheap.
4. Open Prices/Trends: point out the rumor.
5. A Bargain Hunter wants the camera: counter up, sell.
6. Close the shop: the summary shows profit, the radio's defect, and the bill status.
7. Close and reopen the app: everything is restored.

## 6. Cut list

If time runs short, cut in this order. None of these removes an innovation mechanic.

1. Cleaning Kit and the Supplies screen (the tab shows "coming soon").
2. Rumors (events still happen).
3. Collector archetype.
4. Settings beyond a sound on/off switch.
5. Safety net (rely on chapter restart).
