class_name ItemDef
extends RefCounted
## One row of data/items.json. Built by DataLoader after validation, so the
## row is known to be complete. Whole numbers arrive from JSON as float and
## are converted to int here.

var id: String = ""
var name: String = ""
var category: String = ""
var base_value: int = 0
var rarity: String = ""
var min_level: int = 1
var belonging: bool = false
var icon: String = ""
var description: String = ""
var defects: Array[String] = []


static func from_dict(row: Dictionary) -> ItemDef:
	var def: ItemDef = ItemDef.new()
	def.id = String(row["id"])
	def.name = String(row["name"])
	def.category = String(row["category"])
	def.base_value = int(row["base_value"])
	def.rarity = String(row["rarity"])
	def.min_level = int(row["min_level"])
	def.belonging = bool(row.get("belonging", false))
	def.icon = String(row["icon"])
	def.description = String(row["description"])
	for defect_id: Variant in row["defects"]:
		def.defects.append(String(defect_id))
	return def
