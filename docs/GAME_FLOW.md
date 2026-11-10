# MARKETFLIP: Game Flow

## Screen navigation

```
Main Menu (New Game / Continue / Settings)
   -> Story Introduction (mother's diagnosis, garage sale setup)
   -> Garage Sale Gameplay (customers approach the shop)
   -> Trading Interaction (inspect / buy / sell / counteroffer)
   -> Inventory & Market (price items, monitor demand, manage cash)
   -> End-of-Day Summary (revenue, profit, expenses, treatment fund)
   -> Story & Store Progression (pay bills, unlock chapters)
   -> next business day (new customers and events) -> Garage Sale Gameplay
```

Continue loads the save; New Game starts Chapter 1. Settings content is **TBD** (start with sound on/off).

## Screen to scene mapping

| Screen | Scene |
|---|---|
| Main Menu | `scenes/main_menu.tscn` |
| Story Introduction | **TBD**: dialogue sequence inside `garage_sale.tscn`, or its own scene |
| Garage Sale Gameplay | `scenes/garage_sale.tscn` + `scenes/customer.tscn` |
| Trading Interaction | `scenes/trade_dialog.tscn` |
| Inventory & Market | `scenes/inventory.tscn` |
| End-of-Day Summary | `scenes/daily_summary.tscn` |

## Garage sale screen (portrait, from mockup)

Top bar: game logo, Day, Cash; Shop Level with REP progress. Stall scene with customer and speech bubble. Trade Offer panel (item, description, Demand Trend, Customer Ask / Your Offer / Estimated Value, Buy / Counter / Pass). Inventory shelf (item icons with price tags, scroll arrows). Bottom tabs: Inventory, Prices/Trends, Supplies, Goals.

## Customer state machine (finite-state)

`ARRIVING -> WALKING_TO_COUNTER -> WAITING -> NEGOTIATING -> (DEAL | REJECTED | WALKED_AWAY) -> LEAVING`

Animations: walk, idle, trade. **TBD:** side-view versus top-down (mockup is side-view stall; one reference image is a top-down TileMapLayer shop). Default assumption: side view per the mockup.

## Trade interaction states

`OFFER_SHOWN -> (INSPECT_PAID -> DEFECT_REVEALED) | COUNTER_SENT -> CUSTOMER_RESPONDS -> (ACCEPTED | REJECTED | COUNTERED) -> SETTLED`

A day ending mid-negotiation closes it as a rejection.
