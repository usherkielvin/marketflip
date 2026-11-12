extends SceneTree
## Writes flat-coloured placeholder art at the final sizes and under the final
## file names (docs/DESIGN_SYSTEM.md section 9), so real Aseprite art can be
## dropped in later with no scene changes.
##
## Run from the project folder, then import:
##   godot --headless --path . --script res://tools/make_placeholders.gd
##   godot --headless --path . --import
##
## A file that already exists is never replaced: real art lives under the same
## names (docs/DECISIONS.md, D19), so the tool only fills in what is missing
## and prints every file it skipped. User arguments, after a lone `--`:
##   --overwrite   replace existing files too. This destroys real art.
##   --out=DIR     write under DIR instead of res://assets, for a dry run in a
##                 scratch folder, e.g. --out=user://placeholder_test

const FRAME: Vector2i = Vector2i(48, 64)
## Rows of a character sheet, top to bottom, with their frame counts. The
## same layout is read by scripts/actors/customer_actor.gd.
const SHEET_ROWS: Array[Dictionary] = [
	{"name": "walk", "frames": 6},
	{"name": "idle", "frames": 4},
	{"name": "talk", "frames": 4},
	{"name": "happy", "frames": 4},
	{"name": "annoyed", "frames": 4},
]
const SHEET_COLUMNS: int = 6
const ITEM_ICON: int = 32
const UI_ICON: int = 24
const TRIANGLE_SLICES: int = 12
const TRIANGLE_INSET: int = 6

const WOOD_DARK: Color = Color("5a3a22")
const WOOD_MID: Color = Color("8b5a2b")
const WOOD_LIGHT: Color = Color("c99a5b")
const CREAM: Color = Color("f6e7c8")
const INK: Color = Color("3b2a1a")
const PAPER: Color = Color("fff6e0")
const POSITIVE: Color = Color("3fa34d")
const NEGATIVE: Color = Color("d64541")
const ACTION: Color = Color("3b82c4")
const HIGHLIGHT: Color = Color("f2c94c")
const SKY: Color = Color("f4d9a0")
const WALL: Color = Color("e2b877")
const GROUND: Color = Color("b98a56")
const SKIN: Color = Color("d9a066")
const CLEAR: Color = Color(0, 0, 0, 0)

const ASSETS_ROOT: String = "res://assets"
const ARG_OVERWRITE: String = "--overwrite"
const ARG_OUT: String = "--out="

var _overwrite: bool = false
var _root: String = ASSETS_ROOT
var _written: int = 0
var _skipped: PackedStringArray = PackedStringArray()

const CATEGORY_COLORS: Dictionary = {
	"electronics": Color("3b82c4"),
	"appliances": Color("3fa34d"),
	"books_media": Color("d64541"),
	"home_goods": Color("f2c94c"),
	"collectibles": Color("9b59b6"),
}


func _init() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == ARG_OVERWRITE:
			_overwrite = true
		elif arg.begins_with(ARG_OUT):
			_root = arg.trim_prefix(ARG_OUT).trim_suffix("/")
		else:
			printerr("make_placeholders: unknown argument %s" % arg)
			quit(1)
			return
	_make_dirs()
	_background()
	_stall()
	_foreground()
	_shopkeeper()
	_character_sheet("customer_a", ACTION)
	_character_sheet("customer_b", POSITIVE)
	_item_icons()
	_ui_icons()
	for path: String in _skipped:
		print("make_placeholders: skipped %s (already exists)" % path)
	print("make_placeholders: done, %d written, %d skipped" % [_written, _skipped.size()])
	quit(0)


func _make_dirs() -> void:
	for dir: String in ["environments", "characters", "items", "ui/icons"]:
		DirAccess.make_dir_recursive_absolute(_root.path_join(dir))


func _new(width: int, height: int, fill: Color = CLEAR) -> Image:
	var image: Image = Image.create_empty(width, height, false, Image.FORMAT_RGBA8)
	image.fill(fill)
	return image


## `path` names the final asset under res://assets; it is written under the
## chosen root, and only when nothing is there yet or --overwrite was given.
func _save(image: Image, path: String) -> void:
	var target: String = _root + path.trim_prefix(ASSETS_ROOT)
	if FileAccess.file_exists(target) and not _overwrite:
		_skipped.append(target)
		return
	var error: Error = image.save_png(target)
	if error != OK:
		printerr("make_placeholders: could not write %s (error %d)" % [target, error])
		return
	_written += 1


func _background() -> void:
	var image: Image = _new(360, 880, SKY)
	image.fill_rect(Rect2i(0, 30, 360, 140), WALL)
	image.fill_rect(Rect2i(0, 166, 360, 4), WOOD_MID)
	image.fill_rect(Rect2i(0, 170, 360, 710), GROUND)
	# A garage door outline on the wall.
	image.fill_rect(Rect2i(20, 46, 110, 120), WOOD_LIGHT)
	image.fill_rect(Rect2i(26, 52, 98, 114), CREAM)
	_save(image, "res://assets/environments/garage_background.png")


func _stall() -> void:
	var image: Image = _new(200, 180)
	# Striped awning.
	for stripe: int in 10:
		image.fill_rect(Rect2i(stripe * 20, 0, 20, 34), NEGATIVE if stripe % 2 == 0 else PAPER)
	image.fill_rect(Rect2i(0, 34, 200, 4), WOOD_DARK)
	# Posts.
	image.fill_rect(Rect2i(4, 38, 8, 142), WOOD_DARK)
	image.fill_rect(Rect2i(188, 38, 8, 142), WOOD_DARK)
	# Counter.
	image.fill_rect(Rect2i(0, 112, 200, 10), WOOD_LIGHT)
	image.fill_rect(Rect2i(0, 122, 200, 58), WOOD_MID)
	image.fill_rect(Rect2i(0, 176, 200, 4), WOOD_DARK)
	_save(image, "res://assets/environments/garage_stall.png")


func _foreground() -> void:
	var image: Image = _new(360, 60)
	# Two potted plants at the edges.
	for x: int in [8, 318]:
		image.fill_rect(Rect2i(x + 6, 0, 22, 30), POSITIVE)
		image.fill_rect(Rect2i(x, 30, 34, 30), WOOD_DARK)
	_save(image, "res://assets/environments/garage_foreground.png")


func _shopkeeper() -> void:
	var image: Image = _new(FRAME.x, FRAME.y)
	_draw_person(image, Vector2i.ZERO, HIGHLIGHT, 0, 0, CLEAR)
	_save(image, "res://assets/characters/shopkeeper.png")


func _character_sheet(file_name: String, shirt: Color) -> void:
	var image: Image = _new(FRAME.x * SHEET_COLUMNS, FRAME.y * SHEET_ROWS.size())
	for row: int in SHEET_ROWS.size():
		var animation: String = SHEET_ROWS[row]["name"]
		for frame: int in int(SHEET_ROWS[row]["frames"]):
			var origin: Vector2i = Vector2i(frame * FRAME.x, row * FRAME.y)
			var bob: int = frame % 2
			var stride: int = 0
			var mark: Color = CLEAR
			match animation:
				"walk":
					stride = [-4, -2, 0, 4, 2, 0][frame]
				"talk":
					mark = PAPER if frame % 2 == 0 else CLEAR
				"happy":
					mark = POSITIVE
				"annoyed":
					mark = NEGATIVE
			_draw_person(image, origin, shirt, bob, stride, mark)
	_save(image, "res://assets/characters/%s.png" % file_name)


## A blocky figure facing right, standing on the bottom edge of its frame.
func _draw_person(image: Image, origin: Vector2i, shirt: Color, bob: int, stride: int, mark: Color) -> void:
	var x: int = origin.x
	var y: int = origin.y + bob
	image.fill_rect(Rect2i(x + 16, y + 10, 16, 14), SKIN)
	image.fill_rect(Rect2i(x + 16, y + 8, 16, 5), INK)
	image.fill_rect(Rect2i(x + 27, y + 15, 2, 3), INK)
	image.fill_rect(Rect2i(x + 13, y + 24, 22, 22), shirt)
	image.fill_rect(Rect2i(x + 15 + stride, origin.y + 46, 7, 18), WOOD_DARK)
	image.fill_rect(Rect2i(x + 26 - stride, origin.y + 46, 7, 18), WOOD_DARK)
	if mark.a > 0.0:
		image.fill_rect(Rect2i(x + 36, y + 2, 8, 8), mark)


func _item_icons() -> void:
	var text: String = FileAccess.get_file_as_string("res://data/items.json")
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		printerr("make_placeholders: could not read data/items.json")
		return
	var root: Dictionary = parsed
	for row: Dictionary in root["items"]:
		var image: Image = _new(ITEM_ICON, ITEM_ICON)
		var color: Color = CATEGORY_COLORS.get(row["category"], WOOD_LIGHT)
		image.fill_rect(Rect2i(2, 6, 28, 22), INK)
		image.fill_rect(Rect2i(4, 8, 24, 18), color)
		image.fill_rect(Rect2i(12, 12, 8, 8), PAPER)
		image.fill_rect(Rect2i(6, 3, 8, 3), INK)
		_save(image, String(row["icon"]))


func _ui_icons() -> void:
	_save(_triangle(Vector2i(-1, 0), PAPER), "res://assets/ui/icons/icon_arrow_left.png")
	_save(_triangle(Vector2i(1, 0), PAPER), "res://assets/ui/icons/icon_arrow_right.png")
	_save(_triangle(Vector2i(0, -1), POSITIVE), "res://assets/ui/icons/icon_trend_up.png")
	_save(_triangle(Vector2i(0, 1), NEGATIVE), "res://assets/ui/icons/icon_trend_down.png")
	var flat: Image = _new(UI_ICON, UI_ICON)
	flat.fill_rect(Rect2i(3, 10, 18, 4), INK)
	_save(flat, "res://assets/ui/icons/icon_trend_flat.png")
	var cash: Image = _new(UI_ICON, UI_ICON)
	cash.fill_rect(Rect2i(2, 6, 20, 12), POSITIVE)
	cash.fill_rect(Rect2i(9, 9, 6, 6), PAPER)
	_save(cash, "res://assets/ui/icons/icon_cash.png")
	var day: Image = _new(UI_ICON, UI_ICON)
	day.fill_rect(Rect2i(3, 4, 18, 17), PAPER)
	day.fill_rect(Rect2i(3, 4, 18, 5), NEGATIVE)
	_save(day, "res://assets/ui/icons/icon_day.png")
	var inspect: Image = _new(UI_ICON, UI_ICON)
	inspect.fill_rect(Rect2i(3, 3, 12, 12), PAPER)
	inspect.fill_rect(Rect2i(6, 6, 6, 6), ACTION)
	inspect.fill_rect(Rect2i(14, 14, 7, 7), PAPER)
	_save(inspect, "res://assets/ui/icons/icon_inspect.png")


## A filled triangle pointing along `direction`.
func _triangle(direction: Vector2i, color: Color) -> Image:
	var image: Image = _new(UI_ICON, UI_ICON)
	# Slice 0 is the tip, the last slice is the base.
	for slice: int in TRIANGLE_SLICES:
		var length: int = (slice + 1) * 2
		var start: int = TRIANGLE_SLICES - 1 - slice
		var near: int = TRIANGLE_INSET + slice
		var far: int = UI_ICON - 1 - near
		if direction.x > 0:
			image.fill_rect(Rect2i(far, start, 1, length), color)
		elif direction.x < 0:
			image.fill_rect(Rect2i(near, start, 1, length), color)
		elif direction.y < 0:
			image.fill_rect(Rect2i(start, near, length, 1), color)
		else:
			image.fill_rect(Rect2i(start, far, length, 1), color)
	return image
