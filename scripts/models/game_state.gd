class_name GameState
extends RefCounted
## The game states and the transitions between them (docs/GAME_FLOW.md
## section 4, docs/M2_CONTRACT.md section 3). Pure rule code: GameManager
## holds the current state and asks can_go() before every change.

enum Id { MENU, STORY, DAY_IDLE, DAY_OPEN, TRADING, DAY_SUMMARY, CHAPTER_FAILED }

## The allowed next states. MENU is reachable from every other state, through
## quit_to_menu() only. STORY and CHAPTER_FAILED are entered from Milestone 5.
const NEXT: Dictionary = {
	Id.MENU: [Id.STORY, Id.DAY_IDLE],
	Id.STORY: [Id.DAY_IDLE, Id.MENU],
	Id.DAY_IDLE: [Id.DAY_OPEN, Id.MENU],
	Id.DAY_OPEN: [Id.TRADING, Id.DAY_SUMMARY, Id.MENU],
	Id.TRADING: [Id.DAY_OPEN, Id.MENU],
	Id.DAY_SUMMARY: [Id.DAY_IDLE, Id.STORY, Id.CHAPTER_FAILED, Id.MENU],
	Id.CHAPTER_FAILED: [Id.DAY_IDLE, Id.MENU],
}


static func can_go(from: Id, to: Id) -> bool:
	return (NEXT.get(from, []) as Array).has(to)
