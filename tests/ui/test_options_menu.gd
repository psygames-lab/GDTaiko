extends SceneTree

const OptionsMenuScript := preload("res://scripts/ui/options_menu.gd")
const GameConfig := preload("res://scripts/config/game_config.gd")

class FakeConfig:
	var chart_offset_ms := -12
	var input_offset_ms := 18
	var master_volume := 0.75
	var music_volume := 0.4
	var sfx_volume := 0.9
	var drum_kit := "taiko"
	var fullscreen := true
	var show_debug_monitor := false
	var don_keys := [KEY_D]
	var ka_keys := [KEY_K]


var failed_count := 0


func _init() -> void:
	_test_defaults()
	_test_ready_creates_backing_config()
	_test_config_loading_and_updates()
	_test_real_game_config_updates()
	_test_key_rebind_updates_config()
	_test_fullscreen_shortcut_updates_checkbox()
	_test_options_layout_uses_current_viewport_size()

	if failed_count == 0:
		print("PASS: OptionsMenu")
		quit(0)
	else:
		push_error("FAIL: OptionsMenu tests failed with %d assertion(s)." % failed_count)
		quit(1)


func _test_defaults() -> void:
	var menu := OptionsMenuScript.new() as Node
	menu.build()

	_assert(menu.get_node_or_null("OptionsPanel/OptionsContainer/Header/BackButton") != null, "Options menu should show a Back button")
	_assert(menu.get_node_or_null("BackgroundDim") is ColorRect, "Options menu should dim the background behind UI")
	var background := menu.get_node_or_null("Background") as TextureRect
	_assert(background != null and background.stretch_mode == TextureRect.STRETCH_SCALE, "Options background should scale the full image without cropping")
	_assert(background != null and background.expand_mode == TextureRect.EXPAND_IGNORE_SIZE, "Options background should ignore texture minimum size")
	_assert(background != null and background.anchor_right == 1.0 and background.anchor_bottom == 1.0, "Options background should anchor to the full viewport")
	_assert(menu.get_node_or_null("OptionsPanel") is Panel, "Options menu should use a native themed panel like the main menu")
	var panel := menu.get_node_or_null("OptionsPanel") as Control
	_assert(panel != null and panel.position.x >= 220.0, "Options panel should be centered away from the left edge")
	_assert(panel != null and panel.size.x <= 860.0, "Options panel should keep a focused content width")
	_assert(panel.material is ShaderMaterial and panel.material.shader == OptionsMenuScript.ComicStyle.INK_CUT, "Options and song cards share the cut paper silhouette")
	for slider: HSlider in [menu.master_volume_slider, menu.music_volume_slider, menu.sfx_volume_slider]:
		_assert(slider.get_theme_icon("grabber").get_width() >= 30, "The volume knob keeps a generous grab area")
		_assert(slider.get_theme_icon("grabber_highlight").get_size() == slider.get_theme_icon("grabber").get_size(), "Hover must not shift the volume scale")
	for toggle: CheckBox in [menu.fullscreen_checkbox, menu.debug_monitor_checkbox]:
		_assert(toggle.has_theme_icon_override("checked") and toggle.has_theme_icon_override("unchecked"), "Both states replace the default checkbox")
	var container := menu.get_node_or_null("OptionsPanel/OptionsContainer") as VBoxContainer
	_assert(container != null and container.position.x >= 48.0, "Options content should have panel padding")
	var title := menu.get_node_or_null("OptionsPanel/OptionsContainer/Header/Title") as TextureRect
	_assert(title != null and title.texture is AtlasTexture and title.accessibility_name == "Options", "Options title uses the menu lettering")
	var chart_label: Label = null
	if container != null:
		chart_label = container.get_child(1).get_child(0) as Label
	_assert(chart_label != null and chart_label.get_theme_font_size("font_size") >= 32, "Options setting labels should be larger and readable")
	_assert(menu.chart_offset_spin.value == float(0), "Default chart offset should be 0 ms")
	_assert(menu.input_offset_spin.value == float(0), "Default input offset should be 0 ms")
	_assert(is_equal_approx(menu.master_volume_slider.value, 1.0), "Default master volume should be 1.0")
	_assert(is_equal_approx(menu.music_volume_slider.value, 1.0), "Default music volume should be 1.0")
	_assert(is_equal_approx(menu.sfx_volume_slider.value, 1.0), "Default SFX volume should be 1.0")
	_assert(not menu.fullscreen_checkbox.button_pressed, "Default fullscreen should be false")
	_assert(menu.don_button.text == "Don: F", "Default Don bind should show F")
	_assert(menu.ka_button.text == "Ka: J", "Default Ka bind should show J")

	menu.free()


func _test_ready_creates_backing_config() -> void:
	DirAccess.remove_absolute("user://config.json")
	var scene := preload("res://scenes/Options.tscn").instantiate()
	scene._ready()
	scene.chart_offset_spin.value = 31
	scene._on_chart_offset_changed(31)
	_assert(scene.config != null, "Options scene should create a backing GameConfig")
	_assert(scene.config.chart_offset_ms == 31, "Options scene should write changes to backing config")
	_assert(FileAccess.file_exists("user://config.json"), "Options scene should save backing config")
	scene.free()
	DirAccess.remove_absolute("user://config.json")


func _test_config_loading_and_updates() -> void:
	var menu := OptionsMenuScript.new() as Node
	var config := FakeConfig.new()
	menu.set_config(config)

	_assert(menu.chart_offset_spin.value == float(-12), "Menu should apply config chart offset")
	_assert(menu.input_offset_spin.value == float(18), "Menu should apply config input offset")
	_assert(is_equal_approx(menu.master_volume_slider.value, 0.75), "Menu should apply config master volume")
	_assert(is_equal_approx(menu.music_volume_slider.value, 0.4), "Menu should apply config music volume")
	_assert(is_equal_approx(menu.sfx_volume_slider.value, 0.9), "Menu should apply config SFX volume")
	_assert(menu.fullscreen_checkbox.button_pressed, "Menu should apply config fullscreen state")
	_assert(not menu.debug_monitor_checkbox.button_pressed, "Menu should apply debug monitor state")
	_assert(menu.don_button.text == "Don: D", "Menu should apply Don key")
	_assert(menu.ka_button.text == "Ka: K", "Menu should apply Ka key")

	menu.chart_offset_spin.value = 25
	menu._on_chart_offset_changed(25)
	menu.input_offset_spin.value = -8
	menu._on_input_offset_changed(-8)
	menu.master_volume_slider.value = 0.2
	menu._on_master_volume_changed(0.2)
	menu.music_volume_slider.value = 0.3
	menu._on_music_volume_changed(0.3)
	menu.sfx_volume_slider.value = 0.5
	menu._on_sfx_volume_changed(0.5)
	menu.fullscreen_checkbox.button_pressed = false
	menu._on_fullscreen_toggled(false)
	menu.debug_monitor_checkbox.button_pressed = true
	menu._on_debug_monitor_toggled(true)
	var kit_row: HBoxContainer = menu.kit_select.get_parent()
	var rim_audition := kit_row.get_child(-1) as Button
	var kits := ["taiko", "deep", "snap", "snare"]
	_assert(menu.kit_select.item_count == kits.size(), "Three taiko kits and marching snare are selectable")
	for index in menu.kit_select.item_count:
		var kit: String = kits[index]
		var prefix := "" if kit == "taiko" else kit + "_"
		menu.kit_select.select(index)
		menu.kit_select.item_selected.emit(index)
		_assert(config.drum_kit == kit, "Selecting a kit saves its ID: " + kit)
		_assert(menu.kit_preview.stream.resource_path == "res://assets/sfx/" + prefix + "don.wav", "Audition center: " + kit)
		rim_audition.pressed.emit()
		_assert(menu.kit_preview.stream.resource_path == "res://assets/sfx/" + prefix + "ka.wav", "Audition rim: " + kit)
		menu.kit_select.select(0)
		menu.set_config(config)
		_assert(menu.kit_select.selected == index, "Restoring the kit selection: " + kit)

	_assert(menu.chart_offset_spin.value == 25, "Chart offset widget should show set value")
	_assert(config.chart_offset_ms == 25, "Menu change should write chart offset to config")
	_assert(config.input_offset_ms == -8, "Menu change should write input offset to config")
	_assert(is_equal_approx(config.master_volume, 0.2), "Menu change should write master volume to config")
	_assert(is_equal_approx(config.music_volume, 0.3), "Menu change should write music volume to config")
	_assert(is_equal_approx(config.sfx_volume, 0.5), "Menu change should write SFX volume to config")
	_assert(config.fullscreen == false, "Menu change should write fullscreen to config")
	_assert(config.show_debug_monitor == true, "Menu change should write debug monitor visibility to config")

	menu.free()


func _test_real_game_config_updates() -> void:
	var menu := OptionsMenuScript.new() as Node
	var config := GameConfig.new()
	config.chart_offset_ms = 4
	config.input_offset_ms = -2
	config.show_debug_monitor = false
	menu.set_config(config)

	menu.chart_offset_spin.value = 44
	menu._on_chart_offset_changed(44)
	menu.input_offset_spin.value = -22
	menu._on_input_offset_changed(-22)
	menu.debug_monitor_checkbox.button_pressed = true
	menu._on_debug_monitor_toggled(true)

	_assert(config.chart_offset_ms == 44, "Menu should write chart offset to GameConfig")
	_assert(config.input_offset_ms == -22, "Menu should write input offset to GameConfig")
	_assert(config.show_debug_monitor, "Menu should write debug monitor visibility to GameConfig")
	menu.free()


func _test_key_rebind_updates_config() -> void:
	var menu := OptionsMenuScript.new() as Node
	var config := FakeConfig.new()
	menu.set_config(config)

	menu._on_don_bind_pressed()
	var don_key_event := InputEventKey.new()
	don_key_event.keycode = KEY_H
	don_key_event.pressed = true
	menu._unhandled_input(don_key_event)
	_assert(config.don_keys == [KEY_H], "Don rebind should update config key list")
	_assert(menu.don_button.text == "Don: H", "Don button should show rebound key")

	menu._on_ka_bind_pressed()
	var ka_key_event := InputEventKey.new()
	ka_key_event.keycode = KEY_L
	ka_key_event.pressed = true
	menu._unhandled_input(ka_key_event)
	_assert(config.ka_keys == [KEY_L], "Ka rebind should update config key list")
	_assert(menu.ka_button.text == "Ka: L", "Ka button should show rebound key")

	menu.free()


func _test_fullscreen_shortcut_updates_checkbox() -> void:
	var path := "user://options_fullscreen_shortcut_test.json"
	DirAccess.remove_absolute(path)

	var menu := OptionsMenuScript.new() as Node
	var config := GameConfig.new()
	config.config_path = path
	config.fullscreen = false
	menu.set_config(config)

	var event := InputEventKey.new()
	event.keycode = KEY_F11
	event.pressed = true
	menu._unhandled_input(event)

	var loaded := GameConfig.new()
	loaded.config_path = path
	_assert(config.fullscreen, "Options F11 should toggle config fullscreen")
	_assert(menu.fullscreen_checkbox.button_pressed, "Options F11 should update the fullscreen checkbox")
	_assert(loaded.load_config(), "Options F11 should save config")
	_assert(loaded.fullscreen, "Options F11 should persist fullscreen")

	menu.free()
	DirAccess.remove_absolute(path)


func _test_options_layout_uses_current_viewport_size() -> void:
	var menu := OptionsMenuScript.new() as Control
	menu.size = Vector2(1920, 1080)
	menu.build()

	var background := menu.get_node_or_null("Background") as TextureRect
	_assert(background != null and background.anchor_right == 1.0 and background.anchor_bottom == 1.0, "Options background should expand with the current viewport")
	var panel := menu.get_node_or_null("OptionsPanel") as Control
	_assert(panel != null and panel.position == Vector2(550, 210), "Options panel should center in the current viewport size")

	menu.free()


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
