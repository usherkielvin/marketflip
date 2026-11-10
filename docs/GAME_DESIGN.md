# MARKETFLIP: Game Design

> Status: DRAFT assembled from the user's notes. Items marked **TBD** are undecided and should be settled in the Fable planning pass. Nothing marked TBD should be built until decided.

## Pitch

Buy. Sell. Build. A 2D pixel-art, story-driven buy-and-sell simulation for Android. A young man sells his belongings from a garage sale to pay for his mother's cancer treatment, discovers secondhand trading, and slowly grows the garage sale into a proper store.

Context: school project (the professor requires at least three distinctive or innovative elements; see below). Offline only, no generative AI API, no internet.

## Currency and starting state

- Currency: Philippine peso, shown as `₱1,450`; stored as whole-peso `int`.
- Starting capital in the early concept: ₱5,000 (the mockup shows ₱5,420 on Day 3). **TBD:** starting cash and starting belongings in Chapter 1.

## Core loop (per in-game day)

1. Open the garage sale (begin the day).
2. Customers arrive: random buyers, sellers, negotiators.
3. Trade: inspect, negotiate, buy, or sell.
4. Manage business: inventory, pricing, cash, market demand.
5. Close the store: calculate profit, cover expenses.
6. Progress: pay medical bills, unlock goods, expand. Repeat with more challenging transactions.

## Three required innovation mechanics

1. **Personality-based customer AI.** Each customer has a budget, patience, urgency, and a hidden lowest (when selling to the shop) or highest (when buying) acceptable price. Behavior changes during the negotiation. Rule-based with randomized attributes.
2. **Risk-based item inspection.** Items may have undiscovered defects. The player chooses whether paying for an inspection is worth the potential resale profit.
3. **Dynamic market and financial pressure.** Prices respond to fictional market events; upcoming medical bills limit how long the player can afford to hold inventory.

## Customers

Archetypes seen so far (tuning numbers are TBD, to live in `data/customer_types.json`):

- **Desperate Seller:** wants to sell (example: used laptop, asks ₱8,000). Needs money fast, may accept a lower offer.
- **Bargain Hunter:** wants to buy from the shop (example: offers ₱9,500 for a ₱12,000 laptop). Player negotiates or waits for another customer.
- **Collector:** occasionally brings rare or vintage items. Recognizing the value yields large profit.

Customer attributes: budget, patience, urgency, hidden threshold, archetype, intent (sell to shop / buy from shop). Recurring customers with relationships are in the vision (Story system); **TBD** for the prototype.

## Items

Tracked per item: type, condition, purchase cost, estimated market value, asking price, hidden defect (innovation 2). Players can inspect and resell. Item list lives in `data/items.json` (examples from mockup: used camera ₱1,800 ask / ₱2,300 estimated value, books ₱350, radio ₱800, fan ₱1,200, laptop, phone).

## Negotiation

Actions: **Buy / Accept, Counter, Pass (reject)**, plus **Inspect**. The offer UI shows customer ask, adjustable player offer, estimated value, demand trend (for example +18%, High Demand). Customers accept, reject, or counter based on hidden thresholds, patience, and urgency. **TBD:** exact formulas.

Rules every build must satisfy (tested): no purchase without enough cash; a purchase is never processed twice; counteroffers follow valid rules (positive, bounded); cash and inventory survive save and reload.

## Economy

- Market value per item drifts daily within a band; supply/demand shifts and **market events** (`data/market_events.json`) move prices. Condition modifies value.
- Business expenses (Supplies tab in mockup). **TBD:** what recurs and how much.
- Profit = revenue minus cost of goods minus expenses, shown in the end-of-day summary.

## Story and progression

| Chapter | Title | Content | In prototype? |
|---|---|---|---|
| 1 | Everything Must Go | Sell personal belongings to raise the first hospital payment. Learn pricing and negotiation. | Yes |
| 2 | The First Flip | Buy from customers and resell. Build inventory and reputation. | Beginning only |
| 3 | Growing Pains | Rent a small store, manage operating expenses, balance family responsibilities. | No (future update) |
| 4 | A Second Chance | Stable business, financial goals for continuing treatment, story ending. | No (future update) |

Shop Level and REP bar appear in the mockup (Level 2, 320/600 REP). Medical bills are the progression gate. **TBD:** treatment cost, bill schedule, deadline ("5 months" appeared in reference art), fail state, win condition.

## Out of scope for the prototype

Chapters 3 and 4, store rental, Store Upgrade Manager, Achievements, multiple locations.
