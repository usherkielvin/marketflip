class_name OfferStepper
extends HBoxContainer
## Left and right arrows around the player's offer. The value always stays
## inside the range and on the step grid. Holding an arrow repeats the step
## and speeds up.

signal value_changed(price: int)

const HOLD_DELAY: float = 0.4
const REPEAT_INTERVAL: float = 0.08
## After this many repeats in one hold, each repeat moves this many steps.
const FAST_AFTER_REPEATS: int = 8
const FAST_STEPS: int = 5

var _min: int = 0
var _max: int = 0
var _step: int = 1
var _value: int = 0
var _hold_direction: int = 0
var _repeats: int = 0

@onready var _down: Button = %Down
@onready var _up: Button = %Up
@onready var _price: PesoLabel = %Price
@onready var _timer: Timer = %HoldTimer


func _ready() -> void:
	_down.button_down.connect(_on_hold_started.bind(-1))
	_up.button_down.connect(_on_hold_started.bind(1))
	_down.button_up.connect(_on_hold_ended)
	_up.button_up.connect(_on_hold_ended)
	_timer.timeout.connect(_on_hold_tick)
	_refresh()


## Sets the allowed offers. An empty range (max below min) disables the stepper.
func set_range(min_price: int, max_price: int, step: int) -> void:
	_min = min_price
	_max = max_price
	_step = maxi(1, step)
	set_value(_value)


## Moves to the nearest allowed offer. Emits value_changed when the value moves.
func set_value(price: int) -> void:
	var allowed: int = _snap(price)
	var changed: bool = allowed != _value
	_value = allowed
	_refresh()
	if changed:
		value_changed.emit(_value)


func value() -> int:
	return _value


func is_usable() -> bool:
	return _max >= _min and _min > 0


func _snap(price: int) -> int:
	if not is_usable():
		return 0
	var clamped: int = clampi(price, _min, _max)
	return _min + roundi(float(clamped - _min) / float(_step)) * _step


func _refresh() -> void:
	if not is_node_ready():
		return
	_price.set_amount(_value)
	_down.disabled = not is_usable() or _value <= _min
	_up.disabled = not is_usable() or _value >= _max


func _on_hold_started(direction: int) -> void:
	SoundService.play_click()
	_hold_direction = direction
	_repeats = 0
	set_value(_value + direction * _step)
	_timer.start(HOLD_DELAY)


func _on_hold_tick() -> void:
	SoundService.play_click()
	_repeats += 1
	var steps: int = FAST_STEPS if _repeats > FAST_AFTER_REPEATS else 1
	set_value(_value + _hold_direction * steps * _step)
	_timer.start(REPEAT_INTERVAL)


func _on_hold_ended() -> void:
	_hold_direction = 0
	_timer.stop()
