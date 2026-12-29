extends Control
class_name SongSelect

const SongFolderScanner := preload("res://scripts/song/song_folder_scanner.gd")
const SongEntry := preload("res://scripts/song/song_entry.gd")
const SongCourse := preload("res://scripts/song/song_course.gd")
const AudioFile := preload("res://scripts/audio/audio_file.gd")

const SongStage := preload("res://scripts/theme/song_stage.gd")
const ComicStyle := preload("res://scripts/ui/comic_style.gd")
const MenuSfx := preload("res://scripts/audio/menu_sfx.gd")
const CourseBadge := preload("res://scripts/ui/course_badge.gd")
const SongJackets := preload("res://scripts/ui/song_jackets.gd")
const INK := ComicStyle.INK
const PAPER := ComicStyle.PAPER
const DEFAULT_SONG_ROOTS := ["res://songs", "res://local_songs", "user://songs"]
const ACTIVE_Y := 93.0
const NEXT_Y := 449.0

var songs: Array[SongEntry] = []
var selected_song_index := 0
var selected_course_index := 0
var title_label: Label
var subtitle_label: Label
var detail_label: Label
var metadata_label: Label
var selected_difficulty_label: Label
var index_label: Label
var previous_button: Button
var next_button: Button
var previous_course_button: Button
var next_course_button: Button
var scroll_tween: Tween
var outgoing_card: Panel
var swipe_start := Vector2.ZERO
var swipe_finger := -1
var cover_rect: TextureRect
var visible_jackets: Dictionary[SongEntry, Texture2D] = {}
var background: TextureRect
var stage_buttons: Dictionary[String, Button] = {}
var stage_config_path := SongStage.CONFIG_PATH
var stage_id := ""
var stage_choice := "auto"
var song_wheel: Control
var active_card: Panel
var course_scroll: ScrollContainer
var course_strip: HBoxContainer
var play_button: Button
var options_button: Button
var preview_player: AudioStreamPlayer
var preview_fade_tween: Tween
var preview_audio_key := ""
var preview_position_sec := 0.0
var preview_restart_count := 0
var auto_load_on_ready := true


func _ready() -> void:
	build()
	if auto_load_on_ready:
		load_song_roots(default_song_roots())
		if not play_button.disabled:
			play_button.grab_focus()
		else:
			options_button.grab_focus()


func build() -> void:
	if title_label != null:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_add_background()
	_add_background_dim(0.74)
	var root := Control.new()
	root.name = "Root"
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	root.offset_left = -640
	root.offset_top = -360
	root.offset_right = 640
	root.offset_bottom = 360
	var heading := ComicStyle.sticker(ComicStyle.STAGE_INK, ComicStyle.SONG_SELECT, Rect2(34, 5, 306, 81))
	heading.accessibility_name = "Song Select"
	root.add_child(heading)
	index_label = _label(root, "", Vector2(350, 27), 22, Vector2(112, 40), INK)
	index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	index_label.add_theme_font_override("font", ComicStyle.display_font())
	index_label.add_theme_stylebox_override("normal", ComicStyle.strip(ComicStyle.PAINT))
	index_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	options_button = _menu_sticker(root, "Options", ComicStyle.OPTIONS, Rect2(1054, 14, 180, 58))
	options_button.pressed.connect(open_options)

	song_wheel = Control.new()
	song_wheel.name = "SongCards"
	song_wheel.position = Vector2(40, 110)
	song_wheel.size = Vector2(870, 545)
	song_wheel.clip_contents = true
	root.add_child(song_wheel)
	previous_button = _neighbor_card(-1, 2)
	next_button = _neighbor_card(1, NEXT_Y)
	active_card = _panel(song_wheel, "SelectedCard", Vector2(3, ACTIVE_Y), Vector2(854, 341))
	cover_rect = _art(active_card, Vector2(9, 9), Vector2(336, 323), 18)
	cover_rect.name = "CoverImage"
	title_label = _label(active_card, "No songs", Vector2(354, 12), 37, Vector2(477, 75), INK)
	title_label.add_theme_font_override("font", ComicStyle.display_font())
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_label.max_lines_visible = 2
	subtitle_label = _label(active_card, "", Vector2(356, 88), 20, Vector2(470, 30), INK)
	metadata_label = _label(active_card, "", Vector2(356, 121), 16, Vector2(470, 24), Color("#65574b"))
	_rule(active_card, Vector2(355, 154), 472, INK)
	var difficulty := _label(active_card, "Difficulty", Vector2(356, 159), 20, Vector2(130, 27), INK)
	difficulty.add_theme_font_override("font", ComicStyle.display_font())
	selected_difficulty_label = _label(active_card, "", Vector2(486, 159), 21, Vector2(341, 27), INK)
	selected_difficulty_label.add_theme_font_override("font", ComicStyle.display_font())
	selected_difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	previous_course_button = _course_arrow("Previous difficulty", 354)
	previous_course_button.rotation = PI
	next_course_button = _course_arrow("Next difficulty", 782)
	previous_course_button.pressed.connect(select_previous_course)
	next_course_button.pressed.connect(select_next_course)
	course_scroll = ScrollContainer.new()
	course_scroll.name = "CourseScroll"
	course_scroll.position = Vector2(411, 189)
	course_scroll.size = Vector2(363, 77)
	course_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	course_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	active_card.add_child(course_scroll)
	course_strip = HBoxContainer.new()
	course_strip.name = "CourseStrip"
	course_strip.add_theme_constant_override("separation", 3)
	course_scroll.add_child(course_strip)
	detail_label = _label(active_card, "", Vector2(354, 275), 15, Vector2(262, 46), Color("#92342b"))
	play_button = _menu_sticker(active_card, "Play", ComicStyle.PLAY, Rect2(636, 268, 191, 62))
	play_button.disabled = true
	play_button.pressed.connect(start_selected_course)

	var stage_caption := _label(root, "Stage", Vector2(938, 101), 36, Vector2(158, 51))
	stage_caption.add_theme_font_override("font", ComicStyle.display_font())
	var auto_button := Button.new()
	auto_button.text = "Auto"
	auto_button.position = Vector2(1130, 107)
	auto_button.size = Vector2(104, 45)
	auto_button.focus_mode = Control.FOCUS_NONE
	auto_button.add_theme_font_size_override("font_size", 23)
	ComicStyle.button(auto_button)
	root.add_child(auto_button)
	auto_button.tooltip_text = "Use this chart's automatic stage"
	auto_button.toggle_mode = true
	auto_button.pressed.connect(_choose_stage.bind("auto"))
	stage_buttons["auto"] = auto_button
	for idx in range(1, SongStage.OPTIONS.size()):
		var id: String = SongStage.OPTIONS[idx]
		var button := Button.new()
		button.name = id.capitalize()
		button.position = Vector2(939, 164 + (idx - 1) * 164)
		button.size = Vector2(296, 150)
		button.focus_mode = Control.FOCUS_NONE
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.toggle_mode = true
		button.accessibility_name = id.capitalize() + " stage"
		var lean := -10 if idx == 2 else 16
		ComicStyle.ink_cut(button, lean, 2)
		var plain := ComicStyle.box(PAPER, INK, 0)
		button.add_theme_stylebox_override("normal", plain)
		button.add_theme_stylebox_override("disabled", plain)
		button.add_theme_stylebox_override("hover", ComicStyle.box(ComicStyle.BLUE, INK, 0))
		var marked := ComicStyle.box(ComicStyle.GOLD, INK, 0)
		button.add_theme_stylebox_override("pressed", marked)
		button.add_theme_stylebox_override("hover_pressed", marked)
		root.add_child(button)
		var image := _art(button, Vector2(7, 7), Vector2(282, 136), lean)
		image.texture = SongStage.load_texture(id)
		var caption := _label(button, id.capitalize(), Vector2(-5, 2), 21, Vector2(118, 38), INK)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		caption.rotation_degrees = 2.0 if idx == 2 else -4.0
		caption.add_theme_font_override("font", ComicStyle.display_font())
		caption.add_theme_stylebox_override("normal", ComicStyle.strip(ComicStyle.TAPE))
		button.pressed.connect(_choose_stage.bind(id))
		stage_buttons[id] = button

	var hints := [["↑ ↓", "Song"], ["← →", "Difficulty"], ["Enter", "Play"], ["S", "Stage"], ["O", "Options"], ["Esc", "Back"]]
	for i in hints.size():
		var key := _label(root, hints[i][0], Vector2(45 + 196 * i, 663), 20, Vector2(76, 37), INK)
		key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		key.add_theme_stylebox_override("normal", ComicStyle.strip(ComicStyle.PAINT))
		if i >= 2:
			key.add_theme_font_override("font", ComicStyle.display_font())
		var hint := _label(root, hints[i][1], Vector2(125 + 196 * i, 663), 21, Vector2(110, 37))
		hint.add_theme_font_override("font", ComicStyle.display_font())
	preview_player = AudioStreamPlayer.new()
	preview_player.name = "PreviewPlayer"
	_ensure_audio_bus("Music")
	preview_player.bus = "Music"
	add_child(preview_player)


func _neighbor_card(step: int, y: float) -> Button:
	var card := Button.new()
	card.position = Vector2(27, y)
	card.size = Vector2(810, 77)
	card.focus_mode = Control.FOCUS_NONE
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	ComicStyle.ink_cut(card, 18, 2.5, true)
	card.add_theme_stylebox_override("normal", ComicStyle.box(Color("#d7cab5"), INK, 0))
	card.add_theme_stylebox_override("hover", ComicStyle.box(PAPER, INK, 0))
	card.add_theme_stylebox_override("pressed", ComicStyle.box(ComicStyle.GOLD, INK, 0))
	song_wheel.add_child(card)
	var jacket := _art(card, Vector2(6, 6), Vector2(110, 65), 18)
	jacket.name = "Jacket"
	var title := _label(card, "", Vector2(121, 4), 26, Vector2(615, 69), INK)
	title.name = "SongTitle"
	title.add_theme_font_override("font", ComicStyle.display_font())
	var arrow := ComicStyle.sticker(ComicStyle.BEAT_INK, ComicStyle.ARROW, Rect2(748, 21, 46, 35))
	arrow.pivot_offset = arrow.size * 0.5
	arrow.rotation_degrees = step * 90
	card.add_child(arrow)
	card.pressed.connect(_change_song.bind(step))
	return card


func load_songs(root_path: String) -> void:
	songs = SongFolderScanner.scan(root_path)
	_restore_selection()
	_update_selection()


static func default_song_roots() -> Array:
	return DEFAULT_SONG_ROOTS.duplicate()


func load_song_roots(root_paths: Array) -> void:
	songs = []
	for root_path in root_paths:
		songs.append_array(SongFolderScanner.scan(String(root_path)))
	_prefer_identical_local_packs()
	songs.sort_custom(func(a: SongEntry, b: SongEntry) -> bool: return a.title.naturalnocasecmp_to(b.title) < 0)
	_restore_selection()
	_update_selection()


func _prefer_identical_local_packs() -> void:
	# Imported OGG and PNG sources are unavailable as raw bytes in an export.
	# Keep the local path (and its score key) only for the exact playtest pack.
	var originals := {
		"block-party-beat": ["84d7b2151c88ec67cff819df7c62a0429c02a7944b9f59db154edaa47e30c4fc", "a2478f396e5634130b943620c6557760808d94e1ffc32e0139f9c2f99d7ce85e"],
		"rooftop-rush": ["d4117ed6e0e339f84ad2bc84d2f7eeb68b5e58e7f84e4a6afbf6ea5e65a97fb9", "d15b28c79f5cc9199a1efaf67ee0afd893b5a82ca08c3c55f571ef558797ad15"],
		"midnight-alibi": ["df9e96ccae03ce5b974afafc8a5c8107a62c6495cbd028040f7dafc6b8f47778", "ec98ab719f91936ad076f7c2e9034c1ba5e037e28147efebe01409ed038d819b"],
	}
	var bundled := {}
	var duplicates: Array[SongEntry] = []
	for song in songs:
		if song.folder_path.begins_with("res://songs/"):
			bundled[song.folder_path.get_file()] = song
	for song in songs:
		var id := song.folder_path.get_file()
		if not song.folder_path.begins_with("user://songs/") or not originals.has(id) or not bundled.has(id):
			continue
		var chart := song.folder_path.path_join(id + ".tja")
		var builtin: SongEntry = bundled[id]
		if song.courses.size() != builtin.courses.size() or song.courses[0].tja_path != chart:
			continue
		if FileAccess.get_sha256(chart) == FileAccess.get_sha256(builtin.courses[0].tja_path) \
				and song.preview_audio_path == song.folder_path.path_join(id + ".ogg") \
				and song.cover_path == song.folder_path.path_join("cover.png") \
				and FileAccess.get_sha256(song.preview_audio_path) == originals[id][0] \
				and FileAccess.get_sha256(song.cover_path) == originals[id][1]:
			duplicates.append(builtin)
	for duplicate in duplicates:
		songs.erase(duplicate)


func _restore_selection() -> void:
	selected_song_index = 0
	selected_course_index = 0
	var state := get_node_or_null("/root/SessionState") if is_inside_tree() else null
	if state == null or state.selected_tja_path == "":
		return
	for song_index in songs.size():
		var courses := songs[song_index].courses
		for i in courses.size():
			var course := courses[i]
			if course.tja_path == state.selected_tja_path:
				selected_song_index = song_index
				selected_course_index = i
				if course.course == state.selected_course_name and (course.course_index < 0 or course.course_index == state.selected_course_index):
					return


func select_next_song() -> void:
	_change_song(1)


func select_previous_song() -> void:
	_change_song(-1)


func _change_song(offset: int) -> void:
	if songs.size() < 2 or offset == 0:
		return
	MenuSfx.cue(self, MenuSfx.MOVE)
	var previous := active_card.duplicate(Node.DUPLICATE_SCRIPTS) as Panel
	previous.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	selected_song_index = posmod(selected_song_index + offset, songs.size())
	selected_course_index = 0
	_update_selection()
	# The incoming card enters from its former place in the stack.
	var forward := offset > 0
	outgoing_card = previous
	song_wheel.add_child(outgoing_card)
	song_wheel.move_child(outgoing_card, active_card.get_index())
	outgoing_card.position = active_card.position
	active_card.position.y = NEXT_Y if forward else 79.0 - active_card.size.y
	previous_button.position.y = ACTIVE_Y if forward else -previous_button.size.y
	next_button.position.y = song_wheel.size.y if forward else ACTIVE_Y + active_card.size.y - next_button.size.y
	scroll_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	scroll_tween.tween_property(active_card, "position:y", ACTIVE_Y, 0.24)
	scroll_tween.tween_property(previous_button, "position:y", 2.0, 0.24)
	scroll_tween.tween_property(next_button, "position:y", NEXT_Y, 0.24)
	scroll_tween.tween_property(outgoing_card, "position:y", 79.0 - active_card.size.y if forward else NEXT_Y, 0.24)
	scroll_tween.tween_property(outgoing_card, "modulate:a", 0.0, 0.12).set_delay(0.12)
	scroll_tween.chain().tween_callback(_clear_outgoing)


func _clear_outgoing() -> void:
	if outgoing_card != null:
		outgoing_card.hide()
		outgoing_card.queue_free()
		outgoing_card = null


func _input(event: InputEvent) -> void:
	if song_wheel == null:
		return
	# Focused GUI buttons consume arrows before _unhandled_input.
	if event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		_unhandled_input(event)
		if not play_button.disabled:
			play_button.grab_focus()
		get_viewport().set_input_as_handled()
		return
	var pointer := -1
	var pressed := false
	var at := Vector2.ZERO
	if event is InputEventMouseButton:
		at = event.position
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if song_wheel.get_global_rect().has_point(at):
				_change_song(1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)
				get_viewport().set_input_as_handled()
			return
		if event.button_index != MOUSE_BUTTON_LEFT or event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		pointer = -2
		pressed = event.pressed
	elif event is InputEventScreenTouch:
		pointer = event.index
		pressed = event.pressed
		at = event.position
		if event.canceled:
			swipe_finger = -1
			return
	else:
		return
	if pressed and swipe_finger == -1 and song_wheel.get_global_rect().has_point(at):
		swipe_finger = pointer
		swipe_start = at
	elif not pressed and swipe_finger == pointer:
		swipe_finger = -1
		var travel := at - swipe_start
		if absf(travel.y) >= 48.0 and absf(travel.y) > absf(travel.x):
			_change_song(-signi(roundi(travel.y)))
			get_viewport().set_input_as_handled()


func select_next_course() -> void:
	var song := selected_song()
	if song == null or song.courses.is_empty():
		return
	_select_course(posmod(selected_course_index + 1, song.courses.size()))


func select_previous_course() -> void:
	var song := selected_song()
	if song == null or song.courses.is_empty():
		return
	_select_course(posmod(selected_course_index - 1, song.courses.size()))


func selected_song() -> SongEntry:
	if songs.is_empty():
		return null
	return songs[clamp(selected_song_index, 0, songs.size() - 1)]


func selected_course() -> SongCourse:
	var song := selected_song()
	if song == null or song.courses.is_empty():
		return null
	return song.courses[clamp(selected_course_index, 0, song.courses.size() - 1)]


func start_selected_course() -> void:
	if not apply_selected_course_to_session():
		return
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	get_tree().change_scene_to_file("res://scenes/Gameplay.tscn")


func open_options() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	var state := get_node("/root/SessionState")
	_remember_course(state, selected_course())
	state.options_from_song_select = true
	get_tree().change_scene_to_file("res://scenes/Options.tscn")


func apply_selected_course_to_session() -> bool:
	var course := selected_course()
	if course == null:
		return false
	if not course.can_launch():
		return false
	var state := get_tree().root.get_node_or_null("SessionState")
	_remember_course(state, course)
	return state != null


func _remember_course(state: Node, course: SongCourse) -> void:
	if state == null or course == null:
		return
	state.selected_tja_path = course.tja_path
	state.selected_audio_path = course.wave
	state.selected_course_name = course.course
	state.selected_course_index = course.course_index if course.course_index >= 0 else selected_course_index
	state.selected_cover_path = selected_song().cover_path


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		MenuSfx.cue(self, MenuSfx.BACK)
		get_viewport().set_input_as_handled()
		get_tree().change_scene_to_file("res://scenes/Main.tscn")
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_O:
		get_viewport().set_input_as_handled()
		open_options()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_S and not stage_buttons["auto"].disabled:
		_choose_stage(SongStage.OPTIONS[posmod(SongStage.OPTIONS.find(stage_choice) + 1, SongStage.OPTIONS.size())])
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		select_next_song()
	elif event.is_action_pressed("ui_up"):
		select_previous_song()
	elif event.is_action_pressed("ui_right"):
		select_next_course()
	elif event.is_action_pressed("ui_left"):
		select_previous_course()
	elif event.is_action_pressed("ui_accept"):
		start_selected_course()


func _update_selection() -> void:
	build()
	if scroll_tween:
		scroll_tween.kill()
	_clear_outgoing()
	active_card.position.y = ACTIVE_Y
	previous_button.position.y = 2.0
	next_button.position.y = NEXT_Y
	var jackets: Dictionary[SongEntry, Texture2D] = {}
	if not songs.is_empty():
		for step in [-1, 0, 1]:
			var entry := songs[posmod(selected_song_index + step, songs.size())]
			if not jackets.has(entry):
				jackets[entry] = visible_jackets[entry] if visible_jackets.has(entry) else SongJackets.texture_for(entry)
	visible_jackets = jackets
	index_label.text = "%02d / %02d" % [selected_song_index + 1, songs.size()] if not songs.is_empty() else "0 / 0"
	for step: int in [-1, 1]:
		var card := previous_button if step < 0 else next_button
		card.visible = songs.size() > 1
		if card.visible:
			var neighbor := songs[posmod(selected_song_index + step, songs.size())]
			(card.get_node("Jacket") as TextureRect).texture = visible_jackets[neighbor]
			(card.get_node("SongTitle") as Label).text = _normalize_display_text(neighbor.title)
			card.accessibility_name = neighbor.title
		else:
			(card.get_node("Jacket") as TextureRect).texture = null
	var song := selected_song()
	if song == null:
		cover_rect.texture = null
		title_label.text = "No songs"
		title_label.tooltip_text = ""
		subtitle_label.text = ""
		detail_label.text = ""
		metadata_label.text = ""
		selected_difficulty_label.text = ""
		_update_stage()
		_update_course_strip(null)
		play_button.disabled = true
		_stop_preview()
		return
	cover_rect.texture = visible_jackets[song]
	title_label.text = _normalize_display_text(song.title)
	title_label.tooltip_text = title_label.text
	subtitle_label.text = _normalize_display_text(song.subtitle)
	_update_course_strip(song)
	_select_course(selected_course_index)
	_update_preview(song)


func _select_course(index: int) -> void:
	if index != selected_course_index:
		MenuSfx.cue(self, MenuSfx.MOVE)
	selected_course_index = index
	var course := selected_course()
	_update_stage()
	metadata_label.text = _metadata_text(selected_song(), course.genre if course != null else "")
	play_button.disabled = course == null or not course.can_launch()
	if course == null:
		selected_difficulty_label.text = ""
		detail_label.text = "No courses"
		return
	var selected := course_strip.get_child(index) as Button
	selected.button_pressed = true
	selected_difficulty_label.text = selected.tooltip_text
	course_scroll.ensure_control_visible(selected)
	if is_inside_tree():
		_reveal_selected_course.call_deferred()
	if course.audio_missing:
		detail_label.text = "Missing audio: %s" % course.expected_audio_path.get_file()
	else:
		detail_label.text = ""


func _reveal_selected_course() -> void:
	# Newly rebuilt badges receive their positions during the container layout pass.
	if selected_course_index < course_strip.get_child_count():
		course_scroll.ensure_control_visible(course_strip.get_child(selected_course_index))


func _label(parent: Node, word: String, at: Vector2, font_size: int, extent: Vector2, color: Color = PAPER) -> Label:
	var label := Label.new()
	label.text = word
	label.position = at
	label.size = extent
	label.clip_text = true
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _rule(parent: Control, at: Vector2, width: float, color: Color) -> void:
	var line := Polygon2D.new()
	line.position = at
	line.polygon = PackedVector2Array([
		Vector2(0, 3), Vector2(21, -1), Vector2(width * 0.65, 1), Vector2(width, -1),
		Vector2(width - 36, 2), Vector2(width - 22, 3), Vector2(width * 0.3, 4), Vector2(32, 3),
	])
	line.antialiased = true
	line.color = color
	parent.add_child(line)


func _panel(parent: Control, node_name: String, at: Vector2, extent: Vector2) -> Panel:
	var panel := Panel.new()
	panel.name = node_name
	panel.position = at
	panel.size = extent
	ComicStyle.ink_cut(panel, 16, 3.5, true)
	panel.add_theme_stylebox_override("panel", ComicStyle.box(PAPER, INK, 0))
	parent.add_child(panel)
	return panel


func _course_arrow(caption: String, x: float) -> Button:
	var button := Button.new()
	button.position = Vector2(x, 204)
	button.size = Vector2(48, 37)
	button.pivot_offset = button.size * 0.5
	button.focus_mode = Control.FOCUS_NONE
	ComicStyle.sticker_button(button, caption, ComicStyle.BEAT_INK, ComicStyle.ARROW)
	active_card.add_child(button)
	return button


func _menu_sticker(parent: Control, caption: String, region: Rect2, bounds: Rect2) -> Button:
	var button := Button.new()
	button.position = bounds.position
	button.size = bounds.size
	ComicStyle.sticker_button(button, caption, ComicStyle.MENU_INK, region)
	parent.add_child(button)
	return button


func _art(parent: Control, at: Vector2, extent: Vector2, lean: float) -> TextureRect:
	var image := TextureRect.new()
	image.position = at
	image.size = extent
	ComicStyle.ink_cut(image, lean, 1.6)
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(image)
	return image


func _add_background() -> void:
	background = TextureRect.new()
	background.name = "Background"
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _add_background_dim(alpha: float) -> void:
	var dim := ColorRect.new()
	dim.name = "BackgroundDim"
	dim.color = Color(0.0, 0.0, 0.0, alpha)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _choose_stage(id: String) -> void:
	var course := selected_course()
	if course == null:
		return
	var error := SongStage.set_override(course.tja_path, id, stage_config_path)
	if error != OK:
		push_warning("Could not save song stage: " + error_string(error))
	elif id != stage_choice:
		MenuSfx.cue(self, MenuSfx.MOVE)
	_update_stage()


func _update_stage() -> void:
	var course := selected_course()
	stage_choice = SongStage.get_override(course.tja_path, stage_config_path) if course != null else "auto"
	var path := course.tja_path if course != null else ""
	var genre := course.genre if course != null else ""
	stage_id = SongStage.auto_for_chart(path, genre) if stage_choice == "auto" else stage_choice
	for id: String in stage_buttons:
		var button := stage_buttons[id]
		button.disabled = path.is_empty()
		button.set_pressed_no_signal((id == "auto" and stage_choice == "auto") or id == stage_id)
	background.texture = (stage_buttons[stage_id].get_child(0) as TextureRect).texture


func _update_course_strip(song: SongEntry) -> void:
	for child in course_strip.get_children():
		course_strip.remove_child(child)
		child.free()
	previous_course_button.disabled = song == null or song.courses.size() < 2
	next_course_button.disabled = previous_course_button.disabled
	if song == null:
		return
	var group := ButtonGroup.new()
	for i in range(song.courses.size()):
		var course := song.courses[i]
		var badge := CourseBadge.new()
		badge.name = "CourseBadge%d" % i
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		badge.set_course(course.course, course.level)
		badge.button_group = group
		badge.pressed.connect(_select_course.bind(i))
		course_strip.add_child(badge)


func _normalize_display_text(value: String) -> String:
	var text := value.strip_edges().replace("\n", " ").replace("\t", " ")
	while text.contains("  "):
		text = text.replace("  ", " ")
	return text



func _metadata_text(song: SongEntry, genre: String) -> String:
	var parts: Array[String] = []
	if genre != "":
		parts.append(_normalize_display_text(genre))
	if song.maker != "":
		parts.append("Chart by " + _normalize_display_text(song.maker))
	return "    /    ".join(parts)


func _update_preview(song: SongEntry) -> void:
	if preview_player == null:
		return
	if preview_audio_key == song.preview_audio_path and preview_player.stream != null:
		if is_equal_approx(preview_position_sec, song.preview_position(preview_player.stream.get_length())):
			return
	_stop_preview()
	var stream := AudioFile.load_stream(song.preview_audio_path)
	if stream == null:
		return
	preview_audio_key = song.preview_audio_path
	preview_restart_count += 1
	preview_player.stream = stream
	preview_position_sec = song.preview_position(stream.get_length())
	preview_player.volume_db = linear_to_db(0.01)
	preview_player.play(preview_position_sec)
	preview_fade_tween = create_tween()
	preview_fade_tween.tween_property(preview_player, "volume_db", linear_to_db(1.0), 0.25)


func _stop_preview() -> void:
	if preview_fade_tween != null:
		preview_fade_tween.kill()
		preview_fade_tween = null
	if preview_player != null:
		preview_player.stop()
		preview_player.stream = null
	preview_audio_key = ""


func _ensure_audio_bus(bus_name: String) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	AudioServer.set_bus_name(AudioServer.get_bus_count() - 1, bus_name)
