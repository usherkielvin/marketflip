extends GutTest


func _appearance() -> Sprite3D:
	var packed: PackedScene = load("res://scenes/characters/layered_character.tscn") as PackedScene
	assert_not_null(packed, "Characters need an editable body-and-face scene")
	if packed == null:
		return null
	var art: Sprite3D = packed.instantiate() as Sprite3D
	add_child_autofree(art)
	return art


func test_default_expression_is_separate_from_the_body() -> void:
	var art: Sprite3D = _appearance()
	if art == null:
		return
	var face: Sprite3D = art.get_node("Face") as Sprite3D
	assert_not_null(face.texture)
	assert_ne(face.texture, art.texture)
	assert_eq(int(art.get("mood")), 0)
	assert_true(face.texture.resource_path.ends_with("faces/neutral.svg"))


func test_changing_expressions_keeps_the_body_and_reuses_shared_faces() -> void:
	var art: Sprite3D = _appearance()
	if art == null:
		return
	var body: Texture2D = art.texture
	var paths: Array[String] = []
	for mood: int in range(4):
		art.set("mood", mood)
		var face: Sprite3D = art.get_node("Face") as Sprite3D
		assert_eq(art.texture, body)
		assert_false(paths.has(face.texture.resource_path))
		paths.append(face.texture.resource_path)
	var other: Sprite3D = _appearance()
	other.texture = load("res://assets/scenery_preview/visitor_sage.svg") as Texture2D
	other.set("mood", 3)
	assert_eq((other.get_node("Face") as Sprite3D).texture, (art.get_node("Face") as Sprite3D).texture)


func test_face_follows_pixel_scale_offset_and_mirroring() -> void:
	var art: Sprite3D = _appearance()
	if art == null:
		return
	art.pixel_size = 0.008
	art.offset = Vector2(0, 200)
	art.flip_h = true
	art.call("_process", 0.0)
	var face: Sprite3D = art.get_node("Face") as Sprite3D
	assert_eq(face.pixel_size, art.pixel_size)
	assert_eq(face.offset, art.offset)
	assert_true(face.flip_h)
	assert_eq(face.billboard, art.billboard)
