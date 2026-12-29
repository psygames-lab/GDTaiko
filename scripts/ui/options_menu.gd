extends Control
class_name OptionsMenu

signal options_changed

const GameConfig := preload("res://scripts/config/game_config.gd")

const SongStage := preload("res://scripts/theme/song_stage.gd")
const TaikoTheme := preload("res://scripts/theme/taiko_theme.gd")
const ComicStyle := preload("res://scripts/ui/comic_style.gd")
const MenuSfx := preload("res://scripts/audio/menu_sfx.gd")
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const OPTIONS_PANEL_SIZE := Vector2(820.0, 660.0)
const LABEL_FONT_SIZE := 32
const VALUE_FONT_SIZE := 30
const CONTROL_FONT_SIZE := 24
const LABEL_MIN_WIDTH := 360.0

const DEFAULT_CHART_OFFSET_MS := 0
const DEFAULT_INPUT_OFFSET_MS := 0
const DEFAULT_MASTER_VOLUME := 1.0
const DEFAULT_MUSIC_VOLUME := 1.0
const DEFAULT_SFX_VOLUME := 1.0
const DEFAULT_FULLSCREEN := false
const DEFAULT_SHOW_DEBUG_MONITOR := false
const DEFAULT_DON_KEYS: Array[int] = [KEY_F]
const DEFAULT_KA_KEYS: Array[int] = [KEY_J]

var config: Object
var is_syncing_ui := false
var pending_keybind_action := ""

var chart_offset_ms := DEFAULT_CHART_OFFSET_MS
var input_offset_ms := DEFAULT_INPUT_OFFSET_MS
var master_volume := DEFAULT_MASTER_VOLUME
var music_volume := DEFAULT_MUSIC_VOLUME
var sfx_volume := DEFAULT_SFX_VOLUME
var fullscreen := DEFAULT_FULLSCREEN
var show_debug_monitor := DEFAULT_SHOW_DEBUG_MONITOR
var don_keys: Array = DEFAULT_DON_KEYS.duplicate()
var ka_keys: Array = DEFAULT_KA_KEYS.duplicate()

var chart_offset_spin: SpinBox
var input_offset_spin: SpinBox
var master_volume_slider: HSlider
var music_volume_slider: HSlider
var sfx_volume_slider: HSlider
var _dragging_sfx := false
var kit_select: OptionButton
var kit_preview: AudioStreamPlayer
var _sound_theme: TaikoTheme
var master_volume_label: Label
var music_volume_label: Label
var sfx_volume_label: Label
var fullscreen_checkbox: CheckBox
var debug_monitor_checkbox: CheckBox
var don_button: Button
var ka_button: Button
var back_button: Button
var options_panel: Panel


func _ready() -> void:
	build()
	if is_inside_tree():
		back_button.grab_focus()
	if config == null:
		var loaded_config := GameConfig.new()
		loaded_config.load_config()
		set_config(loaded_config)
		loaded_config.apply_to_project()
	else:
		set_config(config)


func set_config(new_config: Object) -> void:
	config = new_config
	if chart_offset_spin == null:
		build()
		return
	_load_from_config()
	_sync_ui_from_state()


func build() -> void:
	if chart_offset_spin != null:
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if not resized.is_connected(_layout_options_panel):
		resized.connect(_layout_options_panel)
	var panel := _add_background()

	var container := VBoxContainer.new()
	container.name = "OptionsContainer"
	container.position = Vector2(52, 36)
	container.size = OPTIONS_PANEL_SIZE - Vector2(104, 72)
	container.add_theme_constant_override("separation", 5)
	panel.add_child(container)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_constant_override("separation", 16)
	container.add_child(header)

	var title := ComicStyle.sticker(ComicStyle.MENU_INK, ComicStyle.OPTIONS, Rect2())
	title.name = "Title"
	title.accessibility_name = "Options"
	title.custom_minimum_size = Vector2(220, 67)
	title.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	back_button = Button.new()
	back_button.name = "BackButton"
	back_button.text = "Back"
	_style_button(back_button)
	back_button.custom_minimum_size = Vector2(132, 50)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	back_button.pressed.connect(_on_back_pressed)
	header.add_child(back_button)

	var chart_row := HBoxContainer.new()
	chart_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chart_row.add_theme_constant_override("separation", 12)
	container.add_child(chart_row)
	chart_row.add_child(_label("Chart Offset (ms)", LABEL_FONT_SIZE))
	chart_offset_spin = SpinBox.new()
	chart_offset_spin.min_value = -500
	chart_offset_spin.max_value = 500
	chart_offset_spin.step = 1
	chart_offset_spin.allow_greater = true
	chart_offset_spin.allow_lesser = true
	_style_spin_box(chart_offset_spin)
	chart_offset_spin.value_changed.connect(_on_chart_offset_changed)
	chart_row.add_child(chart_offset_spin)

	var input_row := HBoxContainer.new()
	input_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	input_row.add_theme_constant_override("separation", 12)
	container.add_child(input_row)
	input_row.add_child(_label("Input Offset (ms)", LABEL_FONT_SIZE))
	input_offset_spin = SpinBox.new()
	input_offset_spin.min_value = -500
	input_offset_spin.max_value = 500
	input_offset_spin.step = 1
	input_offset_spin.allow_greater = true
	input_offset_spin.allow_lesser = true
	_style_spin_box(input_offset_spin)
	input_offset_spin.value_changed.connect(_on_input_offset_changed)
	input_row.add_child(input_offset_spin)

	var master_row := HBoxContainer.new()
	master_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	master_row.add_theme_constant_override("separation", 12)
	container.add_child(master_row)
	master_volume_label = _label("Master: 100%", VALUE_FONT_SIZE)
	master_row.add_child(master_volume_label)
	master_volume_slider = HSlider.new()
	master_volume_slider.min_value = 0.0
	master_volume_slider.max_value = 1.0
	master_volume_slider.step = 0.01
	master_volume_slider.custom_minimum_size = Vector2(240, 44)
	master_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	master_volume_slider.value_changed.connect(_on_master_volume_changed)
	master_row.add_child(master_volume_slider)

	var music_row := HBoxContainer.new()
	music_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_row.add_theme_constant_override("separation", 12)
	container.add_child(music_row)
	music_volume_label = _label("Music: 100%", VALUE_FONT_SIZE)
	music_row.add_child(music_volume_label)
	music_volume_slider = HSlider.new()
	music_volume_slider.min_value = 0.0
	music_volume_slider.max_value = 1.0
	music_volume_slider.step = 0.01
	music_volume_slider.custom_minimum_size = Vector2(240, 44)
	music_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	music_row.add_child(music_volume_slider)

	var sfx_row := HBoxContainer.new()
	sfx_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_row.add_theme_constant_override("separation", 12)
	container.add_child(sfx_row)
	sfx_volume_label = _label("SFX: 100%", VALUE_FONT_SIZE)
	sfx_row.add_child(sfx_volume_label)
	sfx_volume_slider = HSlider.new()
	sfx_volume_slider.min_value = 0.0
	sfx_volume_slider.max_value = 1.0
	sfx_volume_slider.step = 0.01
	sfx_volume_slider.custom_minimum_size = Vector2(240, 44)
	sfx_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sfx_volume_slider.drag_started.connect(func(): _dragging_sfx = true)
	sfx_volume_slider.drag_ended.connect(func(_changed: bool): _dragging_sfx = false)
	sfx_volume_slider.value_changed.connect(_on_sfx_volume_changed)
	sfx_row.add_child(sfx_volume_slider)

	var kit_row := HBoxContainer.new()
	kit_row.add_theme_constant_override("separation", 12)
	container.add_child(kit_row)
	var kit_label := _label("Drum kit", LABEL_FONT_SIZE)
	kit_label.custom_minimum_size.x = 160
	kit_row.add_child(kit_label)
	kit_select = OptionButton.new()
	_style_button(kit_select)
	kit_select.alignment = HORIZONTAL_ALIGNMENT_CENTER
	for kit in GameConfig.DRUM_KITS:
		kit_select.add_item(GameConfig.DRUM_KITS[kit])
		kit_select.set_item_metadata(kit_select.item_count - 1, kit)
	kit_row.add_child(kit_select)
	var popup := kit_select.get_popup()
	popup.add_theme_font_override("font", ComicStyle.display_font())
	popup.add_theme_font_size_override("font_size", CONTROL_FONT_SIZE)
	popup.transparent_bg = true
	popup.add_theme_color_override("font_color", ComicStyle.INK)
	popup.add_theme_color_override("font_hover_color", ComicStyle.INK)
	popup.add_theme_stylebox_override("hover", ComicStyle.strip(ComicStyle.PAINT))
	var backdrop := ComicStyle.strip(ComicStyle.TAPE)
	backdrop.content_margin_left = 32
	backdrop.content_margin_right = 32
	backdrop.content_margin_top = 42
	backdrop.content_margin_bottom = 58
	popup.add_theme_icon_override("radio_checked", _arrow_icon(0, 24))
	popup.add_theme_icon_override("radio_unchecked", ImageTexture.create_from_image(Image.create_empty(24, 18, false, Image.FORMAT_RGBA8)))
	popup.add_theme_stylebox_override("panel", backdrop)
	popup.about_to_popup.connect(MenuSfx.cue.bind(self, MenuSfx.CONFIRM))
	popup.id_focused.connect(func(_id: int): MenuSfx.cue(self, MenuSfx.MOVE))
	kit_select.item_selected.connect(_on_kit_selected)
	kit_preview = AudioStreamPlayer.new()
	kit_preview.bus = "SFX"
	add_child(kit_preview)
	_sound_theme = TaikoTheme.load_active()
	for lane_name: String in ["don", "ka"]:
		var audition := Button.new()
		_style_button(audition)
		audition.custom_minimum_size.x = 100
		audition.text = "Test " + lane_name.capitalize()
		audition.pressed.connect(_audition_drum.bind(lane_name))
		kit_row.add_child(audition)

	var fullscreen_row := HBoxContainer.new()
	fullscreen_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fullscreen_row.add_theme_constant_override("separation", 12)
	container.add_child(fullscreen_row)
	fullscreen_row.add_child(_label("Fullscreen", LABEL_FONT_SIZE))
	fullscreen_checkbox = CheckBox.new()
	_style_toggle(fullscreen_checkbox)
	fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)
	fullscreen_row.add_child(fullscreen_checkbox)

	var debug_row := HBoxContainer.new()
	debug_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	debug_row.add_theme_constant_override("separation", 12)
	container.add_child(debug_row)
	debug_row.add_child(_label("Debug Monitor", LABEL_FONT_SIZE))
	debug_monitor_checkbox = CheckBox.new()
	_style_toggle(debug_monitor_checkbox)
	debug_monitor_checkbox.toggled.connect(_on_debug_monitor_toggled)
	debug_row.add_child(debug_monitor_checkbox)

	var don_row := HBoxContainer.new()
	don_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	don_row.add_theme_constant_override("separation", 12)
	container.add_child(don_row)
	don_row.add_child(_label("Don", LABEL_FONT_SIZE))
	don_button = Button.new()
	_style_button(don_button)
	don_button.pressed.connect(_on_don_bind_pressed)
	don_row.add_child(don_button)

	var ka_row := HBoxContainer.new()
	ka_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ka_row.add_theme_constant_override("separation", 12)
	container.add_child(ka_row)
	ka_row.add_child(_label("Ka", LABEL_FONT_SIZE))
	ka_button = Button.new()
	_style_button(ka_button)
	ka_button.pressed.connect(_on_ka_bind_pressed)
	ka_row.add_child(ka_button)

	_style_volume(master_volume_slider, ComicStyle.GOLD)
	_style_volume(music_volume_slider, ComicStyle.BLUE)
	_style_volume(sfx_volume_slider, ComicStyle.PINK)
	_load_from_config()
	_sync_ui_from_state()


func _unhandled_input(event: InputEvent) -> void:
	if pending_keybind_action.is_empty() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
		return
	if pending_keybind_action == "" and _is_fullscreen_shortcut(event):
		_toggle_fullscreen_from_shortcut()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()
		return
	if pending_keybind_action == "":
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	var key_event := event as InputEventKey
	if key_event.keycode == KEY_ESCAPE:
		MenuSfx.cue(self, MenuSfx.BACK)
		pending_keybind_action = ""
		_sync_ui_from_state()
		return

	if key_event.keycode == 0:
		return

	_bind_key(key_event.keycode)
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	pending_keybind_action = ""
	_sync_ui_from_state()
	emit_signal("options_changed")


func _load_from_config() -> void:
	chart_offset_ms = int(_read_int("chart_offset_ms", DEFAULT_CHART_OFFSET_MS))
	input_offset_ms = int(_read_int("input_offset_ms", DEFAULT_INPUT_OFFSET_MS))
	master_volume = float(_read_float("master_volume", DEFAULT_MASTER_VOLUME))
	music_volume = float(_read_float("music_volume", DEFAULT_MUSIC_VOLUME))
	sfx_volume = float(_read_float("sfx_volume", DEFAULT_SFX_VOLUME))
	fullscreen = bool(_read_bool("fullscreen", DEFAULT_FULLSCREEN))
	show_debug_monitor = bool(_read_bool("show_debug_monitor", DEFAULT_SHOW_DEBUG_MONITOR))
	don_keys = _read_key_list("don_keys", DEFAULT_DON_KEYS.duplicate())
	ka_keys = _read_key_list("ka_keys", DEFAULT_KA_KEYS.duplicate())


func _sync_ui_from_state() -> void:
	if is_syncing_ui:
		return
	is_syncing_ui = true

	chart_offset_spin.value = chart_offset_ms
	input_offset_spin.value = input_offset_ms
	master_volume_slider.value = clamp(master_volume, 0.0, 1.0)
	music_volume_slider.value = clamp(music_volume, 0.0, 1.0)
	sfx_volume_slider.value = clamp(sfx_volume, 0.0, 1.0)
	kit_select.select(maxi(0, GameConfig.DRUM_KITS.keys().find(_read_config_property("drum_kit"))))
	fullscreen_checkbox.button_pressed = fullscreen
	fullscreen_checkbox.text = "On" if fullscreen else "Off"
	debug_monitor_checkbox.button_pressed = show_debug_monitor
	debug_monitor_checkbox.text = "On" if show_debug_monitor else "Off"

	master_volume_label.text = "Master: %d%%" % int(round(master_volume * 100.0))
	music_volume_label.text = "Music: %d%%" % int(round(music_volume * 100.0))
	sfx_volume_label.text = "SFX: %d%%" % int(round(sfx_volume * 100.0))
	don_button.text = _key_button_text("Don", _key_list_to_text(don_keys), pending_keybind_action == "don")
	ka_button.text = _key_button_text("Ka", _key_list_to_text(ka_keys), pending_keybind_action == "ka")

	is_syncing_ui = false


func _on_chart_offset_changed(value: float) -> void:
	if is_syncing_ui:
		return
	chart_offset_ms = int(value)
	_write_config("chart_offset_ms", chart_offset_ms)
	MenuSfx.cue(self, MenuSfx.MOVE)
	emit_signal("options_changed")


func _on_input_offset_changed(value: float) -> void:
	if is_syncing_ui:
		return
	input_offset_ms = int(value)
	_write_config("input_offset_ms", input_offset_ms)
	MenuSfx.cue(self, MenuSfx.MOVE)
	emit_signal("options_changed")


func _on_master_volume_changed(value: float) -> void:
	if is_syncing_ui:
		return
	master_volume = clamp(value, 0.0, 1.0)
	master_volume_label.text = "Master: %d%%" % int(round(master_volume * 100.0))
	_write_config("master_volume", master_volume)
	emit_signal("options_changed")


func _on_music_volume_changed(value: float) -> void:
	if is_syncing_ui:
		return
	music_volume = clamp(value, 0.0, 1.0)
	music_volume_label.text = "Music: %d%%" % int(round(music_volume * 100.0))
	_write_config("music_volume", music_volume)
	emit_signal("options_changed")


func _on_sfx_volume_changed(value: float) -> void:
	if is_syncing_ui:
		return
	sfx_volume = clamp(value, 0.0, 1.0)
	sfx_volume_label.text = "SFX: %d%%" % int(round(sfx_volume * 100.0))
	_write_config("sfx_volume", sfx_volume)
	if not _dragging_sfx:
		MenuSfx.cue(self, MenuSfx.MOVE)
	emit_signal("options_changed")


func _on_kit_selected(index: int) -> void:
	_write_config("drum_kit", kit_select.get_item_metadata(index))
	_audition_drum("don")
	options_changed.emit()


func _audition_drum(lane_name: String) -> void:
	var kit: String = kit_select.get_selected_metadata()
	kit_preview.stream = _sound_theme.drum_sound(kit, lane_name)
	if kit_preview.stream != null and kit_preview.is_inside_tree():
		kit_preview.play()


func _on_fullscreen_toggled(value: bool) -> void:
	if is_syncing_ui:
		return
	MenuSfx.cue(self, MenuSfx.CONFIRM if value else MenuSfx.BACK)
	fullscreen = value
	fullscreen_checkbox.text = "On" if value else "Off"
	_write_config("fullscreen", fullscreen)
	emit_signal("options_changed")


func _toggle_fullscreen_from_shortcut() -> void:
	if config != null and config.has_method("toggle_fullscreen"):
		config.toggle_fullscreen()
	else:
		fullscreen = not fullscreen
		_write_config("fullscreen", fullscreen)
	_load_from_config()
	MenuSfx.cue(self, MenuSfx.CONFIRM if fullscreen else MenuSfx.BACK)
	_sync_ui_from_state()
	_layout_options_panel()
	emit_signal("options_changed")


func _on_debug_monitor_toggled(value: bool) -> void:
	if is_syncing_ui:
		return
	MenuSfx.cue(self, MenuSfx.CONFIRM if value else MenuSfx.BACK)
	show_debug_monitor = value
	debug_monitor_checkbox.text = "On" if value else "Off"
	_write_config("show_debug_monitor", show_debug_monitor)
	emit_signal("options_changed")


func _on_don_bind_pressed() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	pending_keybind_action = "don"
	_sync_ui_from_state()


func _on_ka_bind_pressed() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	pending_keybind_action = "ka"
	_sync_ui_from_state()


func _on_back_pressed() -> void:
	MenuSfx.cue(self, MenuSfx.BACK)
	var state := get_node("/root/SessionState")
	var destination := "res://scenes/SongSelect.tscn" if state.options_from_song_select else "res://scenes/Main.tscn"
	state.options_from_song_select = false
	get_tree().change_scene_to_file(destination)


func _bind_key(keycode: int) -> void:
	if pending_keybind_action == "don":
		don_keys = [keycode]
		_write_config("don_keys", don_keys.duplicate())
	elif pending_keybind_action == "ka":
		ka_keys = [keycode]
		_write_config("ka_keys", ka_keys.duplicate())


func _key_button_text(prefix: String, key_names: String, is_pending: bool) -> String:
	if is_pending:
		return "%s: press a key..." % prefix
	return "%s: %s" % [prefix, key_names]


func _read_int(key: String, fallback: int) -> int:
	var value: Variant = _read_config_property(key)
	if value is int:
		return int(value)
	if value is float:
		return int(value)
	return fallback


func _read_float(key: String, fallback: float) -> float:
	var value: Variant = _read_config_property(key)
	if value is float:
		return float(value)
	if value is int:
		return float(value)
	return fallback


func _read_bool(key: String, fallback: bool) -> bool:
	var value: Variant = _read_config_property(key)
	if value is bool:
		return bool(value)
	return fallback


func _read_key_list(key: String, fallback: Array) -> Array:
	var value: Variant = _read_config_property(key)
	if value is Array:
		return (value as Array).duplicate()
	if value is PackedInt32Array:
		return Array(value)
	return fallback.duplicate()


func _read_config_property(property_name: String) -> Variant:
	if config == null:
		return null
	for property in config.get_property_list():
		if String(property["name"]) == property_name:
			return config.get(property_name)
	return null


func _write_config(key: String, value: Variant) -> void:
	if config == null:
		return
	for property in config.get_property_list():
		if String(property["name"]) == key:
			config.set(key, value)
			if config.has_method("save_config"):
				config.save_config()
			if config.has_method("apply_to_project"):
				config.apply_to_project()
			return


func _key_list_to_text(keys: Array) -> String:
	if keys.is_empty():
		return "unbound"
	var labels: PackedStringArray = PackedStringArray()
	for key in keys:
		labels.append(_key_name(int(key)))
	return ", ".join(labels)


func _key_name(keycode: int) -> String:
	if keycode == KEY_SPACE:
		return "Space"
	if keycode == KEY_ENTER:
		return "Enter"
	if keycode == KEY_BACKSPACE:
		return "Backspace"
	if keycode == KEY_TAB:
		return "Tab"
	if keycode >= KEY_A and keycode <= KEY_Z:
		return char(keycode)
	if keycode >= KEY_0 and keycode <= KEY_9:
		return char(keycode)
	if keycode == 0:
		return "Unbound"
	return "Key %d" % keycode


func _is_fullscreen_shortcut(event: InputEvent) -> bool:
	if not event is InputEventKey:
		return false
	var key_event := event as InputEventKey
	return key_event.pressed and not key_event.echo and key_event.keycode == KEY_F11


func _label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(LABEL_MIN_WIDTH, 42)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_override("font", ComicStyle.display_font())
	label.add_theme_color_override("font_color", ComicStyle.PAPER)
	label.add_theme_font_size_override("font_size", font_size)
	return label


func _style_button(button: Button) -> void:
	button.custom_minimum_size = Vector2(180, 50)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", CONTROL_FONT_SIZE)
	ComicStyle.button(button)


func _style_volume(slider: HSlider, accent: Color) -> void:
	slider.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.drag_ended.connect(func(changed: bool):
		if changed:
			MenuSfx.cue(self, MenuSfx.MOVE)
	)
	var track := ComicStyle.strip(ComicStyle.TAPE)
	track.modulate_color = Color("#716885")
	track.content_margin_top = 13
	track.content_margin_bottom = 13
	slider.add_theme_stylebox_override("slider", track)
	var fill := ComicStyle.strip(ComicStyle.TAPE)
	fill.modulate_color = accent
	slider.add_theme_stylebox_override("grabber_area", fill)
	var highlight := fill.duplicate() as StyleBoxTexture
	highlight.modulate_color = accent.lightened(0.33)
	slider.add_theme_stylebox_override("grabber_area_highlight", highlight)
	slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Let Slider handle dragging and clamp the record's center to the track.
	var handle := ImageTexture.create_from_image(Image.create_empty(34, 34, false, Image.FORMAT_RGBA8))
	slider.add_theme_icon_override("grabber", handle)
	slider.add_theme_icon_override("grabber_highlight", handle)
	slider.draw.connect(func():
		var x := lerpf(17, slider.size.x - 17, slider.ratio)
		for i in range(1, 10):
			var tick := Vector2(lerpf(17, slider.size.x - 17, i / 10.0), slider.size.y / 2)
			slider.draw_line(tick + Vector2(3, -7), tick + Vector2(-3, 7), Color(ComicStyle.INK, 0.68), 2, true)
		_draw_record(slider, Vector2(x, slider.size.y / 2), accent)
	)


func _draw_record(control: Control, center: Vector2, accent: Color) -> void:
	var active := control.has_focus() or control.get_viewport().gui_get_hovered_control() == control
	control.draw_circle(center + Vector2(1, 2), 17, Color.BLACK, true, -1, true)
	control.draw_circle(center, 17 if active else 15, ComicStyle.PAPER, true, -1, true)
	control.draw_circle(center, 13.5, ComicStyle.INK, true, -1, true)
	for radius in [9, 11]:
		control.draw_arc(center, radius, 3.4, 4.6, 12, Color("#a29aad"), 1.3, true)
		control.draw_arc(center, radius, 0.3, 1.2, 12, Color("#81768c"), 1.3, true)
	control.draw_circle(center, 7, accent, true, -1, true)
	control.draw_circle(center, 2.5, ComicStyle.INK, true, -1, true)


func _style_toggle(toggle: CheckBox) -> void:
	toggle.custom_minimum_size = Vector2(133, 44)
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_END
	toggle.alignment = HORIZONTAL_ALIGNMENT_CENTER
	toggle.add_theme_font_size_override("font_size", CONTROL_FONT_SIZE)
	ComicStyle.button(toggle)
	toggle.flat = false
	var blank := ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	toggle.add_theme_icon_override("checked", blank)
	toggle.add_theme_icon_override("unchecked", blank)
	var on := ComicStyle.strip(ComicStyle.TAPE)
	on.modulate_color = Color("#56ffc5")
	on.content_margin_right = 38
	toggle.add_theme_stylebox_override("pressed", on)
	toggle.add_theme_stylebox_override("hover_pressed", on)
	toggle.draw.connect(func():
		var x := toggle.size.x - 24 if toggle.button_pressed else 24.0
		_draw_record(toggle, Vector2(x, toggle.size.y / 2), ComicStyle.BLUE if toggle.button_pressed else ComicStyle.PINK)
	)


func _arrow_icon(turn: int, width: int) -> ImageTexture:
	var icon := ComicStyle.cutout(ComicStyle.BEAT_INK, ComicStyle.ARROW).get_image()
	icon.resize(width, roundi(width * 0.75), Image.INTERPOLATE_LANCZOS)
	if turn != 0:
		icon.rotate_90(CLOCKWISE if turn > 0 else COUNTERCLOCKWISE)
	return ImageTexture.create_from_image(icon)


func _style_spin_box(spin_box: SpinBox) -> void:
	spin_box.custom_minimum_size = Vector2(180, 50)
	spin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin_box.add_theme_font_size_override("font_size", CONTROL_FONT_SIZE)
	spin_box.add_theme_constant_override("buttons_width", 38)
	var up := _arrow_icon(-1, 24)
	var down := _arrow_icon(1, 24)
	for state in ["", "_hover", "_pressed"]:
		spin_box.add_theme_icon_override("up" + state, up)
		spin_box.add_theme_icon_override("down" + state, down)
	for side in ["up", "down"]:
		spin_box.add_theme_stylebox_override(side + "_background_hovered", ComicStyle.strip(ComicStyle.TAPE))
		var pressed := ComicStyle.strip(ComicStyle.TAPE)
		pressed.modulate_color = ComicStyle.PINK
		spin_box.add_theme_stylebox_override(side + "_background_pressed", pressed)
	var field := spin_box.get_line_edit()
	var tape := ComicStyle.strip(ComicStyle.TAPE)
	tape.content_margin_left = 42
	tape.content_margin_right = 42
	field.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	field.add_theme_stylebox_override("normal", tape)
	field.add_theme_stylebox_override("focus", ComicStyle.strip(ComicStyle.PAINT))
	field.add_theme_font_override("font", ComicStyle.display_font())
	field.add_theme_color_override("font_color", ComicStyle.INK)
	field.add_theme_color_override("caret_color", ComicStyle.INK)
	field.add_theme_font_size_override("font_size", CONTROL_FONT_SIZE)


func _add_background() -> Panel:
	var texture := SongStage.load_texture("rooftop")
	if texture is Texture2D:
		var background := TextureRect.new()
		background.name = "Background"
		background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background.stretch_mode = TextureRect.STRETCH_SCALE
		background.texture = texture
		add_child(background)
		background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		var fallback := ColorRect.new()
		fallback.name = "Background"
		fallback.color = Color(0.035, 0.04, 0.055)
		fallback.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(fallback)

	var dim := ColorRect.new()
	dim.name = "BackgroundDim"
	dim.color = Color(0.0, 0.0, 0.0, 0.36)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	options_panel = Panel.new()
	options_panel.name = "OptionsPanel"
	options_panel.size = OPTIONS_PANEL_SIZE
	options_panel.add_theme_stylebox_override("panel", ComicStyle.box(ComicStyle.INK, ComicStyle.INK, 0))
	ComicStyle.ink_cut(options_panel, 22, 0)
	for tint in [ComicStyle.PINK, ComicStyle.PAPER]:
		var paper := ColorRect.new()
		paper.color = tint
		paper.size = OPTIONS_PANEL_SIZE + Vector2(18, 18)
		paper.position = Vector2(-1, -2) if tint == ComicStyle.PINK else Vector2(-9, -9)
		paper.show_behind_parent = true
		paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ComicStyle.ink_cut(paper, 22, 3)
		options_panel.add_child(paper)
	add_child(options_panel)
	_layout_options_panel()
	return options_panel


func _layout_options_panel() -> void:
	if options_panel == null:
		return
	var viewport_size := size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		viewport_size = VIEWPORT_SIZE
	options_panel.position = (viewport_size - OPTIONS_PANEL_SIZE) * 0.5
