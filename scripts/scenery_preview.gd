extends Node3D
## Playable yard sale. Layout is authored in .tscn; the session owns sale state.
## Run scenes/previews/garage_sale_25d.tscn with F6.

@export_range(0.0, 6.0, 0.1) var road_pan_distance: float = 3.0
@export_range(0.0, 8.0, 0.1) var zoom_out_degrees: float = 4.0
@export_range(1.0, 20.0, 0.5) var zoom_response: float = 9.0

const ZOOM_STEP: float = 0.12
const PINCH_SENSITIVITY: float = 1.5

var _initial_fov: float
var _zoom_target: float = 0.0
var _zoom_blend: float = 0.0
var _touches: Dictionary[int, Vector2] = {}
var _pinch_distance: float = 0.0
var session: YardSaleSession
var _catalog: Array[Dictionary] = []
var _active_customer: PathFollow3D = null
var _last_message: String = "Customers are browsing. An offer will arrive at the counter."
var _textures: Dictionary[String, Texture2D] = {}
var _selected_slot: String = ""
var _initial_rig_position: Vector3

@onready var _rig: Node3D = $CameraRig
@onready var _camera: Camera3D = $CameraRig/Camera3D
@onready var _hud: Control = $PreviewUI/SaleHUD
@onready var _cash_label: Label = $PreviewUI/SaleHUD/Top/Margin/Layout/Stats/Cash
@onready var _stock_label: Label = $PreviewUI/SaleHUD/Top/Margin/Layout/Stats/Stock
@onready var _status_label: Label = $PreviewUI/SaleHUD/Top/Margin/Layout/Status
@onready var _offer_panel: PanelContainer = $PreviewUI/SaleHUD/OfferPanel
@onready var _offer_title: Label = $PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Title
@onready var _item_name: Label = $PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Item/Details/Name
@onready var _asking_price: Label = $PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Item/Details/Asking
@onready var _offer_icon: TextureRect = $PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Item/Icon
@onready var _offer_price: Label = $PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Offer
@onready var _accept_button: Button = $PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Actions/Accept
@onready var _stock_panel: PanelContainer = $PreviewUI/SaleHUD/StockPanel
@onready var _stock_choices: GridContainer = $PreviewUI/SaleHUD/StockPanel/Margin/Layout/Scroll/Choices


func _ready() -> void:
	_initial_fov = _camera.fov
	_initial_rig_position = _rig.position
	get_viewport().msaa_3d = Viewport.MSAA_4X
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/yard_demo.json"))
	for row: Dictionary in data["items"]:
		_catalog.append(row)
		_textures[String(row["uid"])] = ($DisplayTables.get_node(String(row["node"])) as Sprite3D).texture
		_stock_choices.get_node(String(row["uid"])).pressed.connect(_place_item.bind(String(row["uid"])))
	for button: Node in $PreviewUI/SaleHUD/SlotButtons.get_children():
		button.pressed.connect(open_table_stock.bind(String(button.get_meta("table"))))
	$PreviewUI/SaleHUD/StockPanel/Margin/Layout/Header/Close.pressed.connect(_close_stock)
	$PreviewUI/SaleHUD/Top/Margin/Layout/Header/Restart.pressed.connect(restart_day)
	_accept_button.pressed.connect(accept_offer)
	$PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Actions/Decline.pressed.connect(decline_offer)
	for customer: Node in $CustomerRoutes/BrowsingLoop.get_children():
		customer.connect("display_reached", _on_display_reached)
		customer.connect("counter_reached", _on_counter_reached)
	restart_day()


func restart_day() -> void:
	if session != null:
		session.changed.disconnect(_refresh_sale)
	var rules: Dictionary = DataLoader.shared().balance
	session = YardSaleSession.new(_catalog, int(rules["start"]["cash"]), float(rules["negotiation"]["offer_start_share"]))
	session.changed.connect(_refresh_sale)
	_active_customer = null
	_close_stock()
	_last_message = "Tap a + on a table to place a belonging. Customers enter from the sidewalk."
	for customer: Node in $CustomerRoutes/BrowsingLoop.get_children():
		customer.call("restart_browsing")
		customer.get_node("HeldItem").hide()
	_refresh_sale()
	_show_portrait($Characters/Shopkeeper as CharacterAppearance)


func _on_display_reached(customer: PathFollow3D, point: Vector3) -> void:
	if session.queue_index(String(customer.name)) >= 0 or absf(point.x) < 0.5:
		return
	# Choose a remaining item from the table this customer actually stopped at.
	for slot: Dictionary in _catalog:
		var uid: String = session.displayed_uid(String(slot["node"]))
		if uid.is_empty() or not session.customer_for_item(uid).is_empty():
			continue
		var row: Dictionary = session.item(uid)
		var item_art: Sprite3D = $DisplayTables.get_node(String(slot["node"])) as Sprite3D
		var table: Node3D = item_art.get_parent() as Node3D
		if signf(table.position.x) != signf(point.x) or absf(table.position.z - point.z) > 0.35:
			continue
		_last_message = "%s picked %s and is coming to the counter." % [customer.name, row["name"]]
		if session.reserve(String(customer.name), uid):
			var held: Sprite3D = customer.get_node("HeldItem") as Sprite3D
			held.texture = item_art.texture
			held.show()
			_sync_checkout_line()
		return
	var last_table: Node3D = $DisplayTables.get_child($DisplayTables.get_child_count() - 1) as Node3D
	if point.x > 0.0 and absf(point.z - last_table.position.z) < 0.35:
		_leave_to_street(customer)


func _on_counter_reached(customer: PathFollow3D) -> void:
	if session.queue_index(String(customer.name)) == 0:
		_active_customer = customer
		_close_stock()
		session.present_offer(String(customer.name))


func _sync_checkout_line() -> void:
	var line: Array[String] = session.checkout_line()
	for index: int in range(line.size()):
		var customer: Node = $CustomerRoutes/BrowsingLoop.get_node(line[index])
		var marker: Node3D = $CheckoutLine.get_child(index) as Node3D
		customer.call("join_checkout", index, marker.global_position)


func accept_offer() -> void:
	if not session.awaiting_decision:
		return
	var row: Dictionary = session.item(session.reserved_uid)
	_last_message = "Sold %s to %s for %s." % [row["name"], session.customer_name, Money.format(session.offer)]
	if session.accept():
		_react_customer(true)
		_finish_customer()


func decline_offer() -> void:
	if not session.awaiting_decision:
		return
	_last_message = "%s left. The item is still for sale." % session.customer_name
	if session.decline():
		_react_customer(false)
		_finish_customer()


func _react_customer(accepted: bool) -> void:
	if _active_customer == null:
		return
	_active_customer.call("react_to_trade", accepted)
	var art: CharacterAppearance = _active_customer.get_node("Art") as CharacterAppearance
	_show_portrait(art)
	if not accepted:
		var mood_name: String = ["calm", "happy", "sad", "angry"][int(art.mood)]
		_last_message = "%s looks %s. The item is still for sale." % [_active_customer.name, mood_name]


func _show_portrait(art: CharacterAppearance) -> void:
	var body: AtlasTexture = AtlasTexture.new()
	body.atlas = art.texture
	body.region = Rect2(40, 16, 160, 160)
	var face: AtlasTexture = AtlasTexture.new()
	face.atlas = art.expression_texture()
	face.region = body.region
	$PreviewUI/SaleHUD/Top/Margin/Layout/Header/Portrait/Body.texture = body
	$PreviewUI/SaleHUD/Top/Margin/Layout/Header/Portrait/Face.texture = face


func _finish_customer() -> void:
	if _active_customer != null:
		_active_customer.get_node("HeldItem").hide()
		_leave_to_street(_active_customer)
		_active_customer = null
	_sync_checkout_line()
	_refresh_sale()


func _leave_to_street(customer: PathFollow3D) -> void:
	var exits: PackedVector3Array = PackedVector3Array()
	for marker: Node3D in $CheckoutExit.get_children():
		exits.append(marker.global_position)
	customer.call("leave_counter", exits)


func _refresh_sale() -> void:
	_cash_label.text = "Cash  " + Money.format(session.cash)
	_stock_label.text = "%d placed / %d sold" % [session.displayed_count(), session.sold_count]
	_status_label.text = _last_message if session.remaining() > 0 else "Sold out! Restart the day for more belongings."
	if session.remaining() > 0 and session.displayed_count() == 0:
		_status_label.text = "Tap a + to stock a table. %d belongings in storage." % session.remaining()
	_offer_panel.visible = session.awaiting_decision
	_accept_button.disabled = not session.awaiting_decision
	for slot: Dictionary in _catalog:
		var art: Sprite3D = $DisplayTables.get_node(String(slot["node"])) as Sprite3D
		var uid: String = session.displayed_uid(String(slot["node"]))
		art.visible = not uid.is_empty()
		if not uid.is_empty():
			art.texture = _textures[uid]
		art.modulate.a = 0.35 if not session.customer_for_item(uid).is_empty() else 1.0
	for row: Dictionary in _catalog:
		var choice: Button = _stock_choices.get_node(String(row["uid"])) as Button
		choice.disabled = not session.has_item(String(row["uid"])) or session.is_displayed(String(row["uid"]))
		choice.text = "%s\n%s" % [row["name"], Money.format(int(row["asking_price"]))]
	if session.awaiting_decision:
		if _active_customer != null:
			_show_portrait(_active_customer.get_node("Art") as CharacterAppearance)
		var row: Dictionary = session.item(session.reserved_uid)
		_offer_title.text = "%s is at your counter" % session.customer_name
		_item_name.text = String(row["name"])
		_asking_price.text = "Your price: " + Money.format(int(row["asking_price"]))
		_offer_price.text = "Offers " + Money.format(session.offer)
		_offer_icon.texture = _textures[session.reserved_uid]
		var waiting: int = maxi(0, session.checkout_line().size() - 1)
		_status_label.text = "Accept or decline. %d waiting in line." % waiting if waiting > 0 else "Accept the offer or keep your item. There is no time limit."
	_update_slot_buttons()


func open_table_stock(table_name: String) -> void:
	if session.awaiting_decision:
		return
	for slot: Dictionary in _catalog:
		var slot_id: String = String(slot["node"])
		if slot_id.get_slice("/", 0) == table_name and session.displayed_uid(slot_id).is_empty():
			_selected_slot = slot_id
			_stock_panel.show()
			_update_slot_buttons()
			return


func _place_item(uid: String) -> void:
	if _selected_slot.is_empty():
		return
	var row: Dictionary = session.item(uid)
	if row.is_empty():
		return
	_last_message = "%s is on display. A passing customer may stop to browse." % row["name"]
	if session.place_item(_selected_slot, uid):
		_close_stock()
		_update_slot_buttons()


func _close_stock() -> void:
	_stock_panel.hide()
	_selected_slot = ""


func _update_slot_buttons() -> void:
	for child: Node in $PreviewUI/SaleHUD/SlotButtons.get_children():
		var button: Button = child as Button
		var table_name: String = String(button.get_meta("table"))
		var center: Vector3 = Vector3.ZERO
		var empty_count: int = 0
		for slot: Dictionary in _catalog:
			var slot_id: String = String(slot["node"])
			if slot_id.get_slice("/", 0) == table_name and session.displayed_uid(slot_id).is_empty():
				center += ($DisplayTables.get_node(slot_id) as Node3D).global_position
				empty_count += 1
		button.visible = empty_count > 0 and not _stock_panel.visible and not session.awaiting_decision
		if empty_count > 0:
			center = center / float(empty_count) + Vector3(0, 0.2, 0.3)
			button.visible = button.visible and not _camera.is_position_behind(center)
			button.position = _camera.unproject_position(center) - button.size / 2.0


func _process(delta: float) -> void:
	# One fixed camera path: a small pullback coupled to a slide toward the road.
	_zoom_blend = lerpf(_zoom_blend, _zoom_target, 1.0 - exp(-zoom_response * delta))
	_rig.position = _initial_rig_position + Vector3(0, 0, road_pan_distance * _zoom_blend)
	_camera.fov = _initial_fov + zoom_out_degrees * _zoom_blend
	_update_slot_buttons()


func _input(event: InputEvent) -> void:
	# Always clear released fingers, including releases over an inventory panel.
	if event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if not touch.pressed:
			_touches.erase(touch.index)
			_pinch_distance = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom(-1.0)
		if button.pressed and button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom(1.0)
	elif event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and key.physical_keycode == KEY_R:
			_zoom_target = 0.0
	elif event is InputEventMagnifyGesture:
		var gesture: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		if _touches.size() < 2 and gesture.factor > 0.0:
			_zoom_target = clampf(_zoom_target - log(gesture.factor) * PINCH_SENSITIVITY, 0.0, 1.0)
	elif event is InputEventScreenTouch:
		var touch: InputEventScreenTouch = event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
			_pinch_distance = _touch_distance()
	elif event is InputEventScreenDrag:
		var drag: InputEventScreenDrag = event as InputEventScreenDrag
		if _touches.has(drag.index):
			_touches[drag.index] = drag.position
			var distance: float = _touch_distance()
			if _pinch_distance > 0.0 and distance > 0.0:
				_zoom_target = clampf(_zoom_target + (1.0 - distance / _pinch_distance) * PINCH_SENSITIVITY, 0.0, 1.0)
			_pinch_distance = distance


func _touch_distance() -> float:
	if _touches.size() != 2:
		return 0.0
	var positions: Array[Vector2] = []
	positions.assign(_touches.values())
	return positions[0].distance_to(positions[1])


func _zoom(direction: float) -> void:
	_zoom_target = clampf(_zoom_target + direction * ZOOM_STEP, 0.0, 1.0)
