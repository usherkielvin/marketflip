class_name MarketScreens
extends Control
## Presentation only: forwards session choices and reads shelf state.

signal session_requested(new_run: bool)

const BUTTON: PackedScene = preload("res://scenes/ui/pixel_button.tscn")

var _menu: Control
var customer_appearance: String = "customer_salesman"
var _inventory: PanelContainer
var _rows: VBoxContainer
var _settings: PanelContainer
var _confirm: PanelContainer
var _continue: PixelButton
var _inventory_tab: Button
var _tabs: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_menu()
	_build_inventory()
	_build_settings()
	_build_confirmation()
	InventoryManager.inventory_changed.connect(_refresh_inventory)
	TradingManager.trade_opened.connect(_trade_opened)
	TradingManager.trade_closed.connect(_trade_closed)
	_continue.disabled = not SaveManager.has_save()


func _label(text_value: String, variation: StringName = &"LabelBody") -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.theme_type_variation = variation
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _button(parent: Node, title: String, kind: PixelButton.Kind, action: Callable) -> PixelButton:
	var button: PixelButton = BUTTON.instantiate() as PixelButton
	parent.add_child(button)
	button.set_label(title)
	button.set_kind(kind)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func _panel(parent: Node, minimum: Vector2 = Vector2(0, 0)) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.theme_type_variation = &"PanelCream"
	panel.custom_minimum_size = minimum
	parent.add_child(panel)
	return panel


func _center_panel() -> PanelContainer:
	var panel: PanelContainer = _panel(self)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 24
	panel.offset_right = -24
	panel.offset_top = 160
	panel.offset_bottom = -144
	panel.hide()
	return panel


func _build_menu() -> void:
	_menu = Control.new()
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout: VBoxContainer = VBoxContainer.new()
	_menu.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 32
	layout.offset_right = -32
	layout.offset_top = 40
	layout.offset_bottom = -40
	var logo: PanelContainer = _panel(layout)
	logo.theme_type_variation = &"PanelWood"
	var title: Label = _label("MARKETFLIP", &"LabelBrand")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logo.add_child(title)
	var space: Control = Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(space)
	var panel: PanelContainer = _panel(layout)
	var actions: VBoxContainer = VBoxContainer.new()
	actions.add_theme_constant_override("separation", 16)
	panel.add_child(actions)
	var appearance: OptionButton = OptionButton.new()
	appearance.custom_minimum_size.y = 88
	appearance.add_item("Customer: Salesman")
	appearance.add_item("Customer: Classic")
	appearance.item_selected.connect(func(index: int) -> void: customer_appearance = "customer_salesman" if index == 0 else "customer_a")
	actions.add_child(appearance)
	_continue = _button(actions, "Continue", PixelButton.Kind.POSITIVE, _request_continue)
	_button(actions, "New Game", PixelButton.Kind.ACTION, _request_new)
	_button(actions, "Settings", PixelButton.Kind.TAB, _show_settings)


func attach_tabs(parent: VBoxContainer) -> void:
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 8)
	parent.add_child(_tabs)
	for title: String in ["Inventory", "Trends", "Supplies", "Goals"]:
		var tab: Button = Button.new()
		tab.text = title
		tab.theme_type_variation = &"ButtonNavigation"
		tab.custom_minimum_size.y = 88
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(SoundService.play_click)
		_tabs.add_child(tab)
		if title == "Inventory":
			_inventory_tab = tab
			tab.pressed.connect(show_inventory)
		else:
			tab.disabled = true
			tab.tooltip_text = "Unavailable"


func _build_inventory() -> void:
	_inventory = _center_panel()
	var layout: VBoxContainer = VBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	_inventory.add_child(layout)
	layout.add_child(_label("Your Inventory", &"LabelHeading"))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 16)
	scroll.add_child(_rows)
	_button(layout, "Back to shop", PixelButton.Kind.ACTION, _inventory.hide)


func _refresh_inventory() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var shelf: Array[ItemInstance] = InventoryManager.items()
	if shelf.is_empty():
		_rows.add_child(_label("Your shelf is empty. Items you buy appear here."))
	for item: ItemInstance in shelf:
		var card: PanelContainer = _panel(_rows)
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		card.add_child(row)
		var icon: TextureRect = TextureRect.new()
		icon.custom_minimum_size = Vector2(96, 96)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = load(item.def.icon) as Texture2D
		row.add_child(icon)
		var details: VBoxContainer = VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		details.add_child(_label(item.def.name, &"LabelHeading"))
		details.add_child(_label(item.condition.capitalize(), &"LabelCaption"))
		details.add_child(_label("Asking " + Money.format(item.asking_price), &"LabelPositive"))
		details.add_child(_label("Paid " + Money.format(item.cost_paid), &"LabelCaption"))
		if item.defect_known:
			details.add_child(_label("Defect: " + DataLoader.shared().defect_name(item.defect_id), &"LabelNegative"))
		elif item.inspected:
			details.add_child(_label("Verified", &"LabelPositive"))


func show_inventory() -> bool:
	if _trade_is_open() or _menu.visible:
		return false
	_refresh_inventory()
	_inventory.show()
	return true


func _trade_is_open() -> bool:
	var trade: Negotiation = TradingManager.current()
	return trade != null and trade.is_open()


func _trade_opened(_trade: Negotiation) -> void:
	_inventory.hide()
	_inventory_tab.disabled = true


func _trade_closed(_trade: Negotiation, _outcome: Negotiation.State) -> void:
	_inventory_tab.disabled = false


func hide_menu() -> void:
	_menu.hide()
	_confirm.hide()
	_settings.hide()


func show_menu() -> void:
	# Pause preserves the customer, current offer and animation state.
	get_tree().paused = true
	_menu.show()
	_continue.disabled = false
	_inventory.hide()


func _request_continue() -> void:
	session_requested.emit(false)


func _request_new() -> void:
	if SaveManager.has_save() or get_tree().paused:
		_confirm.show()
	else:
		session_requested.emit(true)


func _build_confirmation() -> void:
	_confirm = _center_panel()
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	_confirm.add_child(column)
	column.add_child(_label("Start a new game? Your current progress will be replaced.", &"LabelHeading"))
	_button(column, "Start New Game", PixelButton.Kind.NEGATIVE, func() -> void: session_requested.emit(true))
	_button(column, "Keep playing", PixelButton.Kind.ACTION, _confirm.hide)


func _build_settings() -> void:
	_settings = _center_panel()
	var column: VBoxContainer = VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 24)
	_settings.add_child(column)
	column.add_child(_label("Settings", &"LabelHeading"))
	column.add_child(_label("Master volume"))
	var volume: HSlider = HSlider.new()
	volume.custom_minimum_size.y = 88
	volume.min_value = 0
	volume.max_value = 1
	volume.step = 0.05
	volume.value = AudioServer.get_bus_volume_linear(0)
	volume.value_changed.connect(func(value: float) -> void: AudioServer.set_bus_volume_linear(0, value))
	column.add_child(volume)
	_button(column, "Back", PixelButton.Kind.ACTION, _settings.hide)


func _show_settings() -> void:
	_settings.show()
