extends GutTest

const YARD: PackedScene = preload("res://scenes/previews/garage_sale_25d.tscn")


func _yard() -> Node3D:
	var yard: Node3D = YARD.instantiate() as Node3D
	add_child_autofree(yard)
	for actor: Node in get_tree().get_nodes_in_group(&"yard_people"):
		if actor.owner == yard:
			actor.set_process(false)
	_stock_all(yard)
	return yard


func _stock_all(yard: Node3D) -> void:
	for row: Dictionary in yard._catalog:
		yard.session.place_item(String(row["node"]), String(row["uid"]))


func _reach_offer(yard: Node3D) -> bool:
	for frame: int in range(3600):
		_advance(yard)
		if yard.session.awaiting_decision:
			return true
	return false


func _advance(yard: Node3D) -> void:
	for actor: Node in get_tree().get_nodes_in_group(&"yard_people"):
		if actor.owner == yard:
			actor.call("_process", 1.0 / 60.0)


func test_customer_selects_stock_walks_to_counter_and_waits_for_player() -> void:
	var yard: Node3D = _yard()
	assert_true(_reach_offer(yard), "A real walking customer should reach checkout")
	assert_eq(yard.session.remaining(), 12)
	assert_gt(yard.session.offer, 0)
	var shopper: Node = yard.get_node("CustomerRoutes/BrowsingLoop/" + yard.session.customer_name)
	var position_at_counter: Vector3 = shopper.position
	for frame: int in range(600):
		shopper.call("_process", 1.0 / 60.0)
	assert_eq(shopper.position, position_at_counter, "Offer has no timeout")
	assert_true(yard.get_node("PreviewUI/SaleHUD/OfferPanel").visible)


func test_accept_button_pays_once_hides_the_exact_item_and_releases_customer() -> void:
	var yard: Node3D = _yard()
	assert_true(_reach_offer(yard))
	var row: Dictionary = yard.session.item(yard.session.reserved_uid)
	var shopper: Node = yard.get_node("CustomerRoutes/BrowsingLoop/" + yard.session.customer_name)
	var before: int = yard.session.cash
	var price: int = yard.session.offer
	var accept: Button = yard.get_node("PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Actions/Accept") as Button
	accept.pressed.emit()
	accept.pressed.emit()
	assert_eq(yard.session.cash, before + price)
	assert_eq(yard.session.remaining(), 11)
	assert_false(yard.get_node("DisplayTables/" + String(row["node"])).visible)
	assert_false(yard.get_node("PreviewUI/SaleHUD/OfferPanel").visible)
	assert_false(shopper.get_node("HeldItem").visible)
	assert_eq(int(shopper.get_node("Art").get("mood")), 1, "An accepted buyer leaves happy")
	assert_eq(int(shopper.mode), 3, "Customer walks out after the sale")


func test_decline_restores_the_item_and_does_not_pay() -> void:
	var yard: Node3D = _yard()
	assert_true(_reach_offer(yard))
	var row: Dictionary = yard.session.item(yard.session.reserved_uid)
	var before: int = yard.session.cash
	yard.get_node("PreviewUI/SaleHUD/OfferPanel/Margin/Layout/Actions/Decline").pressed.emit()
	assert_eq(yard.session.cash, before)
	assert_eq(yard.session.remaining(), 12)
	var art: Sprite3D = yard.get_node("DisplayTables/" + String(row["node"])) as Sprite3D
	assert_true(art.visible)
	assert_eq(art.modulate.a, 1.0)


func test_restart_clears_an_open_offer_and_restock_all_tables() -> void:
	var yard: Node3D = _yard()
	assert_true(_reach_offer(yard))
	yard.accept_offer()
	assert_eq(yard.session.remaining(), 11)
	assert_true(_reach_offer(yard))
	yard.get_node("PreviewUI/SaleHUD/Top/Margin/Layout/Header/Restart").pressed.emit()
	assert_eq(yard.session.remaining(), 12)
	assert_eq(yard.session.sold_count, 0)
	assert_eq(yard.session.cash, int(DataLoader.shared().balance["start"]["cash"]))
	assert_false(yard.session.awaiting_decision)
	assert_true(yard.session.reserved_uid.is_empty())
	for customer: Node in yard.get_node("CustomerRoutes/BrowsingLoop").get_children():
		assert_false(customer.get_node("HeldItem").visible)
	assert_eq(yard.session.displayed_count(), 0)
	_stock_all(yard)
	assert_true(_reach_offer(yard), "Restarted day remains playable")


func test_empty_tables_do_not_sell_stored_belongings() -> void:
	var yard: Node3D = _yard()
	yard.restart_day()
	for frame: int in range(2400):
		_advance(yard)
	assert_eq(yard.session.displayed_count(), 0)
	assert_false(yard.session.awaiting_decision)
	assert_eq(yard.session.remaining(), 12)
	assert_true(yard.get_node("PreviewUI/SaleHUD/SlotButtons/Slot0").visible)


func test_plus_opens_storage_and_placing_an_item_is_free_and_unique() -> void:
	var yard: Node3D = _yard()
	yard.restart_day()
	var before: int = yard.session.cash
	yard.get_node("PreviewUI/SaleHUD/SlotButtons/Slot0").pressed.emit()
	assert_true(yard.get_node("PreviewUI/SaleHUD/StockPanel").visible)
	yard.get_node("PreviewUI/SaleHUD/StockPanel/Margin/Layout/Scroll/Choices/books").pressed.emit()
	assert_false(yard.get_node("PreviewUI/SaleHUD/StockPanel").visible)
	assert_eq(yard.session.cash, before)
	assert_eq(yard.session.displayed_count(), 1)
	assert_eq(yard.session.displayed_uid("CamerasAndRadios/Camera"), "books")
	assert_true(yard.get_node("DisplayTables/CamerasAndRadios/Camera").visible)
	assert_false(yard.get_node("DisplayTables/BooksAndRecords/Books").visible)
	assert_true(yard.get_node("PreviewUI/SaleHUD/StockPanel/Margin/Layout/Scroll/Choices/books").disabled)
	assert_true(_reach_offer(yard))
	yard.accept_offer()
	assert_eq(yard.session.displayed_uid("CamerasAndRadios/Camera"), "")
	assert_true(yard.get_node("PreviewUI/SaleHUD/SlotButtons/Slot0").visible)
	yard.get_node("PreviewUI/SaleHUD/SlotButtons/Slot0").pressed.emit()
	yard.get_node("PreviewUI/SaleHUD/StockPanel/Margin/Layout/Scroll/Choices/radio").pressed.emit()
	assert_eq(yard.session.displayed_uid("CamerasAndRadios/Camera"), "radio")


func test_background_people_walk_on_sidewalks_independently_of_sales() -> void:
	var yard: Node3D = _yard()
	var passer: PathFollow3D = yard.get_node("Neighborhood/Passersby/Lane0/Walker0") as PathFollow3D
	var before: Vector3 = passer.position
	passer.call("_process", 2.0)
	assert_gt(passer.position.distance_to(before), 1.0)
	assert_gt(passer.global_position.z, 9.0)
	assert_lt(passer.global_position.z, 11.6)
	assert_eq((passer.get_node("Art") as Sprite3D).billboard, BaseMaterial3D.BILLBOARD_ENABLED)


func test_customers_line_up_and_the_next_buyer_advances_after_checkout() -> void:
	var yard: Node3D = _yard()
	for frame: int in range(5400):
		_advance(yard)
	assert_eq(yard.session.checkout_line().size(), 3)
	assert_true(yard.session.awaiting_decision)
	var line: Array[String] = yard.session.checkout_line()
	if line.size() != 3:
		return
	for index: int in range(line.size()):
		var shopper: Node3D = yard.get_node("CustomerRoutes/BrowsingLoop/" + line[index]) as Node3D
		assert_almost_eq(shopper.position.x, 0.0, 0.03)
		assert_almost_eq(shopper.position.z, -5.3 + 1.4 * index, 0.03)
	var cash_before: int = yard.session.cash
	var price: int = yard.session.offer
	yard.accept_offer()
	assert_eq(yard.session.cash, cash_before + price)
	assert_eq(yard.session.checkout_line().size(), 2)
	assert_true(_reach_offer(yard), "The next waiting buyer advances to the cashier")
	assert_eq(yard.session.customer_name, line[1])
	yard.decline_offer()
	assert_true(_reach_offer(yard))
	assert_eq(yard.session.customer_name, line[2])


func test_pedestrians_can_walk_through_each_other() -> void:
	var yard: Node3D = _yard()
	var walker: PathFollow3D = yard.get_node("Neighborhood/Passersby/Lane0/Walker0") as PathFollow3D
	var other: PathFollow3D = yard.get_node("Neighborhood/Passersby/Lane0/Walker1") as PathFollow3D
	walker.progress = 5.0
	other.progress = 5.5
	walker.call("_process", 0.5)
	assert_gt(walker.progress, other.progress, "Another pedestrian must not block movement")
	assert_almost_eq(walker.progress, 5.0 + float(walker.walk_speed) * 0.5, 0.001)


func test_departures_vary_and_reach_both_street_directions_through_the_gate() -> void:
	var yard: Node3D = _yard()
	var exits: PackedVector3Array = PackedVector3Array()
	for marker: Node3D in yard.get_node("CheckoutExit").get_children():
		exits.append(marker.global_position)
	var left: bool = false
	var right: bool = false
	for name: String in ["Mara", "Jules", "Nico"]:
		var shopper: PathFollow3D = yard.get_node("CustomerRoutes/BrowsingLoop/" + name) as PathFollow3D
		shopper.position = Vector3(0, 0.08, -5.3)
		shopper.call("leave_counter", exits)
		var completed: bool = false
		var stayed_in_aisle: bool = true
		var last: Vector3 = shopper.position
		for frame: int in range(7200):
			last = shopper.position
			shopper.call("_process", 1.0 / 60.0)
			if int(shopper.mode) == 0:
				completed = true
				break
			if shopper.position.z < 8.8 and absf(shopper.position.x) > 1.65:
				stayed_in_aisle = false
		assert_true(completed, name + " should reach the street exit")
		assert_true(stayed_in_aisle, name + " should avoid walking through display tables")
		left = left or last.x < -17.9
		right = right or last.x > 17.9
	assert_true(left, "Some customers should leave toward the left")
	assert_true(right, "Some customers should leave toward the right")


func test_empty_handed_browsers_also_choose_a_personal_departure() -> void:
	var yard: Node3D = _yard()
	yard.restart_day()
	var shopper: PathFollow3D = yard.get_node("CustomerRoutes/BrowsingLoop/Jules") as PathFollow3D
	shopper.position = Vector3(1.25, 0.08, 5.2)
	yard.call("_on_display_reached", shopper, shopper.position)
	assert_eq(int(shopper.mode), 3, "A finished browser leaves independently of the browse loop")
	assert_false(yard.session.awaiting_decision)
	assert_eq(yard.session.remaining(), 12)


func test_rejection_reactions_depend_on_customer_personality() -> void:
	var yard: Node3D = _yard()
	var expected: Dictionary = {"Jules": 0, "Mara": 2, "Nico": 3}
	for turn: int in range(3):
		assert_true(_reach_offer(yard))
		var customer: String = yard.session.customer_name
		var shopper: Node = yard.get_node("CustomerRoutes/BrowsingLoop/" + customer)
		yard.decline_offer()
		assert_eq(int(shopper.get_node("Art").get("mood")), int(expected[customer]))
		assert_eq(int(shopper.mode), 3, "Reacting customers still depart")
	yard.restart_day()
	for shopper: Node in yard.get_node("CustomerRoutes/BrowsingLoop").get_children():
		assert_eq(int(shopper.get_node("Art").get("mood")), 0)
