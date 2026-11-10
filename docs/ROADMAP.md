# MARKETFLIP: Roadmap

> DRAFT. Milestones follow the user's 5-step checklist; v0.1 is the first playable. Later milestones are outlines only. Detail them after v0.1 works.

## Process rules

- Plan first (Fable), build foundation (Opus), screens (Sonnet), independent review (Codex, if used), run in Godot and on a phone.
- Every task ships with a headless test. No bulk scene generation.
- An early Android APK on a real phone within the first two weeks, then repeated.
- One agent per Godot scene at a time; separate branches or worktrees.

## Prototype scope

Chapter 1 and the beginning of Chapter 2 only. Chapters 3 and 4 are future updates.

## v0.1: Garage Sale Prototype ("One garage. One customer. One transaction.")

Scope: single garage-sale scene, one customer, one item (used camera). The customer approaches the counter and offers the camera; the player negotiates, accepts, or rejects; a successful purchase updates cash and inventory.

**Definition of done:** launch, complete a transaction, close, reopen, and see saved cash and inventory restored.

Required tests (headless):
- `test_cannot_buy_without_enough_cash`
- `test_purchase_not_processed_twice`
- `test_counteroffer_follows_valid_rules` (zero, negative, out-of-range ignored)
- `test_save_reload_preserves_cash_and_inventory`
- `test_corrupt_or_missing_save_starts_new_run`

Suggested task order: (1) project config, Godot and GUT working headless, Money format; (2) Inventory Manager + Finance Manager rules with tests; (3) Trading Manager and negotiation rules with tests; (4) Save Manager with tests; (5) `garage_sale`, `customer`, `trade_dialog` scenes with placeholder art, one animated customer; (6) wire together; (7) first Android APK on the phone.

## Milestone checklist (user's 5 steps)

1. **Build the playable shop:** environment, player, first animated customer. (v0.1)
2. **Buy-and-sell:** item listings, peso values, negotiation buttons, successful transactions. (v0.1)
3. **Customer AI:** randomized customers with personalities, budgets, walking animations. (innovation 1)
4. **Economy:** fluctuating prices, condition-based values, profits, inventory management, market events, inspection with hidden defects. (innovations 2 and 3)
5. **Story and progression:** medical expenses, daily earnings, shop reputation, end-of-day summary, main menu and story intro, save/load polish.

Later: Store Upgrade Manager, Chapters 3 and 4, Google Play release. Skipped: Achievements.

## Acceptance for the school prototype

All three innovation mechanics visibly working and demonstrable; Chapter 1 and start of Chapter 2 playable; runs on an Android phone at 60 FPS; save and resume works.

## Open decisions (for Fable)

Demo date; side view vs top-down; Play Store release or APK only; treatment cost, schedule, deadline, fail and win states; negotiation and market formulas; Story Manager and intro placement; whether Codex is used.
