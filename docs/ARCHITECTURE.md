# MARKETFLIP: Architecture

> DRAFT. Names follow the user's folder layout. **TBD** items go to the Fable planning pass.

## Tech stack

| Component | Choice |
|---|---|
| Engine | Godot 4.7.2 |
| Language | GDScript |
| Renderer | Compatibility (GL) |
| Maps | TileMapLayer (if top-down; **TBD**) |
| Character animation | AnimatedSprite2D |
| UI and dialogue | Control nodes |
| Customer AI | Finite-state machines |
| Market simulation | Custom GDScript |
| Saves | JSON in `user://` |
| Audio | AudioStreamPlayer |
| Pixel art | Aseprite (user-made; placeholders until then) |
| Android | Android SDK + Gradle, export preset in `android/` |
| Tests | GUT 9.x headless (**TBD**: confirm tool) |
| VCS | Git (local); GitHub remote **TBD** |

## Mobile settings

Portrait 9:16, design resolution 720x1280, nearest-neighbor filtering, 2D physics only (no 3D), 60 FPS target tested on real devices, minimal lighting, no internet, sprite sheets and reusable scenes, responsive UI (`canvas_items` stretch, `expand` aspect, Control anchors). Touch targets sized for fingers.

## Folder layout

```
MARKETFLIP/
├── project.godot
├── scenes/      main_menu, garage_sale, customer, trade_dialog, inventory, daily_summary (.tscn)
├── scripts/     game_manager, customer_manager, trading_manager, inventory_manager,
│                economy_manager, finance_manager, save_manager (.gd); story_manager TBD
├── data/        items.json, customer_types.json, market_events.json
├── assets/      characters, items, environments, ui, audio
├── test/unit/   GUT tests
├── android/     export preset and build notes
└── docs/        design documents
```

## Systems

| System | Responsibility | Priority |
|---|---|---|
| Game Manager | Day, time, game state, progression | Core |
| Customer Manager | NPC spawning, movement, behavior | Core |
| Trading Manager | Offers, counteroffers, transactions | Core |
| Inventory Manager | Item ownership, condition, pricing | Core |
| Economy Manager | Market value, supply and demand, events | Core |
| Finance Manager | Cash, profit, expenses, medical bills | Core |
| Save Manager | Save and resume | Core |
| Story Manager | Dialogue, goals, narrative events | Core (file TBD) |
| Store Upgrade Manager | Shop improvements, unlocks | Later |
| Achievements | Extra challenges | Optional, skipped |

## Conventions

- Managers are autoloads that communicate by signals, not by reaching into each other's internals. **TBD:** exact signal list (for example `cash_changed`, `day_started`, `day_ended`, `deal_settled`).
- Rules logic (negotiation, pricing, market drift, validation) must not reference nodes or scenes, so it is testable headless. Scenes only display state and forward input.
- All randomness uses a seedable `RandomNumberGenerator` owned by the manager, so tests are deterministic.
- Money is `int` pesos. Formatting goes through one helper.
- Data (items, customer types, market events) lives in JSON under `data/`; loaded once by the owning manager. Tuning numbers belong there, not in code.

## Save format

`user://save.json`, with `version`, `cash`, `day`, `chapter`, inventory entries, market state, finance state. Missing, corrupt, or unknown-version files fall back to a new run without crashing. v0.1 acceptance depends on this.

## Testing

Each task ships with a headless test: `godot --headless -s addons/gut/gut_cmdln.gd`. Required early tests: cannot buy without enough cash; purchase never processed twice; counteroffers follow valid rules; cash and inventory survive save/reload. Manual checks in the Godot editor and on an Android phone cover look and feel.

## Open architecture questions

Side view vs top-down; Story Manager and intro placement; exact signal contracts; negotiation and market formulas; whether Android export is APK-only or Play Console.
