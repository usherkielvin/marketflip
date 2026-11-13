# MARKETFLIP: instructions for Claude Code

MARKETFLIP is a story-driven 2D pixel-art buy-and-sell simulation for Android (portrait, offline), built in Godot 4.7.2 with typed GDScript.

## Read first

The documents in `docs/` are the source of truth. Read the ones your task touches before writing anything.

| Document | Covers |
|---|---|
| `docs/GAME_DESIGN.md` | Story, loop, customers, negotiation rules, items, economy, finance, chapters |
| `docs/GAME_FLOW.md` | Screens, navigation, game states, customer and trade flow |
| `docs/ARCHITECTURE.md` | Layers, folders, managers, models, scene trees, data and save formats, Android, risks |
| `docs/DESIGN_SYSTEM.md` | Colors, type, theme, reusable UI components, art sizes |
| `docs/ROADMAP.md` | Milestones, tasks, owners, acceptance, cut list |
| `docs/TEST_PLAN.md` | Test catalog, simulation test, manual checklists |
| `docs/DECISIONS.md` | Every decision the owner has made or approved |
| `docs/M2_CONTRACT.md` | Milestone 2 only: game states, manager signatures, day summary, save changes, file owners per wave |
| `AGENTS.md` | Roles and branch rules shared with other agents |

If a task needs something the documents do not decide, stop and ask. Do not invent rules, numbers or story. If the owner changes a decision, update every document that mentions it in the same change.

## Rules that are easy to break

- **Layers.** Scenes and UI scripts display and forward input. Managers own state and rules. Models are pure. Nothing calls upward. A manager never touches a node in a scene.
- **Typed code.** Every variable, parameter, return value and signal parameter is typed.
- **No numbers in code.** Tuning values come from `data/balance.json` and the other data files.
- **Money** is `int` pesos and is shown only through `Money.format`. Convert JSON numbers to `int` on load.
- **Randomness** only through `RngStreams`, seeded from run seed, day and index.
- **Safety rules** always hold: no purchase without enough cash, no trade settled twice, invalid counters ignored, saves survive a reload.
- **Theme only.** No colors or font sizes set on individual nodes. No emoji.
- **Nothing extra.** No plugins beyond the test tool, no network code, no 3D, no physics bodies.

## Workflow

1. Take one task from `docs/ROADMAP.md`. Work on a branch named `m<milestone>/<short-topic>`.
2. Write the tests from `docs/TEST_PLAN.md` first and see them fail.
3. Implement until `tools/check.ps1` passes (headless import, then all tests).
4. Report plainly what was not verified. A passing test run does not prove a screen looks right or works on a phone; list those for the owner to check.
5. Commit only when the owner asks. Never push, publish or upload anything unless asked.

Godot is not on PATH. Use `D:\Godot_v4.7.2-stable_win64_console.exe` for headless and command-line runs (the editor is `D:\Godot_v4.7.2-stable_win64.exe`). When unsure about an engine API, check the current Godot documentation; do not rely on memory of older versions.
