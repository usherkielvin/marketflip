extends GutTest

const CUSTOMER: PackedScene = preload("res://scenes/customer.tscn")


func _item_sprite(actor: Node) -> Sprite2D:
	return actor.get_node("HeldItem") as Sprite2D


func test_visible_feet_stay_on_the_actor_floor_in_every_pose() -> void:
	var actor: CustomerActor = add_child_autofree(CUSTOMER.instantiate())
	var sprite: AnimatedSprite2D = actor.get_node("Sprite") as AnimatedSprite2D
	sprite.pause()
	for animation: StringName in sprite.sprite_frames.get_animation_names():
		sprite.animation = animation
		for index: int in sprite.sprite_frames.get_frame_count(animation):
			sprite.frame = index
			var atlas: AtlasTexture = sprite.sprite_frames.get_frame_texture(animation, index) as AtlasTexture
			var image: Image = atlas.atlas.get_image().get_region(Rect2i(atlas.region))
			var feet: float = 0.0
			for y: int in image.get_height():
				for x: int in image.get_width():
					if image.get_pixel(x, y).a > 0.8:
						feet = maxf(feet, y + 1.0)
			var floor_y: float = (feet - atlas.region.size.y / 2.0 + sprite.offset.y) * sprite.scale.y
			assert_almost_eq(floor_y, 0.0, 1.0, "%s frame %d floats above its floor" % [animation, index])


func test_held_item_tracks_the_changing_hand_pose() -> void:
	var actor: IllustratedCustomer = add_child_autofree(CUSTOMER.instantiate()) as IllustratedCustomer
	actor.set_held_item(TestFixtures.item())
	var item: Sprite2D = _item_sprite(actor)
	var sprite: AnimatedSprite2D = actor.get_node("Sprite") as AnimatedSprite2D
	var positions: Array[Vector2] = []
	sprite.pause()
	sprite.animation = &"talk"
	for index: int in 4:
		sprite.frame = index
		if not positions.has(item.position):
			positions.append(item.position)
	assert_gt(positions.size(), 1, "a static item floats when the hand gestures")


func test_held_item_is_mirrored_with_the_customer_when_walking_left() -> void:
	var actor: IllustratedCustomer = add_child_autofree(CUSTOMER.instantiate()) as IllustratedCustomer
	actor.set_held_item(TestFixtures.item())
	actor.enter(Vector2(20, 0), Vector2(0, 0))
	assert_lt(_item_sprite(actor).position.x, 0.0, "item must turn with the customer")
	assert_lt(_item_sprite(actor).transform.x.x, 0.0, "the object must mirror horizontally")
	assert_gt(_item_sprite(actor).transform.y.y, 0.0, "turning must not turn the object upside down")


func test_fingers_draw_in_front_of_the_object_and_follow_every_pose() -> void:
	var actor: IllustratedCustomer = add_child_autofree(CUSTOMER.instantiate()) as IllustratedCustomer
	actor.set_held_item(TestFixtures.item())
	var hand: Sprite2D = actor.get_node_or_null("GripHand") as Sprite2D
	assert_not_null(hand, "the grip needs a foreground hand layer")
	if hand == null:
		return
	var item: Sprite2D = _item_sprite(actor)
	assert_gt(hand.z_index, item.z_index, "fingers must overlap the object")
	var sprite: AnimatedSprite2D = actor.get_node("Sprite") as AnimatedSprite2D
	sprite.pause()
	for animation: StringName in sprite.sprite_frames.get_animation_names():
		sprite.animation = animation
		for index: int in sprite.sprite_frames.get_frame_count(animation):
			sprite.frame = index
			assert_lt(item.position.distance_to(hand.position), 2.0, "%s/%d grip detached from palm" % [animation, index])
	actor.clear_held_item()
	assert_false(hand.visible, "the hand overlay should disappear with the held object")
