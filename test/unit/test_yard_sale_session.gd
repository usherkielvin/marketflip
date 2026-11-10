extends GutTest

var _sale: YardSaleSession


func before_each() -> void:
	var stock: Array[Dictionary] = [
		{"uid": "camera", "name": "Film Camera", "asking_price": 1000},
		{"uid": "radio", "name": "Old Radio", "asking_price": 500},
	]
	_sale = YardSaleSession.new(stock, 500, 0.8)
	_sale.place_item("camera", "camera")
	_sale.place_item("radio", "radio")


func test_empty_slots_require_placement_before_an_item_can_be_bought() -> void:
	var stock: Array[Dictionary] = [{"uid": "book", "name": "Book", "asking_price": 100}]
	var sale: YardSaleSession = YardSaleSession.new(stock, 500, 0.8)
	assert_eq(sale.displayed_count(), 0)
	assert_false(sale.reserve("Mara", "book"))
	assert_false(sale.place_item("missing", "book"))
	assert_true(sale.place_item("book", "book"))
	assert_eq(sale.displayed_uid("book"), "book")
	assert_false(sale.place_item("book", "book"))
	assert_true(sale.reserve("Mara", "book"))


func test_stock_cannot_be_duplicated_and_selling_frees_its_slot() -> void:
	assert_false(_sale.place_item("radio", "camera"))
	_sale.reserve("Mara", "camera")
	_sale.present_offer("Mara")
	_sale.accept()
	assert_eq(_sale.displayed_uid("camera"), "")
	assert_eq(_sale.displayed_count(), 1)
	assert_false(_sale.place_item("camera", "camera"))


func test_offer_waits_for_the_selected_customer_at_the_counter() -> void:
	assert_true(_sale.reserve("Mara", "camera"))
	assert_false(_sale.accept())
	assert_false(_sale.present_offer("Nico"))
	assert_true(_sale.present_offer("Mara"))
	assert_eq(_sale.offer, 800)


func test_accept_pays_once_and_removes_only_the_selected_item() -> void:
	_sale.reserve("Mara", "camera")
	_sale.present_offer("Mara")
	assert_true(_sale.accept())
	assert_false(_sale.accept())
	assert_eq(_sale.cash, 1300)
	assert_eq(_sale.sold_count, 1)
	assert_false(_sale.has_item("camera"))
	assert_true(_sale.has_item("radio"))
	assert_false(_sale.reserve("Nico", "camera"))


func test_decline_keeps_cash_and_stock_and_allows_a_new_customer() -> void:
	_sale.reserve("Mara", "camera")
	_sale.present_offer("Mara")
	assert_true(_sale.decline())
	assert_false(_sale.decline())
	assert_eq(_sale.cash, 500)
	assert_eq(_sale.remaining(), 2)
	assert_eq(_sale.sold_count, 0)
	assert_true(_sale.reserve("Nico", "camera"))


func test_customers_queue_with_unique_items_and_only_the_front_can_make_an_offer() -> void:
	assert_false(_sale.reserve("Mara", "missing"))
	assert_true(_sale.reserve("Mara", "camera"))
	assert_false(_sale.reserve("Nico", "camera"))
	assert_true(_sale.reserve("Nico", "radio"))
	assert_false(_sale.present_offer("Nico"))
	assert_eq(_sale.reserved_uid, "camera")
	assert_true(_sale.present_offer("Mara"))
	assert_true(_sale.accept())
	assert_false(_sale.accept(), "Next customer has not reached the counter yet")
	assert_eq(_sale.customer_name, "Nico")
	assert_eq(_sale.reserved_uid, "radio")
	assert_true(_sale.present_offer("Nico"))
	assert_true(_sale.accept())
	assert_eq(_sale.cash, 1700)


func test_decline_releases_the_first_item_without_losing_the_next_reservation() -> void:
	_sale.reserve("Mara", "camera")
	_sale.reserve("Nico", "radio")
	_sale.present_offer("Mara")
	_sale.decline()
	assert_true(_sale.has_item("camera"))
	assert_eq(_sale.cash, 500)
	assert_eq(_sale.customer_name, "Nico")
	assert_false(_sale.present_offer("Mara"))
	assert_true(_sale.present_offer("Nico"))


func test_sold_out_has_no_more_offers() -> void:
	for uid: String in ["camera", "radio"]:
		assert_true(_sale.reserve("Mara", uid))
		assert_true(_sale.present_offer("Mara"))
		assert_true(_sale.accept())
	assert_eq(_sale.remaining(), 0)
	assert_eq(_sale.cash, 1700)
	assert_eq(_sale.sold_count, 2)
	assert_false(_sale.reserve("Nico", "camera"))
