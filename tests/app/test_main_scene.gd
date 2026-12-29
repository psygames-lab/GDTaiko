extends SceneTree

var failed_count := 0


func _init() -> void:
	var packed_scene := preload("res://scenes/Main.tscn") as PackedScene
	var scene: Node = packed_scene.instantiate()

	_assert(scene != null, "Main scene should instantiate")
	_assert(scene.name == "Main", "Instantiated scene name should be Main")
	_assert(scene.get_script() != null, "Main node should have main.gd attached")
	scene._ready()
	var title := scene.get_node("Title") as TextureRect
	_assert(title.texture is AtlasTexture and title.accessibility_name == "GDTaiko", "The hand-lettered title should retain its readable name")
	for action in ["Play", "Options", "Quit"]:
		var button := scene.get_node(action + "Button") as Button
		_assert(button.accessibility_name == action and button.get_theme_stylebox("normal") is StyleBoxTexture, "Menu sticker must identify its action")
		_assert(button.get_rect().end.x < 640.0, "Actions leave the illustrated drummer visible")
		_assert(not button.get_node("FocusArrow").visible, "A menu item without focus should have no cursor")
	_assert(scene.get_node_or_null("BackgroundDim") is ColorRect, "Main menu should dim the busy background behind UI")
	var background := scene.get_node_or_null("Background") as TextureRect
	_assert(background != null and background.stretch_mode == TextureRect.STRETCH_SCALE, "Main menu background should scale the full image without cropping")
	_assert(background != null and background.expand_mode == TextureRect.EXPAND_IGNORE_SIZE, "Main menu background should ignore texture minimum size")
	_assert(background != null and background.size == Vector2(1280, 720), "Main menu background should fill the 1280x720 viewport")
	_assert(scene.play_button.size.x > scene.options_button.size.x and scene.options_button.size.x > scene.quit_button.size.x, "Play is the most prominent action")
	var first: String = scene.stage_motion.stage_id
	_assert_menu_art(first, background.texture)
	scene._process(0.5)
	_assert(scene.stage_motion.elapsed > 0.0, "The menu stage should animate")
	var fullscreen := scene.get_node("FullscreenButton") as Button
	_assert(fullscreen.text == "F11" and fullscreen.pressed.has_connections(), "The menu offers a clickable fullscreen shortcut")
	scene.free()
	scene = packed_scene.instantiate()
	scene._ready()
	_assert_menu_art(scene.stage_motion.stage_id, scene.get_node("Background").texture)
	_assert(first != scene.stage_motion.stage_id, "Consecutive menu visits should vary the stage")
	scene.free()

	if failed_count == 0:
		print("PASS: MainScene")
		quit(0)
	else:
		push_error("FAIL: MainScene tests failed with %d assertion(s)." % failed_count)
		quit(1)


func _assert_menu_art(stage: String, texture: Texture2D) -> void:
	var filename := "noir.jpg" if stage == "noir" else "menu_%s.png" % stage
	_assert(texture.resource_path == "res://assets/stages/" + filename, "Menu should use continuous artwork matching " + stage)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
