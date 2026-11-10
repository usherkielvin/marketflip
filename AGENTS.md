# MARKETFLIP: responsibilities for coding agents

This file applies to every agent working in this repository (Claude Code, Codex, and any other). The project rules in `CLAUDE.md` and the documents in `docs/` apply to all agents equally. Read them first.

## Roles

| Role | Who | Responsibilities |
|---|---|---|
| Owner | The human developer | Approves the plan and every decision in `docs/DECISIONS.md`. Installs tools, draws the art in Aseprite, plays every milestone in the editor and on a phone, merges to `main` |
| Planner | Claude Fable | Keeps the documents in `docs/` complete and consistent. Called back when a decision changes or a milestone needs detailed planning |
| Lead developer | Claude Opus | Foundation and systems architecture: project settings, managers (`scripts/*.gd`), models, save system, wiring, Android export. Tasks marked **O** in the roadmap |
| Feature developer | Claude Sonnet | Screens (`scenes/**`), UI components (`scripts/ui/**`), actors (`scripts/actors/**`), animations, menus. Sole designated writer for scene (`.tscn`) files. Tasks marked **S** in the roadmap |
| Data author | Claude Haiku | JSON content: items, customer types, events, dialogue lines. Tasks marked **H** in the roadmap |
| Reviewer & 2nd Dev (Architecture) | Codex Astra | High-reasoning deep review of architecture, system integrity, save state safety, and complex algorithms |
| Reviewer & 2nd Dev (Feature Support) | Codex Sol | Secondary code review, bug fix proposals, and model implementation when assigned |
| Reviewer & 2nd Dev (QA & Tests) | Codex Terra | Primary reviewer for finished tasks, adversarial tests (`test/**`), test runner, and `balance.json` tuning. Tasks marked **X** in the roadmap |

## Who may edit what

| Path | Claude Code (Opus / Sonnet / Haiku) | Codex (Astra / Sol / Terra) |
|---|---|---|
| `scenes/**` (`.tscn`) | Yes (Sonnet is sole designated writer) | No. Describe needed changes in review |
| `scripts/ui/**`, `scripts/actors/**` | Yes (Sonnet) | Review only |
| `scripts/*.gd` (managers) | Yes (Opus) | Small fixes found in review by Astra/Sol on review branch |
| `scripts/models/**` | Yes (Opus) | Yes, when roadmap assigns the task |
| `test/**` | Yes (Opus/Sonnet component tests) | Yes (Terra primary author for adversarial/QA tests) |
| `data/**` | Yes (Haiku content author) | Terra tunes `balance.json`; other files via review |
| `docs/**` | Yes (Fable/Opus with owner approval) | Suggest in review |
| `project.godot`, `android/**` | Yes (Opus) | Review only |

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
