# MARKETFLIP: Game Design Document

> Status: approved plan (2026-11-10). Nothing here is implemented yet.
> Every number in this document is an initial balance value. All of them live in `data/balance.json` or the other data files, never in code, and are tuned in Milestone 4 with the simulation test.
> References such as (P1) and (D12) point to entries in [DECISIONS.md](DECISIONS.md).

## 1. Overview

| | |
|---|---|
| Title | MARKETFLIP: Buy. Sell. Build. |
| Genre | Story-driven single-player buy-and-sell simulation |
| Look | Cozy 2D pixel art, warm and nostalgic garage-sale setting in a Filipino neighborhood |
| Platform | Android first (Google Play), Windows for development |
| Orientation | Portrait 9:16 |
| Engine | Godot 4.7.2, typed GDScript, Compatibility renderer |
| Connectivity | Fully offline. No accounts, no ads, no network calls, no generative AI |
| Language | English UI and dialogue (D16) |
| Context | Side project on a flexible timeline (D12). Three distinctive mechanics are the core of the design (D9, section 4) |
| Deliverable | An APK installed on an Android phone. A Google Play listing is not part of the MVP (D13) |
| Prototype scope | Chapter 1 and the beginning of Chapter 2 |

### Story

A young man (working name Migo, P9) starts selling his own belongings from a garage sale to help pay for his mother's (working name Nanay Rosa) cancer treatment. He notices that some secondhand goods are undervalued, starts buying and reselling them, and slowly grows the garage sale into a shop while balancing medical bills, personal expenses, business costs and his relationships with customers.

Tone: hopeful and warm. The illness is the motivation, never a spectacle. Bill amounts are fictional and no medical claims are made.

### Design pillars

1. **Every trade is a small puzzle.** The customer's limit is hidden, but their mood and words leak it.
2. **Risk has a price.** Inspection costs money. Skipping it can cost more.
3. **Cash on the shelf is not cash in the hand.** A bill is always coming, so holding stock for a better price is a real gamble.
4. **Short sessions.** One in-game day takes 3 to 5 minutes and can be interrupted at any point without losing progress.

## 2. Core gameplay loop

One in-game day:

1. **Open the garage sale.** The day starts. A news line shows any market event.
2. **Customers arrive one at a time.** Each walks in, reaches the counter and either offers to sell an item or wants to buy one from the shelf.
3. **Trade.** Inspect (optional, paid), then accept, counter or pass.
4. **Manage.** Between customers the player can reprice shelf items, read the Prices/Trends tab and check goals.
5. **Close the store.** Automatic when the day's customers are done, or early by choice. The End-of-Day Summary shows revenue, profit, expenses, defects discovered and the treatment bill status.
6. **Progress.** Pay bills, gain reputation, reach the next shop level or chapter. The next day brings new customers and prices.

A day is a queue of customers, not a real-time clock (P2). Customers per day = 3 + shop level. There is no timer on a negotiation.

## 3. Player progression

| Track | What grows | Effect |
|---|---|---|
| Cash | Peso balance | Buys stock, pays bills |
| Reputation (REP) | Earned from fair deals | Raises shop level |
| Shop level | L1 at 0 REP, L2 at 200, L3 at 600 (prototype cap) | +1 customer per day per level, higher buyer budgets, better items offered |
| Chapter | Story milestones | Unlocks mechanics (section 9) |
| Upgrades | Later milestone, not in prototype | Shelf capacity and other improvements |

REP changes: +10 for any completed deal, +5 more if the customer left happy (at least half of their patience remained), -5 when a customer walks away after an insulting offer. Passing politely costs nothing.

## 4. The three innovation mechanics

These are the features that set the game apart. Each must be visible and demonstrable.

1. **Personality-based customer AI** (sections 5 and 6). Every customer is generated from an archetype with randomized budget, patience, urgency and a hidden limit price. Their concessions, mood and dialogue react to how the player negotiates.
2. **Risk-based item inspection** (section 7). Items may carry a hidden defect. The player decides whether the inspection fee is worth it before buying.
3. **Dynamic market and financial pressure** (sections 8 and 9). Category demand moves daily and reacts to fictional market events, while scheduled medical bills limit how long stock can be held.

## 5. Customers

Customers are generated from `data/customer_types.json`. An archetype defines ranges; each customer rolls concrete values from a seeded random stream.

| Archetype | Intent | Personality | Initial ranges |
|---|---|---|---|
| Desperate Seller | Sells to shop | Needs money fast, gives in quickly | ask 0.75 to 0.90, limit 0.45 to 0.60, patience 2 to 3, concession 0.45 to 0.65, defect chance 25% |
| Declutterer | Sells to shop | Relaxed, knows roughly what it is worth | ask 0.95 to 1.10, limit 0.70 to 0.85, patience 3 to 4, concession 0.25 to 0.40, defect chance 20% |
| Shady Hustler | Sells to shop | Pushy, hides problems | ask 0.85 to 1.00, limit 0.30 to 0.45, patience 2 to 3, concession 0.30 to 0.50, defect chance 60% |
| Bargain Hunter | Buys from shop | Always haggles, concedes slowly | want 0.85 to 1.00, opening 0.70 to 0.85, patience 3 to 4, concession 0.20 to 0.35, budget ₱200 to ₱3,000 |
| Regular Shopper | Buys from shop | Pays a fair price without fuss | want 1.00 to 1.15, opening 0.90 to 1.00, patience 2 to 3, concession 0.40 to 0.60, budget ₱150 to ₱2,000 |
| Collector | Both | Sells rare items of uncertain authenticity; pays a premium for collectibles | selling: ask 0.40 to 0.80, limit 0.30 to 0.50, defect (replica) chance 45%. buying: want 1.20 to 1.50, opening 0.80 to 0.90, budget ₱1,000 to ₱8,000. patience 2, rare (5% of arrivals) |

Factors for sellers multiply the item's apparent value. Factors for buyers multiply the item's true value (section 7 defines both). Buyer budgets scale by `1 + 0.25 x (shop level - 1)`.

Arrival mix: Chapter 1 has buyers only. From Chapter 2, sellers and buyers are equally likely, except: empty shelf means sellers only, full shelf means buyers only. A seller only brings an item whose apparent value is at most `max(cash x 1.5, 300)` so the player can always afford to engage.

Prototype data (`data/customer_types.json`) holds two archetypes: Desperate Seller (chapter 2 onward) and Bargain Hunter (chapter 1 onward). The other four archetypes are added in later tasks.

Recurring customers and relationships are part of the long-term vision and are not in the prototype.

## 6. Negotiation rules

The same engine handles both directions. `price` is the customer's current price, `limit` is their hidden limit, `patience` is an integer number of failed counters they will tolerate, `concession` is a fraction.

### When a customer sells to the shop

- Opening: `ask = nice(apparent x ask_factor)`, `limit = nice(apparent x limit_factor)`, with `limit <= ask`.
- **Buy** closes the deal at the current ask.
- **Pass** ends the trade. The customer leaves.
- **Counter(p)** is valid only if `1 <= p < ask` and `p <= cash`. An invalid counter changes nothing.
  - If `p >= limit`: deal at `p`.
  - Otherwise compute `ratio = p / limit`:
    - `ratio < 0.60`: **insulted**. Patience -2. Concession is halved for the rest of the trade. The ask does not move.
    - `0.60 <= ratio < 0.85`: **far**. Patience -1.
    - `ratio >= 0.85`: **close**. Patience -1.
  - If patience is now 0 or less, the customer walks away.
  - Otherwise (not insulted) the ask drops toward the limit: `closeness = (ratio - 0.60) / 0.40`, `ask = max(limit, nice(ask - concession x closeness x (ask - limit)))`. A serious counter earns a real concession; a lowball earns none.

### When a customer buys from the shop

- The buyer picks one shelf item. `willing = nice(true_value x want_factor)`, `limit = min(willing, budget)`.
- If `asking_price > limit x 1.5` the buyer says it is too expensive and leaves without an offer. This is the player's signal that the price is too high.
- Opening offer: `nice(min(asking_price, limit) x opening_factor)`. A Regular Shopper whose roll reaches 1.00 simply offers the asking price.
- **Sell** closes at the current offer. **Pass** keeps the item and the customer leaves.
- **Counter(p)** is valid only if `offer < p <= asking_price`.
  - If `p <= limit`: deal at `p`.
  - Otherwise `ratio = limit / p`, with the same insulted (called gouging), far and close bands, and the offer rises: `offer = min(limit, nice(offer + concession x closeness x (limit - offer)))`.
- If the buyer has no affordable item on the shelf, they browse, say so and leave. No crash, no REP change.

### Tells

The limit is never shown. The player reads it from:

- **Reaction lines** chosen by band (insulted, far, close), from the archetype's line lists.
- **Mood icon** with three states (happy, neutral, annoyed) from the share of patience left.
- **Archetype look and greeting**, which hint at urgency.

### Safety rules (always enforced, always tested)

- No purchase or inspection is possible without enough cash. No purchase when the shelf is full. The refusal is shown and nothing changes.
- A settled trade can never be settled again. Buttons lock on first tap and the engine refuses a second settlement of the same trade ID, including after a reload.
- Counters of zero, negative or out-of-range values are ignored.
- Closing the shop during a negotiation ends it as a pass.

## 7. Items, valuation and inspection

Item definitions live in `data/items.json`: ID, name, category, base value, rarity, minimum shop level, belonging flag, icon, description, possible defects. Categories: electronics, appliances, books and media (`books_media` in the data), home goods, collectibles. The prototype ships 20 items: 8 Chapter 1 belongings (flag `belonging: true`, base values totalling ₱7,500) and 12 shop items, including the film camera.

Each physical item (an instance) records: definition, condition, hidden defect (if any), whether the defect is known, whether it was inspected, cost paid, asking price, day acquired.

| Condition | Multiplier |
|---|---|
| Poor | 0.45 |
| Fair | 0.70 |
| Good | 0.90 |
| Mint | 1.10 |

- `market_value = base_value x demand(category)`
- `apparent_value = nice(market_value x condition)`. This is what the "Estimated Value" field shows for an uninspected item.
- `true_value = nice(apparent_value x defect_multiplier)`. Defect multipliers run from 0.20 (a replica) to 0.70 (a minor fault). No defect means 1.0.
- `nice()` rounds to ₱5 below ₱200, ₱10 below ₱1,000 and ₱50 from ₱1,000 up.

Worked example (matches the mockup): film camera, base ₱2,200, demand 1.16, Good condition gives an estimated value of ₱2,300. A Desperate Seller asks ₱1,800. The offer stepper starts at 80% of the ask, ₱1,450.

### Inspection

- Costs `max(₱20, nice(5% of apparent value))`, paid immediately, non-refundable, once per item. Refused if cash is short.
- Result is either "verified clean" or the specific defect. The item is marked inspected and the Estimated Value switches to the true value.
- If a defect is found during a purchase, the seller's ask and limit are recomputed from the true value, so the price drops. A Shady Hustler also loses 1 patience.
- If the player buys without inspecting and the item has a defect, the player finds out at the End-of-Day Summary, or earlier if a buyer points it out. Buyers always judge by true value, so a hidden lemon cannot be passed on at full price (P7).

The decision the player faces: the fee is certain and small, the loss from a lemon is uncertain and large, and the odds depend on who is selling.

## 8. Economy and market

- Each category has a demand multiplier between 0.70 and 1.40, starting at 1.00.
- Daily update per category: random drift within plus or minus 0.05, plus a pull of 10% back toward 1.00, plus any active event effect, clamped to the band.
- **Market events** come from `data/market_events.json`: title, news text, category, multiplier, duration in days. Example: "Brownout season" raises appliances by 30% for 3 days. The prototype ships three events: Brownout season (appliances, ×1.30, 3 days), Moving season (home goods, ×1.20, 3 days) and Mall book sale (books and media, ×0.80, 2 days). When no event is active there is a 25% daily chance that one starts tomorrow. At most one event is active in the prototype.
- **Rumors.** An event is announced one day ahead in the Prices/Trends tab, so the player can stock up or sell before it lands.
- **Trend display.** Percent change in demand compared with 3 days earlier. +10% or more reads "High Demand", -10% or less reads "Low Demand".

Tuning target for Milestone 4: a simple bot that accepts every opening offer must fail the Chapter 1 bill, and a bot that counters sensibly must pass it. This is an automated test.

## 9. Finance and financial pressure

- **Cash** is a whole-peso integer and never goes below zero.
- **Ledger.** Every cash movement is recorded with a type: sale, purchase, inspection, supplies, living expense, bill.
- **Profit on a sale** = sale price - cost paid. Personal belongings have a cost of zero.
- **Living expense:** ₱100 at the end of every day. Any shortfall becomes debt, collected automatically at the end of later days before anything else.
- **Treatment bills** are scheduled per chapter (section 10). A bill can be paid early from the Goals tab. At the end of its due day it is paid automatically if cash allows.
- **Overdue.** An unpaid bill gets 2 grace days and a -20 REP penalty. If it is still unpaid after the grace days, the chapter fails and the game reloads the checkpoint saved at the start of that chapter (P6). There is no permanent game over.
- **Safety net.** Once per chapter, if the player starts a day with under ₱50 and an empty shelf, neighbors chip in ₱1,000. If it happens a second time in the same chapter, the chapter fails.

End-of-day order: close any open trade, reveal defects on items bought today, collect debt and the living expense, process bills, advance the market, build the summary, advance the day, autosave.

## 10. Story chapters and progression conditions

| Chapter | Title | New mechanics | Bill | Completes when | In prototype |
|---|---|---|---|---|---|
| 1 | Everything Must Go | Selling, pricing, haggling with buyers. Start with ₱500 and 8 personal belongings worth about ₱7,500 | ₱5,500 due at the end of the chapter's 7th day | The first hospital payment is made | Yes |
| 2 | The First Flip | Buying from sellers, inspection, market trends, reputation | ₱4,000 due on the chapter's 7th day, then growing weekly | Future: shop level 3, all bills paid, ₱15,000 saved for a rent deposit | Beginning only: ends with an "end of prototype" card when the first Chapter 2 bill is paid |
| 3 | Growing Pains | Rented store, rent and operating costs, family events | Later | Later | No |
| 4 | A Second Chance | Stable business, final treatment goals, ending | Later | Later | No |

Story beats are short dialogue scenes: an intro (the diagnosis and the decision to hold a garage sale), a tutorial customer on day 1, a hospital call when a bill is near, and the chapter transitions. Text lives in `data/story.json`.

Chapter 1 needs the player to realize about 76% of the belongings' value after living costs, which is not possible by accepting every first offer. That is how it teaches negotiation.

## 11. Supplies and upgrades

- **Supplies tab (prototype):** one consumable, the Cleaning Kit (₱80), which raises an item's condition by one grade up to Good. This is the first thing to cut if time is short (P11).
- **Store upgrades (later milestone):** shelf capacity (starts at 8), an appraisal tool that cuts inspection fees, a signboard that adds customers.
- **Achievements:** not planned.

## 12. Out of scope for the prototype

Chapters 3 and 4, store rental, store upgrades, recurring customers and relationships, multiple locations, more than one save slot, localization, cloud saves, achievements.
