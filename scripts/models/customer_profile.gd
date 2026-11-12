class_name CustomerProfile
extends RefCounted
## One generated customer. Never saved: it is rebuilt from the run seed, the
## day and the customer's index (docs/ARCHITECTURE.md section 6).

const INTENT_SELL: String = "sell"
const INTENT_BUY: String = "buy"

var trade_id: String = ""
var archetype_id: String = ""
var display_name: String = ""
var intent: String = INTENT_SELL
## The item the customer brings (selling) or wants (buying).
var item: ItemInstance = null
## The customer's first price: the ask when selling, the offer when buying.
var opening_price: int = 0
## Hidden. The lowest a seller accepts or the most a buyer pays.
var limit: int = 0
var patience: int = 0
var concession: float = 0.0
var budget: int = 0
## Buyers only: what the item is worth to them, nice(true value x want factor).
var willing: int = 0
var sprite: String = ""
## Line lists by kind ("greet", "insulted", "far", "close", "deal", "walk").
var lines: Dictionary = {}
## Seller factors against apparent value, kept so an inspection can recompute
## the ask and the limit from the true value.
var ask_factor: float = 0.0
var limit_factor: float = 0.0
## Rolled once so the same customer always says the same lines.
var line_offset: int = 0


## The customer's line of the given kind. `turn` varies the choice during one trade.
func line(kind: String, turn: int = 0) -> String:
	var list: Array = lines.get(kind, []) as Array
	if list.is_empty():
		return ""
	return String(list[posmod(line_offset + turn, list.size())])
