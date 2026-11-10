# MARKETFLIP: Agent instructions

Shared by every coding agent (Claude, Codex, others). Read `CLAUDE.md` and `docs/` first; they apply equally. TBD items in the docs are undecided: ask, do not invent.

## Roles (proposed)

| Stage | Agent | Work |
|---|---|---|
| Plan | Fable | design, architecture, UI flow, milestones |
| Foundation | Opus | scenes, reusable components, managers |
| Screens | Sonnet | trading UI, inventory, customers, menus |
| Review | Codex (if used) | bugs, transaction tests, save/load, Android behavior |
| Run | Godot, human | visual check, profiling, export, phone test |
| Small tasks | Haiku | JSON data, repetitive edits |

## Rules

- Never two agents on the same scene at once. Separate branch or worktree per phase; review before merge.
- Every change comes with a passing headless test.
- Reviewers verify: no buy without cash, no double-processing, valid counteroffers, save/reload integrity.
- Passing tests is not proof the UI looks right or runs on a phone: flag those for manual checks.
