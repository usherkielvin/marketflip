# MARKETFLIP: responsibilities for coding agents

This file applies to every agent working in this repository. The project rules in `CLAUDE.md` and the documents in `docs/` apply to all agents equally. Read them first.

## Roles

| Role | Who | Responsibilities |
|---|---|---|
| Owner | The human developer | Approves the plan and every decision in `docs/DECISIONS.md`. Installs tools, draws the art in Aseprite, plays every milestone in the editor and on a phone, merges to `main` |
| Planner / Lead Architect | Astra (Codex Astra) | Foundation and systems architecture: project settings, managers (`scripts/*.gd`), models, save system, wiring, Android export. Tasks marked **O** / **A** in the roadmap |
| Feature & UI Developer | Sol (Codex Sol) | Screens (`scenes/**`), UI components (`scripts/ui/**`), actors (`scripts/actors/**`), animations, menus. Sole designated writer for scene (`.tscn`) files. Tasks marked **S** in the roadmap |
| Reviewer, QA & Data Author | Terra (Codex Terra) | Quality assurance & content: independent review of finished tasks, adversarial tests (`test/**`), simulation bots, `balance.json` tuning, JSON content (items, customer types, events, dialogue lines). Tasks marked **X** and **H** in the roadmap |

## Who may edit what

| Path | Astra (Systems) | Sol (Features & UI) | Terra (QA, Tests & Data) |
|---|---|---|---|
| `scenes/**` (`.tscn`) | No | Yes (Sole designated writer) | Review only |
| `scripts/ui/**`, `scripts/actors/**` | Advisory / Review | Yes | Review only |
| `scripts/*.gd` (managers) | Yes | Signal hooks / Review | Small fixes found in review, on review branch |
| `scripts/models/**` | Yes | Yes, when assigned | Test helpers / Review |
| `test/**` | Yes | Component tests | Primary author (adversarial & unit tests) |
| `data/**` | Schema approval | No | Yes (`balance.json` tuning, items/events JSON) |
| `docs/**` | Architecture/planning | Suggest in review | Suggest in review |
| `project.godot`, `android/**` | Yes | Settings as needed | Review only |

Two agents never edit the same file at the same time. Scene files (`.tscn`) and `project.godot` have exactly one writer.

## Branches

- `main` always passes `tools/check.ps1`.
- One branch per roadmap task: `m1/trade-dialog`, `m1/review-trading` and so on.
- A task branch is merged only after its tests pass and its review is answered. The owner does the merge.
- Review branches contain tests and small fixes only. Larger changes go back to the task's author as comments.

## What "done" means for a task

1. The tests named for the task in `docs/TEST_PLAN.md` exist, were seen failing first, and pass.
2. `tools/check.ps1` passes: the project imports headless with no errors and every test is green.
3. The handoff note lists what changed, what was not verified automatically, and exact steps for the owner's manual check.
4. The reviewer has gone through the checklist in `docs/TEST_PLAN.md` section 5.

## What reviewers look for

- Rule code that reaches into scenes, or scenes that change state directly.
- Hard-coded tuning numbers, untyped declarations, floats used for money.
- Any way to buy without cash, settle a trade twice, send an invalid counter, or lose data across a save and reload.
- Code written for an older Godot version.
- Claims that something works without a test or a manual check behind it.
