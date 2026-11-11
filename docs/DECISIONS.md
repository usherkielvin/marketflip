# MARKETFLIP: Decisions

> The owner approved the plan on 2026-11-10. Everything in this file is decided. If the owner changes a decision, update this file and every document that refers to it in the same change.

## Decided by the owner

| # | Decision |
|---|---|
| D1 | Android first, Google Play as the eventual target, Windows for development |
| D2 | Godot 4.7.2, typed GDScript, Compatibility renderer |
| D3 | Portrait 9:16, design resolution 720x1280, nearest-neighbor pixel art |
| D4 | Fully offline, single player, no generative AI, rule-based simulation |
| D5 | Data-driven items and customers in JSON; saves in local JSON |
| D6 | Business logic independent from UI scenes; signals between systems; no unnecessary plugins |
| D7 | School prototype covers Chapter 1 and the beginning of Chapter 2 |
| D8 | First playable (v0.1): one garage-sale scene, one animated customer selling a used camera; inspect, negotiate, buy or reject; cash and inventory update and save |
| D9 | Three innovation mechanics: personality-based customer AI, risk-based inspection, dynamic market with financial pressure |
| D10 | Claude Code is primary developer (Opus: systems, Sonnet: features/UI, Haiku: data, Fable: docs). Codex is reviewer & second developer via Codex Plus tiers (Astra: architecture review, Sol: secondary code, Terra: QA, tests & tuning) |
| D11 | Pixel art is made in Aseprite by the owner |
| D12 | Project scope: side project (flexible timeline, quality/milestone progression over rigid school deadline) |
| D13 | Target deliverable: standalone APK installed on Android device; Google Play listing is not required for MVP |
| D14 | Godot executable: `D:\Godot_v4.7.2-stable_win64_console.exe` (GUI: `D:\Godot_v4.7.2-stable_win64.exe`) |
| D15 | Screen aspect ratio: 9:16 portrait target |
| D16 | Dialogue and UI language: English |
| D17 | Package metadata: App Name: `MarketFlip`, Developer: `UP Softwares`, Package ID: `com.upsoftwares.marketflip` |
| D18 | One UI and dialogue font for the whole game: Nunito Sans, a modern sans-serif (`assets/ui/fonts/NunitoSans.ttf`). Replaces the earlier pixel-font rule. Pixel art is unchanged. Nunito Sans includes the `₱` sign. Decided 2026-11-11 | Owner request for a modern font. Already set as the theme font on `prototype` |

## Planner proposals, approved by the owner on 2026-11-10

| # | Decision | Why | Alternative not taken |
|---|---|---|---|
| P1 | Side-view fixed stall as in the portrait mockup. The shopkeeper stays behind the counter; customers walk in from the side. No TileMapLayer in the prototype | Fits a portrait screen that is half UI. Needs one walk cycle per character instead of four directions, and no pathfinding | Top-down walkable shop: more art and more code, weaker fit for portrait |
| P2 | A day is a queue of customers, with no real-time clock and no timer on negotiations | Works for short interrupted mobile sessions, and is fully deterministic for tests | A ticking day clock |
| P3 | GUT as the only addon, development only, excluded from the export | It is the standard Godot test tool and both agents know it | A small test runner written in the repo, with zero dependencies |
| P4 | Folder layout extended with `story_manager.gd`, `scripts/models`, `scripts/actors`, `scripts/ui`, `scenes/ui`, `balance.json`, `story.json`, and scenes for Trends, Supplies, Goals and story | Needed to keep rules out of scenes and tuning out of code | Keep the original flat layout |
| P5 | Opening balance: ₱500 and 8 belongings in Chapter 1, first bill ₱5,500 by day 7, living cost ₱100 a day, Chapter 2 bill ₱4,000 | Makes Chapter 1 impossible by accepting every first offer, possible with sensible haggling | Any other numbers; they are all in `balance.json` |
| P6 | A missed bill gives 2 grace days, then the chapter restarts from its checkpoint. No permanent game over | Keeps pressure without deleting progress | Hard game over |
| P7 | A hidden defect is revealed at day end or when a buyer notices it. Buyers always judge by true value | Makes skipped inspections cost money, and stops lemons being resold at full price | Player can resell a lemon unknowingly |
| P8 | The Buy button shows the customer's current price, not the player's offer as drawn in the mockup | The button should state exactly what will be paid | Follow the mockup |
| P9 | English UI and dialogue (D16). Working names: Migo and Nanay Rosa, which the owner can replace before story text is written in Milestone 5 | Placeholders so writing can start | The owner's own names |
| P10 | One save slot with autosave | Simplest thing that meets the requirement | Multiple slots |
| P11 | Supplies tab holds one item (Cleaning Kit) in the prototype; store upgrades come after the MVP | Keeps the mockup's tab meaningful at low cost | Cut the tab, or build upgrades now |
| P12 | Art drawn on a 360x640 grid and displayed at 2x | Matches the detail level of the mockup and keeps pixels crisp on common phone widths | A 180x320 grid at 4x: chunkier, less art to draw |
| P13 | Scene files (`.tscn`) have a single designated writer (Claude Sonnet) to prevent merge conflicts. Codex tiers (Astra, Sol, Terra) review and write tests/models without editing `.tscn` files | Scene files merge badly | Shared scene editing with locking |
| P14 | (See D13) The committed demo target is an APK installed on a phone. The Google Play release is deferred/post-MVP | Sideloaded APK avoids store approval delays | Make Play release part of the MVP |
| P15 | Prototype data set (task 0.5): 20 items (8 belongings, the film camera and 11 shop items); two archetypes, Desperate Seller and Bargain Hunter; three market events (Brownout season, Moving season, Mall book sale). Items carry a `belonging` flag. Archetypes carry `intent` and a `buy` or `sell` block | Enough for v0.1 (a seller) and Chapter 1 (buyers), with variety. The other archetypes and content come in later tasks | Other archetypes or item lists in the prototype |

## Resolved questions

| # | Question | Decision / Answer |
|---|---|---|
| Q1 | When is the demo or deadline? | Side project; phased milestones without a hard calendar deadline (D12). |
| Q2 | Is a Google Play listing required or is an Android build enough? | APK only (D13). |
| Q3 | Where is Godot 4.7.2 installed? | `D:\Godot_v4.7.2-stable_win64_console.exe` / `D:\Godot_v4.7.2-stable_win64.exe` (D14). |
| Q4 | Target aspect ratio / phone form factor? | 9:16 portrait (D15). |
| Q5 | Dialogue language? | English (D16). |
| Q6 | Android package name and developer name? | App Name: `MarketFlip`, Developer: `UP Softwares`, Package: `com.upsoftwares.marketflip` (D17). |
