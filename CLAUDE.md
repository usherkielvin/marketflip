# MARKETFLIP: Claude instructions

2D pixel-art buy-and-sell sim, Godot 4.7.2, GDScript, Android-first (portrait 720x1280). Read `docs/` first: GAME_DESIGN, GAME_FLOW, ARCHITECTURE, DESIGN_SYSTEM, ROADMAP. Items marked TBD there are undecided: do not invent them, ask.

## Conventions

- Follow the folder layout in `docs/ARCHITECTURE.md`. Managers in `scripts/*_manager.gd`; data in `data/*.json`.
- Rules logic has no node or scene references. Scenes display state and forward input. Managers talk by signals.
- Money is `int` pesos, formatted `₱12,000` through one helper.
- Seedable `RandomNumberGenerator` only. No internet, no generative AI calls. 2D only.
- Nearest-neighbor filtering. Touch-sized controls. Responsive anchors.
- No emoji in UI or code.

## Workflow

- Test first. Run headless: `godot --headless -s addons/gut/gut_cmdln.gd` (Godot executable path is not on PATH; ask the user for it).
- One feature at a time; no bulk scene generation. Commit per task.
- Never edit a `.tscn` another agent is editing; use a branch per phase.
- Say plainly what is not verified (editor look, Android device).
- Do not push to GitHub or publish unless asked.
