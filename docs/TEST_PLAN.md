# MARKETFLIP: Test Cases and Acceptance Criteria

> Status: approved plan (2026-11-10). No test has been written or run yet.

## 1. How testing works

| Layer | What it proves | How |
|---|---|---|
| Unit tests | Rules are correct | GUT, headless, one file per model and manager in `test/unit/`. Written before the code they test |
| Simulation test | The economy is winnable and not trivial | Headless bot plays whole chapters in `test/sim/` |
| Import check | The project loads with no script errors | Headless import, run by `tools/check.ps1` before the tests |
| Manual check in the editor | It looks right and feels right | A person plays the milestone checklist in Godot |
| Device check | It works on a real phone | A person installs the debug APK and runs the same checklist |

A task is done only when `tools/check.ps1` passes. A milestone is done only when its manual and device checklists are also ticked. Automated tests passing is never reported as "the screen works".

Every test seeds its random streams, so results repeat exactly.

## 2. Unit test catalog

IDs are stable so reviews can refer to them. The milestone column says when each must exist.

### Money and data

| ID | Case | Expect | M |
|---|---|---|---|
| MON-1 | `format(12000)` | `₱12,000` | 0 |
| MON-2 | `format(0)`, `format(-1500)` | `₱0`, `-₱1,500` | 0 |
| MON-3 | `nice()` at 199, 200, 999, 1000 | Steps of 5, 10, 10, 50 | 0 |
| DAT-1 | Each shipped JSON file | Loads with zero validation errors | 0 |
| DAT-2 | File with a missing key, wrong type or range `[max, min]` | Load error naming the file and field | 0 |
| DAT-3 | Money values after loading | Are `int`, not `float` | 0 |

### Inventory

| ID | Case | Expect | M |
|---|---|---|---|
| INV-1 | Add until capacity | Next `add` returns false, nothing changes | 1 |
| INV-2 | Remove an item | Slot is free, signal emitted once | 1 |
| INV-3 | Set asking price to 0 or negative | Refused | 2 |
| INV-4 | Remove a UID that does not exist | No crash, no change | 1 |

### Finance

| ID | Case | Expect | M |
|---|---|---|---|
| FIN-1 | `spend` more than cash | Returns false, cash unchanged | 1 |
| FIN-2 | `spend` or `earn` zero or negative | Refused | 1 |
| FIN-3 | Living expense with cash short | Cash goes to 0, remainder becomes debt | 4 |
| FIN-4 | Debt with cash available next day | Debt collected first | 4 |
| FIN-5 | Bill due, cash sufficient | Paid automatically at day end | 5 |
| FIN-6 | Bill due, cash short | Overdue, REP -20, grace counter starts | 5 |
| FIN-7 | Grace expires unpaid | Chapter failed is reported | 5 |
| FIN-8 | Pay early | Bill marked paid, not charged again on its due day | 5 |
| FIN-9 | Profit on a sale | Sale price minus cost paid; belongings count cost 0 | 2 |
| FIN-10 | Day summary after several trades | Cash end minus cash start equals revenue minus purchases minus inspection fees; only that day's entries are counted | 2 |

### Negotiation

| ID | Case | Expect | M |
|---|---|---|---|
| NEG-1 | Accept | Deal at the current price | 1 |
| NEG-2 | Counter at or above a seller's limit | Deal at the counter price | 1 |
| NEG-3 | Counter in the far or close band | Patience -1, ask moves toward the limit, never below it | 1 |
| NEG-4 | Insulting counter | Patience -2, ask unchanged, concession halved | 1 |
| NEG-5 | Patience reaches 0 | Walked away | 1 |
| NEG-6 | Counter of 0, negative, at or above the ask, or above cash | Ignored, state unchanged | 1 |
| NEG-7 | Any action after the trade is closed | No effect | 1 |
| NEG-8 | Buyer side: counter at or below the buyer's limit | Deal | 2 |
| NEG-9 | Buyer side: asking price far above the limit | Buyer leaves without an offer | 2 |
| NEG-10 | Buyer side: offer never exceeds the limit or the budget | Holds over 1,000 seeded trades | 2 |
| NEG-11 | Seller side: ask never drops below the limit | Holds over 1,000 seeded trades | 1 |
| NEG-12 | Reaction band | Matches the ratio thresholds exactly at 0.60 and 0.85 | 3 |

### Trading and inspection

| ID | Case | Expect | M |
|---|---|---|---|
| TRD-1 | Buy with too little cash | Refused with a reason, cash and shelf unchanged | 1 |
| TRD-2 | Buy with a full shelf | Refused before any cash moves | 1 |
| TRD-3 | Successful buy | Cash down by the price, item on shelf with that cost | 1 |
| TRD-4 | Settle the same trade twice (two calls, or after reload) | Second is refused; cash and shelf change once | 1 |
| TRD-5 | Successful sale | Cash up by the price, item gone, profit recorded | 2 |
| TRD-6 | Inspect with too little cash | Refused, nothing changes | 1 |
| TRD-7 | Inspect an item with a defect | Fee charged once, defect known, seller's ask and limit recomputed from true value | 1 |
| TRD-8 | Inspect a clean item | Fee charged once, item verified, prices unchanged | 1 |
| TRD-9 | Inspect twice | Second is refused, no second fee | 1 |
| TRD-10 | Buy uninspected item with a defect | Defect is unknown until day end, then known | 4 |
| TRD-11 | Buyer evaluates an item with an unknown defect | Uses true value; defect becomes known | 4 |
| TRD-12 | Close the day during a trade | Trade ends as a pass, no cash or shelf change | 2 |
| TRD-13 | Buyer whose item is out of reach | `trade_closed` once as walked, no `trade_opened`, no open trade left, no cash or shelf change | 2 |

### Customers

| ID | Case | Expect | M |
|---|---|---|---|
| CUS-1 | Same seed, day and index | Identical customer | 2 |
| CUS-2 | Empty shelf | No buyer is generated | 2 |
| CUS-3 | Full shelf | No seller is generated | 2 |
| CUS-4 | Seller's item | Apparent value within the affordability rule | 3 |
| CUS-5 | Every archetype over 1,000 rolls | All rolled values inside their JSON ranges; limit on the correct side of the opening price | 3 |
| CUS-6 | Collector frequency | About 5% of arrivals | 3 |
| CUS-7 | Chapter 1 | Buyers only | 5 |

### Economy

| ID | Case | Expect | M |
|---|---|---|---|
| ECO-1 | 500 simulated days | Demand always inside 0.70 to 1.40 | 4 |
| ECO-2 | Same seed | Same demand history and same events | 4 |
| ECO-3 | Event lifecycle | Announced one day ahead, applies for its duration, then ends | 4 |
| ECO-4 | Trend | Percent change against 3 days earlier; labels at plus and minus 10% | 4 |
| ECO-5 | Value math | The film camera example produces ₱2,300 | 1 |

### Game flow, story and saving

| ID | Case | Expect | M |
|---|---|---|---|
| GAM-1 | State transitions | Only those in GAME_FLOW section 4 are accepted | 2 |
| GAM-2 | Customers per day | 3 + shop level | 3 |
| GAM-3 | REP thresholds | Level 2 at 200, level 3 at 600 | 3 |
| GAM-4 | The day's queue runs out | The day closes by itself; the summary is emitted once; the day number advances | 2 |
| GAM-5 | Quit to menu during a trade, then continue | Nothing settled; the customer is not counted as served and comes back identical | 2 |
| STO-1 | Chapter 1 completes | When the first bill is paid, not before | 5 |
| STO-2 | Safety net | Triggers once per chapter under its conditions; second time fails the chapter | 5 |
| SAV-1 | Save then load | Cash, day, chapter, shelf items (all fields), demand, bills, REP are identical | 1 |
| SAV-2 | Missing save | `has_save()` is false, new game works | 1 |
| SAV-3 | Corrupt `save.json` with a good backup | Backup is loaded | 1 |
| SAV-4 | Both files corrupt, or unknown version | Load fails cleanly, no crash | 1 |
| SAV-5 | Load mid-day | Customers already served do not return; the next customer is identical to the one before saving | 2 |
| SAV-6 | Checkpoint | Reloading a chapter checkpoint restores the chapter's starting state | 5 |
| SAV-7 | Load a version 1 save | Upgraded: the day is not open, every ledger entry carries the saved day | 2 |

## 3. Simulation test

`test/sim/` runs whole chapters headless with three bots over 200 seeds each:

| Bot | Behavior | Required result |
|---|---|---|
| Pushover | Accepts every opening offer, never inspects | Fails the Chapter 1 bill in at least 80% of runs |
| Sensible | Counters once near the estimated value, inspects items from risky sellers | Pays the Chapter 1 bill in at least 80% of runs and the first Chapter 2 bill in at least 60% |
| Lowballer | Always counters at 40% | Does worse than Sensible on average |

If a band is missed, `balance.json` is adjusted, not the code.

## 4. Milestone acceptance checklists

Manual steps, done in the editor and again on the phone.

### v0.1 (Milestone 1)

1. Launch. The garage-sale scene appears in portrait with Day and Cash in the top bar.
2. A customer walks in to the counter and offers a used film camera at ₱1,800.
3. Inspect: the fee leaves cash once and a result appears.
4. Counter with a very low value: the customer reacts and the price does not improve.
5. Counter with a reasonable value: the customer accepts or moves the price.
6. Buy: cash drops by the agreed price, the camera appears on the shelf strip, the customer walks out.
7. Run again and Pass: nothing changes, the customer leaves.
8. After a purchase, close the game completely and reopen it: cash and the camera are restored.
9. Tap Buy twice quickly: only one purchase happens.
10. On the phone: text is readable, buttons are easy to hit, nothing is hidden behind the notch.

### Milestone 2

1. Launch with no save. The main menu shows New Game and no Continue.
2. New Game. The garage sale shows Day 1, ₱5,000, an empty shelf and an Open Shop button.
3. Open Shop. A customer walks in. Buy the item: cash drops and the item appears on the shelf.
4. Between customers, open Inventory. The item shows what was paid, its value and its asking price. Change the asking price: the shelf strip shows the new price.
5. A buyer makes an offer on a shelf item. Counter higher, then sell: cash rises and the item leaves the shelf.
6. Set an asking price far above the item's value. A buyer says it is too expensive and leaves without an offer; cash and shelf do not change.
7. During a trade the tabs cannot be opened.
8. Close Shop in the middle of the day and confirm. The summary appears and its numbers add up: cash at the end minus cash at the start equals revenue minus purchases minus inspection fees.
9. Next Day. The top bar shows Day 2 and the Open Shop button is back.
10. Play a day without closing it. After the last customer the summary appears by itself.
11. After one customer, pause and choose Save and Quit to Menu, then Continue. The day and cash are the same and the customer already served does not return.
12. Close the game completely during a trade and reopen it. Continue brings back the same customer with the same opening price, and nothing was bought or sold.
13. On the phone: the back button opens the pause panel, and from the main menu it leaves the game. Sending the game to the background and returning changes nothing.

### Later milestones

Each milestone in [ROADMAP.md](ROADMAP.md) lists its acceptance criteria. The checklist for a milestone is written in this file when that milestone is planned in detail.

## 5. Review checklist for the second agent

For every finished task, the reviewer confirms:

- The new tests fail without the change and pass with it.
- No rule code reaches into a scene, and no scene changes state directly.
- No tuning number is hard-coded.
- Every declaration is typed.
- The four safety rules still hold: no purchase without cash, no double settlement, no invalid counter, saves survive a reload.
- Anything that could not be verified automatically is listed for a manual check.
