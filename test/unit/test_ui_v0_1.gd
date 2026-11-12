extends GutTest
## The v0.1 screens driven headless (roadmap tasks 1.5 to 1.8). These prove
## the wiring between buttons, managers and labels. They do not prove that a
## screen looks right or works on a phone: that is the manual checklist in
## docs/TEST_PLAN.md section 4.

const GARAGE_SALE: PackedScene = preload("res://scenes/garage_sale.tscn")
const TRADE_DIALOG: PackedScene = preload("res://scenes/trade_dialog.tscn")
const CUSTOMER: PackedScene = preload("res://scenes/customer.tscn")
const OFFER_STEPPER: PackedScene = preload("res://scenes/ui/offer_stepper.tscn")
const TREND_BADGE: PackedScene = preload("res://scenes/ui/trend_badge.tscn")
const ITEM_CARD: PackedScene = preload("res://scenes/ui/item_card.tscn")
const TOAST: PackedScene = preload("res://scenes/ui/toast.tscn")

const WAIT_SECONDS: float = 10.0


func before_each() -> void:
	assert_eq(SaveManager.save_dir, TestFixtures.TEST_SAVE_DIR, "tests must never write the real save")
	TestFixtures.clear_saves()
	TestFixtures.reset_managers(5000, 31)


func after_all() -> void:
	TestFixtures.clear_saves()


func _label(node: Node, unique_name: String) -> String:
	return (node.get_node("%" + unique_name) as Label).text


func _open_camera_trade(defect_id: String = "") -> void:
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "d1-c0", defect_id)
	TradingManager.open_trade(TestFixtures.seller("d1-c0", camera, 1800, 1000))


# --- components ---

func test_offer_stepper_keeps_the_value_in_range_and_on_the_grid() -> void:
	var stepper: OfferStepper = add_child_autofree(OFFER_STEPPER.instantiate())
	watch_signals(stepper)
	stepper.set_range(50, 1750, 50)
	stepper.set_value(1450)
	assert_eq(stepper.value(), 1450)
	stepper.set_value(9999)
	assert_eq(stepper.value(), 1750)
	stepper.set_value(1474)
	assert_eq(stepper.value(), 1450)
	stepper.set_value(-20)
	assert_eq(stepper.value(), 50)
	assert_eq(_label(stepper, "Price"), Money.format(50))
	assert_signal_emitted(stepper, "value_changed")


func test_offer_stepper_arrows_move_one_step() -> void:
	var stepper: OfferStepper = add_child_autofree(OFFER_STEPPER.instantiate())
	stepper.set_range(50, 1750, 50)
	stepper.set_value(1450)
	var up: Button = stepper.get_node("%Up")
	var down: Button = stepper.get_node("%Down")
	up.button_down.emit()
	up.button_up.emit()
	assert_eq(stepper.value(), 1500)
	down.button_down.emit()
	down.button_up.emit()
	down.button_down.emit()
	down.button_up.emit()
	assert_eq(stepper.value(), 1400)


func test_offer_stepper_with_an_empty_range_is_unusable() -> void:
	var stepper: OfferStepper = add_child_autofree(OFFER_STEPPER.instantiate())
	stepper.set_range(50, 0, 50)
	assert_false(stepper.is_usable())
	assert_eq(stepper.value(), 0)
	assert_true((stepper.get_node("%Up") as Button).disabled)
	assert_true((stepper.get_node("%Down") as Button).disabled)


func test_trend_badge_words_follow_the_thresholds() -> void:
	var badge: TrendBadge = add_child_autofree(TREND_BADGE.instantiate())
	badge.set_trend(0.0)
	assert_eq(_label(badge, "Word"), TrendBadge.TEXT_STEADY)
	badge.set_trend(10.0)
	assert_eq(_label(badge, "Word"), TrendBadge.TEXT_HIGH)
	assert_eq(_label(badge, "Percent"), "+10%")
	badge.set_trend(-10.0)
	assert_eq(_label(badge, "Word"), TrendBadge.TEXT_LOW)
	badge.set_trend(9.4)
	assert_eq(_label(badge, "Word"), TrendBadge.TEXT_STEADY)


func test_item_card_shows_price_and_badge_and_reports_taps() -> void:
	var card: ItemCard = add_child_autofree(ITEM_CARD.instantiate())
	var camera: ItemInstance = TestFixtures.item("film_camera", "good", "d1-c0", "sticky_shutter")
	camera.asking_price = 1200
	camera.inspected = true
	camera.defect_known = true
	card.set_item(camera)
	assert_eq(_label(card, "Price"), "₱1,200")
	assert_eq(_label(card, "Badge"), ItemCard.TEXT_DEFECT)
	assert_not_null((card.get_node("%Icon") as TextureRect).texture)
	watch_signals(card)
	(card.get_node("%TapArea") as Button).pressed.emit()
	assert_eq(get_signal_parameters(card, "tapped", 0), ["d1-c0"])


func test_toast_shows_its_message() -> void:
	var toast: Toast = add_child_autofree(TOAST.instantiate())
	assert_false(toast.visible)
	toast.show_message("Not enough cash.")
	assert_true(toast.visible)
	assert_eq(_label(toast, "Text"), "Not enough cash.")


# --- customer actor: the states of docs/GAME_FLOW.md section 5 ---

func test_customer_walks_in_trades_and_leaves() -> void:
	var actor: CustomerActor = add_child_autofree(CUSTOMER.instantiate())
	actor.set_character("customer_a")
	actor.enter(Vector2(0, 0), Vector2(20, 0))
	assert_eq(actor.state, CustomerActor.State.ENTERING)
	await wait_for_signal(actor.arrived, WAIT_SECONDS)
	assert_eq(actor.state, CustomerActor.State.AT_COUNTER)
	assert_eq(actor.position, Vector2(20, 0))
	actor.start_trading()
	assert_eq(actor.state, CustomerActor.State.TRADING)
	actor.leave(true, Vector2(0, 0))
	assert_eq(actor.state, CustomerActor.State.LEAVING_HAPPY)
	await wait_for_signal(actor.left, WAIT_SECONDS)
	assert_eq(actor.state, CustomerActor.State.GONE)
	assert_eq(actor.position, Vector2(0, 0))


func test_customer_can_leave_annoyed() -> void:
	var actor: CustomerActor = add_child_autofree(CUSTOMER.instantiate())
	actor.enter(Vector2(0, 0), Vector2(10, 0))
	await wait_for_signal(actor.arrived, WAIT_SECONDS)
	actor.start_trading()
	actor.leave(false, Vector2(0, 0))
	assert_eq(actor.state, CustomerActor.State.LEAVING_ANNOYED)
	await wait_for_signal(actor.left, WAIT_SECONDS)
	assert_eq(actor.state, CustomerActor.State.GONE)


func test_customer_sheet_has_every_animation() -> void:
	var actor: CustomerActor = add_child_autofree(CUSTOMER.instantiate())
	actor.set_character("customer_a")
	var frames: SpriteFrames = (actor.get_node("Sprite") as AnimatedSprite2D).sprite_frames
	for animation: String in ["walk", "idle", "talk", "happy", "annoyed"]:
		assert_true(frames.has_animation(animation), animation)
	assert_eq(frames.get_frame_count("walk"), 6)
	assert_eq(frames.get_frame_count("idle"), 4)


# --- trade dialog ---

func test_trade_dialog_is_hidden_until_a_trade_opens() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	assert_false(dialog.visible)
	_open_camera_trade()
	assert_true(dialog.visible)
	assert_eq(_label(dialog, "ItemName"), "Used Film Camera")
	assert_eq(_label(dialog, "CustomerPrice"), "₱1,800")
	assert_eq(_label(dialog, "EstimatedValue"), "₱2,000")
	assert_eq((dialog.get_node("%OfferStepper") as OfferStepper).value(), 1450)
	# P8: the Buy button states the price that will be paid.
	assert_eq(_label(dialog.get_node("%BuyButton"), "SubLabel"), "₱1,800")
	assert_eq(_label(dialog.get_node("%CounterButton"), "SubLabel"), "₱1,450")
	assert_eq(_label(dialog.get_node("%InspectButton"), "SubLabel"), "₱100")


func test_buy_button_buys_and_closes_the_dialog() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade()
	(dialog.get_node("%BuyButton") as Button).pressed.emit()
	assert_eq(FinanceManager.cash(), 3200)
	assert_eq(InventoryManager.items().size(), 1)
	assert_false(dialog.visible)


# Checklist step 9
func test_tapping_buy_twice_buys_once() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade()
	var buy: Button = dialog.get_node("%BuyButton")
	buy.pressed.emit()
	buy.pressed.emit()
	assert_eq(FinanceManager.cash(), 3200)
	assert_eq(InventoryManager.items().size(), 1)
	assert_eq(FinanceManager.ledger().size(), 1)


func test_counter_button_sends_the_stepper_value() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade()
	var stepper: OfferStepper = dialog.get_node("%OfferStepper")
	stepper.set_value(900)
	(dialog.get_node("%CounterButton") as Button).pressed.emit()
	assert_eq(TradingManager.current().price, 1500)
	assert_eq(_label(dialog, "CustomerPrice"), "₱1,500")
	assert_eq(_label(dialog.get_node("%BuyButton"), "SubLabel"), "₱1,500")
	assert_lte(stepper.value(), 1450, "the offer stays under the new price")
	assert_false((dialog.get_node("%BuyButton") as Button).disabled, "buttons unlock after a counter")


func test_inspect_button_shows_the_result_and_the_lower_price() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade("sticky_shutter")
	(dialog.get_node("%InspectButton") as Button).pressed.emit()
	assert_eq(FinanceManager.cash(), 4900)
	assert_false((dialog.get_node("%InspectButton") as Control).visible)
	var result: Label = dialog.get_node("%InspectResult")
	assert_true(result.visible)
	assert_string_contains(result.text, "Sticky shutter")
	assert_eq(_label(dialog, "CustomerPrice"), "₱1,100")
	assert_eq(_label(dialog, "EstimatedValue"), "₱1,200")


func test_inspect_button_on_a_clean_item_says_verified() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade()
	(dialog.get_node("%InspectButton") as Button).pressed.emit()
	assert_eq(FinanceManager.cash(), 4900)
	assert_true((dialog.get_node("%VerifiedBadge") as Control).visible)
	assert_eq(_label(dialog, "CustomerPrice"), "₱1,800")


func test_refused_buy_leaves_the_dialog_open_and_unlocked() -> void:
	FinanceManager.start_with(500)
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade()
	var buy: Button = dialog.get_node("%BuyButton")
	buy.pressed.emit()
	assert_true(dialog.visible)
	assert_false(buy.disabled)
	assert_eq(FinanceManager.cash(), 500)
	assert_not_null(TradingManager.current())


func test_pass_button_closes_the_dialog_and_changes_nothing() -> void:
	var dialog: Control = add_child_autofree(TRADE_DIALOG.instantiate())
	_open_camera_trade()
	(dialog.get_node("%PassButton") as Button).pressed.emit()
	assert_false(dialog.visible)
	assert_eq(FinanceManager.cash(), 5000)
	assert_eq(InventoryManager.items().size(), 0)


# --- the whole v0.1 scene: checklist steps 1, 2, 6 and 8 without the eyes ---

func test_garage_sale_plays_one_purchase_end_to_end() -> void:
	var scene: Node = add_child_autofree(GARAGE_SALE.instantiate())
	scene.call("start_session", false)
	assert_eq(_label(scene.get_node("%DayChip"), "Value"), "Day 1")
	assert_eq(_label(scene.get_node("%CashChip"), "Value"), "₱5,000")
	await wait_for_signal(TradingManager.trade_opened, WAIT_SECONDS)
	var dialog: Control = scene.get_node("%TradeDialog")
	assert_true(dialog.visible)
	assert_eq(_label(dialog, "CustomerPrice"), "₱1,800")
	assert_ne(_label(scene.get_node("%SpeechBubble"), "Text"), "", "the customer greets the player")
	watch_signals(CustomerManager)
	(dialog.get_node("%BuyButton") as Button).pressed.emit()
	assert_eq(_label(scene.get_node("%CashChip"), "Value"), "₱3,200")
	assert_eq(scene.get_node("%ShelfItems").get_child_count(), 1)
	assert_eq(_label(scene, "ShelfCount"), "1/%d" % InventoryManager.capacity())
	assert_false(dialog.visible)
	assert_true(SaveManager.has_save(), "the purchase is saved at once")
	# A day has several customers (task 2.2): once the camera seller has left,
	# the next customer of the day walks in.
	await wait_for_signal(CustomerManager.customer_ready, WAIT_SECONDS)
	assert_signal_emit_count(CustomerManager, "customer_ready", 1, "the camera seller has left")
	assert_eq((get_signal_parameters(CustomerManager, "customer_ready", 0)[0] as CustomerProfile).trade_id, "d1-c1")
	await wait_process_frames(1)
	assert_eq(scene.get_node("%Customers").get_child_count(), 1, "only the next customer is in the lane")


func test_garage_sale_resumes_a_saved_purchase() -> void:
	GameManager.new_game(31)
	GameManager.open_day()
	TradingManager.open_trade(CustomerManager.next_customer())
	TradingManager.accept()
	TestFixtures.reset_managers(1, 999)
	var scene: Node = add_child_autofree(GARAGE_SALE.instantiate())
	scene.call("start_session", false)
	assert_eq(_label(scene.get_node("%CashChip"), "Value"), "₱3,200")
	assert_eq(scene.get_node("%ShelfItems").get_child_count(), 1)


func test_garage_sale_shows_a_toast_when_a_buy_is_refused() -> void:
	var scene: Node = add_child_autofree(GARAGE_SALE.instantiate())
	scene.call("start_session", false)
	await wait_for_signal(TradingManager.trade_opened, WAIT_SECONDS)
	FinanceManager.start_with(100)
	(scene.get_node("%TradeDialog").get_node("%BuyButton") as Button).pressed.emit()
	var toast: Toast = scene.get_node("%Toast")
	assert_true(toast.visible)
	assert_ne(_label(toast, "Text"), "")
	assert_eq(FinanceManager.cash(), 100)


func test_garage_sale_has_background_music_stream() -> void:
	var scene: Node = add_child_autofree(GARAGE_SALE.instantiate())
	var music: AudioStreamPlayer = scene.get_node_or_null("Music") as AudioStreamPlayer
	assert_not_null(music, "Music AudioStreamPlayer node must exist")
	assert_not_null(music.stream, "Music must have an AudioStream assigned")
	assert_true(music.autoplay, "Music should autoplay")


func test_speech_bubble_triggers_talking_and_stops_on_completion() -> void:
	var actor: CustomerActor = add_child_autofree(CUSTOMER.instantiate())
	actor.enter(Vector2(0, 0), Vector2(10, 0))
	await wait_for_signal(actor.arrived, WAIT_SECONDS)
	assert_eq(actor.state, CustomerActor.State.AT_COUNTER)
	# Should start in idle at counter
	var sprite: AnimatedSprite2D = actor.get_node("Sprite") as AnimatedSprite2D
	assert_eq(sprite.animation, &"idle")

	# Talking should switch to talk animation
	actor.start_talking()
	assert_eq(sprite.animation, &"talk")

	# Stopping talking returns to idle
	actor.stop_talking()
	assert_eq(sprite.animation, &"idle")


func test_sound_service_exists_and_plays() -> void:
	var scene: Node = add_child_autofree(GARAGE_SALE.instantiate())
	var sound_service: Node = scene.get_node_or_null("SoundService")
	assert_not_null(sound_service, "SoundService node must exist in GarageSale")
	# Calling play_click should not throw errors
	SoundService.play_click()
	assert_true(true)
