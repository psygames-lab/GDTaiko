extends SceneTree

const SongSelect := preload("res://scripts/ui/song_select.gd")
const SessionStateScript := preload("res://scripts/app/session_state.gd")
const SongEntry := preload("res://scripts/song/song_entry.gd")
const SongCourse := preload("res://scripts/song/song_course.gd")
const CourseBadge := preload("res://scripts/ui/course_badge.gd")

var failed_count := 0


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed_scene := preload("res://scenes/SongSelect.tscn") as PackedScene
	var scene := packed_scene.instantiate()
	_assert(scene is SongSelect, "SongSelect scene root should use song_select.gd")
	scene.free()

	var select := SongSelect.new()
	select.stage_config_path = "user://test_song_stages_%d.cfg" % Time.get_ticks_usec()
	select.auto_load_on_ready = false
	select.build()
	get_root().add_child(select)
	_assert(select.options_button != null, "Song select should show an Options button")
	var background := select.background
	_assert(select.active_card.is_ancestor_of(select.cover_rect) and select.active_card.is_ancestor_of(select.course_strip), "The active card contains both the song jacket and course controls")
	for id: String in ["rooftop", "parade", "noir"]:
		var stage_button := select.stage_buttons[id]
		_assert(stage_button.visible and (stage_button.get_child(0) as TextureRect).texture != null, "Stage thumbnail is always visible: " + id)
	_assert(select.song_wheel != null and select.course_strip != null, "Card stack exposes difficulty icons")
	_assert(SongSelect.default_song_roots().has("res://local_songs"), "Song select should scan project-local ignored songs")
	select.load_song_roots([])
	_assert(select.play_button.disabled and not select.next_button.visible and select.title_label.text == "No songs", "Empty library should disable browsing and play")
	_assert(select.selected_difficulty_label.text.is_empty(), "Empty library should show no difficulty summary")
	select.songs = [
		_song("Alpha", "res://songs/alpha", "Oni", 7, "alpha_oni.tja", "alpha.ogg"),
		_song("Beta", "res://songs/beta", "1", 3, "beta_normal.tja", "beta.ogg"),
	]
	select.songs[0].subtitle = "First"
	select.songs[0].genre = "Variety"
	select.songs[0].courses[0].genre = "Variety"
	select.songs[0].maker = "Mapper"
	select.songs[0].cover_path = "res://assets/notes/note_don.png"
	select.songs[0].preview_audio_path = "res://assets/sample/sample.ogg"
	select.songs[0].preview_start_sec = 2.25
	select._update_selection()
	_assert(is_equal_approx(select.preview_position_sec, 2.25), "Audio previews should use the authored DEMOSTART")

	_assert(select.title_label.text == "Alpha", "Song select should show selected title")
	_assert(select.subtitle_label.text == "First", "Song select should show selected subtitle")
	var oni_button := select.course_strip.get_child(0) as Button
	_assert(oni_button.button_pressed and oni_button.get("tier") == 3 and oni_button.get("level") == 7, "The selected Oni sticker retains the chart level")
	_assert(oni_button.accessibility_name.contains("Oni") and oni_button.tooltip_text.contains("7"), "Graphical course badge retains accessible identification")
	var tower_badge := CourseBadge.new()
	tower_badge.set_course("5", 30)
	_assert(tower_badge.short_title == "TWR" and tower_badge.level == 30 and tower_badge.tooltip_text == "Tower · Level 30", "Special tiers use a distinct abbreviation and keep their actual level")
	tower_badge.free()
	_assert(select.selected_difficulty_label.visible and select.selected_difficulty_label.text == "Oni · Level 7", "Selected course name and level should be visible without hovering")
	_assert(select.metadata_label.text.contains("Variety"), "Song select should show genre metadata")
	_assert(select.metadata_label.text.contains("Mapper"), "Song select should show maker metadata")
	_assert(select.cover_rect.texture != null, "Song select should load the selected song cover texture")
	_assert(select.cover_rect.texture.resource_path == select.songs[0].cover_path, "Song select should prefer the song folder cover when present")
	select.next_button.pressed.emit()
	_assert(select.active_card.position.y > select.ACTIVE_Y, "Next song should slide in from the bottom")
	_assert((select.previous_button.get_node("SongTitle") as Label).text == "Alpha", "The former selection is the previous card")
	_assert(select.title_label.text == "Beta", "Down navigation should select next song")
	_assert(select.selected_difficulty_label.text == "Normal · Level 3", "Switching songs should show the mapped name and level for a numeric difficulty")
	_assert(select.cover_rect.texture != null and select.cover_rect.texture != background.texture, "Missing covers get a separate illustrated jacket")
	_assert(select.preview_player != null, "Song select should create a preview player")
	_assert(select.preview_player.bus == "Music", "Song preview should use the Music audio bus")
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.position = select.song_wheel.global_position + Vector2(130, 100)
	touch.pressed = true
	select._input(touch)
	touch.position.y += 160
	touch.pressed = false
	select._input(touch)
	_assert(select.active_card.position.y < select.ACTIVE_Y, "Reverse touch swipe starts from above even during a transition")
	await create_timer(0.4).timeout
	_assert(is_equal_approx(select.active_card.position.y, select.ACTIVE_Y), "Rapid browsing settles on the active card")
	_assert(select.title_label.text == "Alpha", "Up navigation should select previous song")
	var wheel := InputEventMouseButton.new()
	wheel.position = select.song_wheel.global_position + Vector2(200, 200)
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	select._input(wheel)
	_assert(select.title_label.text == "Beta", "Mouse wheel scrolls the card stack")
	var up := InputEventAction.new()
	up.action = "ui_up"
	up.pressed = true
	select._unhandled_input(up)
	_assert(select.title_label.text == "Alpha", "Up action scrolls back to Alpha")
	var course := SongCourse.new()
	course.course = "Hard"
	course.level = 5
	course.genre = "Jazz"
	course.tja_path = "res://songs/alpha/alpha_hard.tja"
	course.wave = "res://songs/alpha/hard.ogg"
	select.songs[0].courses.append(course)
	select._update_selection()
	oni_button = select.course_strip.get_child(0) as Button
	var preview_restart_count := select.preview_restart_count
	select.next_course_button.pressed.emit()
	_assert(select.selected_course_index == 1, "Right navigation should select next course")
	_assert(select.selected_course().course == "Hard", "Selected course should update")
	var hard_button := select.course_strip.get_child(1) as Button
	_assert(hard_button.button_pressed and not oni_button.button_pressed, "One course stays selected")
	oni_button.pressed.emit()
	_assert(select.selected_course_index == 0 and oni_button.button_pressed, "Click should select the course")
	var left := InputEventAction.new()
	left.action = "ui_left"
	left.pressed = true
	select._input(left)
	_assert(hard_button.button_pressed and not select.play_button.disabled, "Course keyboard navigation wraps after a click")
	_assert(select.selected_difficulty_label.text == "Hard · Level 5", "Difficulty summary should follow keyboard selection")
	_assert(select.preview_restart_count == preview_restart_count, "Changing course difficulty should not restart song preview audio")
	_assert(select.stage_id == "noir" and select.metadata_label.text.contains("Jazz"), "Auto should follow the selected course's genre")
	select.stage_buttons["parade"].pressed.emit()
	_assert(select.stage_id == "parade" and select.stage_buttons["parade"].button_pressed and not select.stage_buttons["auto"].button_pressed, "Manual choice should immediately change stage")
	select.select_previous_course()
	_assert(select.stage_id == "parade" and select.cover_rect.texture.resource_path == select.songs[0].cover_path, "Song preference applies across difficulties and keeps the real cover")
	_assert(select.preview_restart_count == preview_restart_count, "Stage changes should preserve the preview")
	select.select_next_song()
	_assert(select.stage_id == select.SongStage.auto_for_chart(select.selected_course().tja_path, select.selected_course().genre) and select.stage_buttons["auto"].button_pressed, "Other songs should retain Auto")
	select.select_previous_song()
	_assert(select.stage_id == "parade" and select.stage_buttons["parade"].button_pressed and not select.stage_buttons["auto"].button_pressed, "Returning to a song should restore its stage")
	select.select_next_course()
	select.stage_buttons["auto"].pressed.emit()
	_assert(select.stage_id == "noir" and select.stage_buttons["auto"].button_pressed, "Auto should restore genre mapping")
	var state = get_root().get_node_or_null("SessionState")
	if state == null:
		state = SessionStateScript.new()
		state.name = "SessionState"
		get_root().add_child(state)
	if state != null:
		state.clear_selection()
		_assert(select.apply_selected_course_to_session(), "Song select should write selected course to session")
		_assert(state.selected_tja_path == "res://songs/alpha/alpha_hard.tja", "Launch payload should include selected TJA path")
		_assert(state.selected_audio_path == "res://songs/alpha/hard.ogg", "Launch payload should include selected audio path")
		_assert(state.selected_course_name == "Hard", "Launch payload should include selected course name")
		_assert(state.selected_course_index == 1, "Launch payload should include selected embedded course index")
		select.songs.reverse()
		select._restore_selection()
		select._update_selection()
		_assert(select.selected_song_index == 1 and select.selected_course().tja_path == state.selected_tja_path and select.selected_course().course == "Hard", "Returning restores the played chart and course even when the library order changes")
		state.clear_selection()
		if state.get_parent() == get_root():
			state.free()

	select.load_songs("res://songs")
	var bundled := {"Block Party Beat": [30.0, "parade"], "Midnight Alibi": [32.0, "noir"], "Rooftop Rush": [73.25, "rooftop"]}
	_assert(not _has_song(select.songs, "霓虹鼓阵"), "Old demo must not be bundled")
	for title in bundled:
		_assert(_has_song(select.songs, title), "Missing " + title)
	for i in select.songs.size():
		var song = select.songs[i]
		if not bundled.has(song.title):
			continue
		select.selected_song_index = i
		select._update_selection()
		_assert(song.cover_path.ends_with("/cover.png") and select.cover_rect.texture.resource_path == song.cover_path, "Use original jacket")
		_assert(select.preview_player.stream != null and is_equal_approx(select.preview_position_sec, bundled[song.title][0]), "Preview the hook")
		_assert(select.stage_id == bundled[song.title][1], "Match the stage")
		for difficulty in ["Easy", "Normal", "Hard", "Oni"]:
			var bundled_course = song.best_course(difficulty)
			_assert(bundled_course != null and bundled_course.can_launch(), song.title + " should launch " + difficulty)

	var user_root := "user://song_select_import_test"
	_remove_dir_recursive(user_root)
	DirAccess.make_dir_recursive_absolute(user_root + "/local")
	var user_chart := FileAccess.open(user_root + "/local/local.tja", FileAccess.WRITE)
	user_chart.store_string("""TITLE:Local Import
WAVE:local.ogg
GENRE:Jazz
COURSE:Oni
LEVEL:4
BPM:120
#START
1000,
#END
""")
	user_chart.close()
	var user_audio := FileAccess.open(user_root + "/local/local.ogg", FileAccess.WRITE)
	user_audio.store_buffer(FileAccess.get_file_as_bytes("res://assets/sample/sample.ogg"))
	user_audio.close()

	select.load_song_roots(["res://songs", user_root])
	_assert(_has_song(select.songs, "GDTaiko Sample"), "Song select should include bundled songs")
	_assert(_has_song(select.songs, "Local Import"), "Song select should include user-local songs")
	select.load_songs(user_root)
	_assert(not select.previous_button.visible and not select.next_button.visible, "Single-song library should hide both neighboring cards")
	_assert(select.preview_player.stream != null, "Song select should load user-local OGG previews")
	_assert(select.stage_id == "noir" and background.texture != null, "Scanned chart genre should select its actual backdrop")
	var jazz_texture := background.texture
	var local_cover := select.cover_rect.texture
	select.stage_buttons["parade"].pressed.emit()
	_assert(background.texture != null and background.texture != jazz_texture and select.cover_rect.texture == local_cover, "Manual stage changes should preserve the song jacket")

	var missing_root := "user://song_select_missing_audio_test"
	_remove_dir_recursive(missing_root)
	DirAccess.make_dir_recursive_absolute(missing_root + "/missing")
	var missing_chart := FileAccess.open(missing_root + "/missing/missing.tja", FileAccess.WRITE)
	missing_chart.store_string("""TITLE:Missing Audio
WAVE:missing.ogg
COURSE:Oni
LEVEL:5
BPM:120
#START
1000,
#END
""")
	missing_chart.close()

	select.load_songs(missing_root)
	_assert(select.songs.size() == 1, "Song select should show charts even when audio is missing")
	_assert(select.selected_difficulty_label.text == "Oni · Level 5", "Difficulty summary remains visible for a chart with missing audio")
	_assert(select.detail_label.text.contains("Missing audio"), "Song select should mark missing audio")
	_assert(select.detail_label.text.contains("missing.ogg"), "Song select should show expected missing audio path")
	_assert(select.play_button.disabled and not select.apply_selected_course_to_session(), "Song select should prevent launching missing audio")
	select.songs[0].courses.clear()
	select._update_selection()
	_assert(select.detail_label.text == "No courses" and select.selected_difficulty_label.text.is_empty(), "A song with no courses should clear the previous difficulty summary")
	_remove_dir_recursive(user_root)
	_remove_dir_recursive(missing_root)

	DirAccess.remove_absolute(select.stage_config_path)
	select.free()
	# Let the audio mixer release the last OGG playback before shutting down.
	await create_timer(0.25).timeout
	if failed_count == 0:
		print("PASS: SongSelect")
		quit(0)
	else:
		push_error("FAIL: SongSelect tests failed with %d assertion(s)." % failed_count)
		quit(1)


func _song(title: String, folder_path: String, course_name: String, level: int, tja_name: String, wave_name: String) -> SongEntry:
	var song := SongEntry.new()
	song.title = title
	song.folder_path = folder_path
	var course := SongCourse.new()
	course.course = course_name
	course.level = level
	course.tja_path = folder_path.path_join(tja_name)
	course.wave = folder_path.path_join(wave_name)
	song.courses.append(course)
	return song


func _has_song(song_list: Array[SongEntry], title: String) -> bool:
	for song in song_list:
		if song.title == title:
			return true
	return false


func _remove_dir_recursive(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		var child := path + "/" + name
		if dir.current_is_dir():
			_remove_dir_recursive(child)
		else:
			DirAccess.remove_absolute(child)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
