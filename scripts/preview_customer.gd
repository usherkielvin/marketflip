extends PathFollow3D
## Browsing, checkout and departure animation. The session owns the sale rules.
## Edit the parent Path3D curve to change where this customer strolls.

signal display_reached(customer: PathFollow3D, point: Vector3)
signal counter_reached(customer: PathFollow3D)

enum Mode { BROWSING, TO_COUNTER, WAITING, LEAVING, QUEUED }
enum Temperament { EASYGOING, SENSITIVE, FIERY }

@export var walk_speed: float = 1.0
@export var browse_seconds: float = 2.0
@export var stride_phase: float = 0.0
@export var browse_points: PackedVector3Array = PackedVector3Array()
@export var temperament: Temperament = Temperament.EASYGOING
@export_range(0.0, 2.0, 0.05) var reaction_seconds: float = 0.75

var _stops: PackedFloat32Array = PackedFloat32Array()
var _pause_remaining: float = 0.0
var _stride: float = 0.0
var _length: float = 0.0
var _initial_progress: float = 0.0
var _last_stop: float = -1.0
var _queue_index: int = -1
var _queue_target: Vector3
var _exit_curve: Curve3D = null
var _exit_distance: float = 0.0
var _exit_pace: float = 1.0
var _exit_visits: int = 0
var _exit_seed: int = 0
var _reaction_left: float = 0.0
var mode: Mode = Mode.BROWSING

@onready var _art: CharacterAppearance = $Art


func _ready() -> void:
	add_to_group(&"yard_people")
	_exit_seed = RngStreams.new_run_seed()
	var route: Path3D = get_parent() as Path3D
	if route == null or route.curve == null:
		set_process(false)
		return
	_length = route.curve.get_baked_length()
	_initial_progress = progress
	if _length <= 0.0:
		set_process(false)
		return
	for point: Vector3 in browse_points:
		_stops.append(route.curve.get_closest_offset(point))
	_stride = stride_phase


func _process(delta: float) -> void:
	if _reaction_left > 0.0:
		_reaction_left = maxf(0.0, _reaction_left - delta)
		var beat: float = 1.0 - _reaction_left / maxf(0.01, reaction_seconds)
		_art.position.x = sin(beat * 25.0) * 0.045 if _art.mood == CharacterAppearance.Mood.ANGRY else 0.0
		if _art.mood == CharacterAppearance.Mood.HAPPY:
			_art.position.y = sin(beat * PI) * 0.16
		elif _art.mood == CharacterAppearance.Mood.SAD:
			_art.position.y = -sin(beat * PI) * 0.04
		_art.rotation.z = 0.0
		if _reaction_left == 0.0:
			_art.position.x = 0.0
			_art.position.y = 0.0
		return
	if mode == Mode.WAITING or mode == Mode.QUEUED:
		_art.position.y = 0.0
		_art.rotation.z = 0.0
		return
	if mode == Mode.TO_COUNTER or mode == Mode.LEAVING:
		_move_checkout(delta)
		return
	if _pause_remaining > 0.0:
		_pause_remaining = maxf(0.0, _pause_remaining - delta)
		_art.position.y = 0.0
		_art.rotation.z = 0.0
		return
	var old_progress: float = progress
	var distance: float = walk_speed * delta
	var next_progress: float = old_progress + distance
	# Stop exactly at a display instead of overshooting it on a slower frame.
	var nearest_stop: float = INF
	var landed_stop: float = -1.0
	for stop: float in _stops:
		if is_equal_approx(stop, _last_stop):
			continue
		var ahead: float = fposmod(stop - old_progress, _length)
		if ahead > 0.0 and ahead <= distance and ahead < nearest_stop:
			nearest_stop = ahead
			landed_stop = stop
	if nearest_stop < INF:
		next_progress = old_progress + nearest_stop
	var before: Vector3 = position
	progress = next_progress
	if nearest_stop < INF:
		_last_stop = landed_stop
		_pause_remaining = browse_seconds
		display_reached.emit(self, position)
	var movement: Vector3 = position - before
	if absf(movement.x) > 0.0005:
		_art.flip_h = movement.x < 0.0
	_stride += delta * walk_speed * 9.0
	_art.position.y = absf(sin(_stride)) * 0.055
	_art.rotation.z = sin(_stride) * 0.025


func join_checkout(index: int, target: Vector3) -> void:
	if _queue_index == index and mode in [Mode.TO_COUNTER, Mode.WAITING, Mode.QUEUED]:
		return
	_queue_index = index
	_queue_target = get_parent_node_3d().to_local(target)
	mode = Mode.TO_COUNTER
	_pause_remaining = 0.0
	var badge: Label3D = get_node("QueueBadge") as Label3D
	badge.text = str(index + 1)
	badge.show()


func react_to_trade(accepted: bool) -> void:
	if accepted:
		_art.mood = CharacterAppearance.Mood.HAPPY
	else:
		match temperament:
			Temperament.EASYGOING:
				_art.mood = CharacterAppearance.Mood.NEUTRAL
			Temperament.SENSITIVE:
				_art.mood = CharacterAppearance.Mood.SAD
			Temperament.FIERY:
				_art.mood = CharacterAppearance.Mood.ANGRY
	_reaction_left = reaction_seconds


func leave_counter(exits: PackedVector3Array) -> void:
	mode = Mode.LEAVING
	_pause_remaining = 0.0
	_queue_index = -1
	_exit_visits += 1
	var rng: RandomNumberGenerator = RngStreams.for_customer(_exit_seed, _exit_visits, get_index())
	var direction: float = -1.0 if posmod(get_index() + _exit_visits, 2) == 0 else 1.0
	var gate: Vector3 = get_parent_node_3d().to_local(exits[1])
	var sidewalk: Vector3 = get_parent_node_3d().to_local(exits[2])
	var street_edge: Vector3 = get_parent_node_3d().to_local(exits[3])
	var gate_x: float = rng.randf_range(-0.65, 0.65)
	var street_z: float = sidewalk.z + rng.randf_range(-0.15, 0.3)
	var points: PackedVector3Array = PackedVector3Array([
		position,
		Vector3(rng.randf_range(-1.15, 1.15), position.y, lerpf(position.z, gate.z, rng.randf_range(0.16, 0.26))),
		Vector3(rng.randf_range(-1.15, 1.15), position.y, lerpf(position.z, gate.z, 0.55)),
		Vector3(gate_x, position.y, gate.z),
		Vector3(gate_x + direction * rng.randf_range(1.5, 2.5), position.y, street_z),
		Vector3(direction * absf(street_edge.x), position.y, street_z),
	])
	# Layout markers define the gate and sidewalk bounds, not a shared route.
	_exit_curve = Curve3D.new()
	_exit_curve.bake_interval = 0.06
	for index: int in range(points.size()):
		var previous: Vector3 = points[maxi(0, index - 1)]
		var next: Vector3 = points[mini(points.size() - 1, index + 1)]
		var handle_length: float = minf(points[index].distance_to(previous), points[index].distance_to(next)) * 0.28
		var tangent: Vector3 = (next - previous).normalized() * handle_length
		_exit_curve.add_point(points[index], -tangent, tangent)
	_exit_distance = 0.0
	_exit_pace = rng.randf_range(0.85, 1.15)
	get_node("QueueBadge").hide()


func _move_checkout(delta: float) -> void:
	if mode == Mode.LEAVING and _exit_distance >= _exit_curve.get_baked_length():
		# Rejoin the browsing loop only after leaving the visible street.
		progress = 0.0
		mode = Mode.BROWSING
		_last_stop = -1.0
		_art.mood = CharacterAppearance.Mood.NEUTRAL
		return
	var before: Vector3 = global_position
	if mode == Mode.LEAVING:
		_exit_distance = minf(_exit_curve.get_baked_length(), _exit_distance + walk_speed * _exit_pace * delta)
		position = _exit_curve.sample_baked(_exit_distance, true)
	else:
		position = position.move_toward(_queue_target, walk_speed * delta)
	var movement: Vector3 = global_position - before
	if movement.length_squared() > 0.00000001:
		_stride += delta * walk_speed * (_exit_pace if mode == Mode.LEAVING else 1.0) * 9.0
		_art.position.y = absf(sin(_stride)) * 0.055
		_art.rotation.z = sin(_stride) * 0.025
		if absf(movement.x) > 0.0005:
			_art.flip_h = movement.x < 0.0
	else:
		_art.position.y = 0.0
		_art.rotation.z = 0.0
	if mode != Mode.LEAVING and position.distance_to(_queue_target) < 0.01:
		if _queue_index == 0:
			mode = Mode.WAITING
			counter_reached.emit(self)
		else:
			mode = Mode.QUEUED


func restart_browsing() -> void:
	progress = _initial_progress
	mode = Mode.BROWSING
	_pause_remaining = 0.0
	_art.position.y = 0.0
	_art.position.x = 0.0
	_art.rotation.z = 0.0
	_art.mood = CharacterAppearance.Mood.NEUTRAL
	_reaction_left = 0.0
	_last_stop = -1.0
	_queue_index = -1
	_exit_curve = null
	_exit_distance = 0.0
	_exit_visits = 0
	get_node("QueueBadge").hide()
	for stop: float in _stops:
		if absf(stop - progress) < 0.02:
			_last_stop = stop
