extends SceneTree

const GameplayScene: PackedScene = preload("res://scenes/Gameplay.tscn")
const GameplayController := preload("res://scripts/gameplay/gameplay_controller.gd")
const SongStage := preload("res://scripts/theme/song_stage.gd")
const TaikoTheme := preload("res://scripts/theme/taiko_theme.gd")
const NoteModel := preload("res://scripts/gameplay/note_model.gd")
const NoteLane := preload("res://scripts/gameplay/note_lane.gd")

var failed_count := 0


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	DirAccess.remove_absolute("user://config.json")
	_test_instantiates_gameplay_scene()
	_test_ready_builds_scene_and_loads_sample()
	_test_pause_controls_are_built_hidden()
	_test_config_can_hide_debug_monitor()
	_test_result_layer_draws_above_hud()
	_test_user_skin_colors_apply_to_gameplay()
	_test_ready_loads_session_selected_chart()
	_test_ready_loads_session_selected_course_from_multi_course_chart()
	_test_ready_loads_duplicate_named_course_by_index()
	_test_loads_sample_chart()
	_test_textures_and_spawned_notes()
	_test_start_song_resets_state()
	_test_escape_toggles_pause_and_resume()
	_test_pause_freezes_song_clock()
	_test_restart_from_pause_restarts_song()
	_test_return_to_song_select_requests_scene_change()
	_test_input_feedback_before_song_start()
	_test_input_actions_start_and_hit()
	_test_ka_input_action_hits_ka()
	_test_process_moves_notes()
	_test_immediate_don_hit()
	_test_big_don_input_hits_and_scores_distinctly()
	_test_big_ka_input_hits_and_scores_distinctly()
	_test_immediate_don_hit_spawns_effect()
	_test_comic_milestones()
	_test_good_combo_and_clear()
	_test_long_combo()
	_test_stage_reactions()
	_test_process_misses_marks_pending_as_missed()
	_test_free_strokes_in_chart_rests()
	_test_wrong_lane_in_note_window()
	_test_roll_hit_without_normal_note()
	_test_roll_extends_existing_combo_and_keeps_earned_points()
	_test_active_roll_is_not_missed_at_start_expiry()
	_test_roll_finishes_without_miss_after_duration()
	_test_normal_note_inside_roll_window_takes_priority()
	_test_balloon_hits_clear_note()
	_test_balloon_hit_immediately_inflates_sprite()
	_test_balloon_expires_without_miss_when_not_cleared()
	_test_cleared_balloon_does_not_score_again()
	_test_gogo_event_updates_scoring_before_hit()
	_test_gogo_event_updates_lane_overlay()
	_test_config_offsets_apply_to_clock_and_input()
	_test_song_finish_shows_result_payload()
	await _test_music_and_notes_must_both_finish()
	_test_free_instantiated_scene()

	if failed_count == 0:
		print("PASS: GameplayController")
		quit(0)
	else:
		push_error("FAIL: GameplayController tests failed with %d assertion(s)." % failed_count)
		quit(1)


func _new_controller() -> Node:
	var scene := GameplayScene.instantiate() as Node
	get_root().add_child(scene)
	return scene


func _test_instantiates_gameplay_scene() -> void:
	var scene := GameplayScene.instantiate()
	_assert(scene != null, "Gameplay.tscn should instantiate")
	_assert(scene is GameplayController, "Gameplay scene root should use gameplay_controller.gd")
	scene.free()


func _test_ready_builds_scene_and_loads_sample() -> void:
	var controller := _new_controller()
	_assert(controller.chart != null, "Ready should load sample chart")
	_assert(controller.audio_player != null, "AudioStreamPlayer should be built")
	_assert(controller.get("don_sfx_player") is AudioStreamPlayer, "Don SFX player should be built")
	_assert(controller.get("ka_sfx_player") is AudioStreamPlayer, "Ka SFX player should be built")
	_assert(controller.get("don_sfx_player").stream != null, "Don SFX player should load a default stream")
	_assert(controller.get("ka_sfx_player").stream != null, "Ka SFX player should load a default stream")
	_assert(controller.get("don_sfx_player").bus == "SFX", "Don SFX should use the SFX bus")
	_assert(controller.get("ka_sfx_player").bus == "SFX", "Ka SFX should use the SFX bus")
	_assert(controller.clock != null, "SongClock should be built")
	_assert(controller.lane != null, "NoteLane should be built")
	_assert(controller.get_node_or_null("SkinBackground") != null, "Gameplay should show a skin background")
	_assert(controller.skin_background.stretch_mode == TextureRect.STRETCH_SCALE, "Gameplay background should scale the full stage image without cropping")
	_assert(controller.skin_background.expand_mode == TextureRect.EXPAND_IGNORE_SIZE, "Gameplay background should ignore texture minimum size")
	_assert(controller.skin_background.size == Vector2(1280, 720), "Gameplay background should fill the 1280x720 viewport")
	_assert(controller.skin_background.texture != null and controller.skin_background.texture.resource_path == "res://assets/stages/%s.jpg" % SongStage.resolve_for_chart(controller.current_chart_path, ""), "The playing chart must use the same automatic stage as song selection")
	_assert(controller.skin_background.modulate.a <= 0.82, "Gameplay background should be dimmed for lane readability")
	_assert(controller.hud != null, "TaikoHud should be built")
	_assert(controller.frame_monitor != null, "FrameMonitor should be built")
	_assert(not controller.frame_monitor.visible, "FrameMonitor should be hidden by default")
	_assert(controller.frame_monitor.position.x >= 1000.0, "FrameMonitor should be positioned away from the left HUD")
	controller.free()


func _test_pause_controls_are_built_hidden() -> void:
	var controller := _new_controller()
	_assert(controller.get_node_or_null("PauseButton") is Button, "Gameplay should include a pause button")
	_assert(controller.get_node_or_null("PauseMenu") is CanvasLayer, "Gameplay should include a pause menu layer")
	_assert(controller.pause_menu.visible == false, "Pause menu should start hidden")
	_assert(controller.resume_button is Button, "Pause menu should include a resume button")
	_assert(controller.restart_button is Button, "Pause menu should include a restart button")
	_assert(controller.back_to_select_button is Button, "Pause menu should include a back-to-select button")
	controller.free()


func _test_config_can_hide_debug_monitor() -> void:
	var config_path := "user://config.json"
	DirAccess.remove_absolute(config_path)
	var config := preload("res://scripts/config/game_config.gd").new()
	config.show_debug_monitor = true
	config.save_config()

	var controller := _new_controller()
	_assert(controller.frame_monitor != null, "FrameMonitor should still be built when configured")
	_assert(controller.frame_monitor.visible, "Config should show FrameMonitor when enabled")
	controller.free()
	DirAccess.remove_absolute(config_path)


func _test_result_layer_draws_above_hud() -> void:
	var controller := _new_controller()
	_assert(controller.result_screen is CanvasLayer, "Result screen should render through a CanvasLayer")
	_assert(controller.result_screen.layer > controller.hud.layer, "Result screen layer should be above gameplay HUD")
	controller.free()


func _test_user_skin_colors_apply_to_gameplay() -> void:
	var skin_dir := "user://skins/default"
	DirAccess.make_dir_recursive_absolute(skin_dir)
	var skin_path := skin_dir + "/skin.json"
	var file := FileAccess.open(skin_path, FileAccess.WRITE)
	file.store_string('{"name":"Gameplay Skin","lane_color":"#123456","gogo_color":"#abcdef","hud_top_band_color":"#222222","gauge_fill_color":"#ffee00","result_panel_color":"#111111"}')
	file.close()

	var controller := _new_controller()
	var lane_background := controller.lane.get_node("LaneBackground") as ColorRect
	var gogo_overlay := controller.lane.get_node("GogoOverlay") as ColorRect
	_assert(lane_background.color == Color.html("#123456"), "User skin lane color should apply to lane background")
	_assert(gogo_overlay.color == Color(Color.html("#abcdef"), 0.22), "User skin GOGO color should apply to lane overlay")
	_assert(controller.hud.top_band.self_modulate == Color.html("#222222"), "User skin HUD color should apply")
	_assert(controller.hud.meter.accent == Color.html("#ffee00"), "User skin gauge color should apply")
	_assert(controller.result_screen.panel.color == Color.html("#111111"), "User skin result panel color should apply")
	controller.free()
	DirAccess.remove_absolute(skin_path)


func _test_ready_loads_session_selected_chart() -> void:
	var state = get_root().get_node_or_null("SessionState")
	_assert(state != null, "SessionState autoload should exist")
	if state == null:
		return
	var folder := "user://stage_test_%d" % Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(folder)
	var chart_path := folder.path_join("selected_song.tja")
	var chart := FileAccess.open(chart_path, FileAccess.WRITE)
	chart.store_string("""TITLE:Selected Song
GENRE:Marching Band
COURSE:Oni
LEVEL:4
BPM:120
#START
1234,
#END
""")
	chart.close()
	state.selected_tja_path = chart_path
	state.selected_audio_path = ""

	var controller := _new_controller()
	_assert(controller.chart.title == "Selected Song", "Gameplay should load SessionState selected chart")
	_assert(controller.chart.level == 4, "Gameplay should load selected chart metadata")
	_assert(controller.skin_background.texture != null and controller.skin_background.texture.resource_path == "res://assets/stages/parade.jpg", "Marching Band should load the parade stage")
	_assert(controller.hud.meter.accent == Color("#ffb333"), "The selected chart's parade artwork and gauge should agree")
	_assert_stage_notes(controller, "parade_don", "parade_ka")
	_assert(SongStage.set_override(chart_path, "rooftop") == OK, "Test rooftop override should save")
	controller._load_sample_chart()
	_assert_stage_notes(controller, "note_don", "note_ka")
	_assert(SongStage.set_override(chart_path, "noir") == OK, "Test chart stage override should save")
	controller._load_sample_chart()
	_assert(controller.skin_background.texture != null and controller.skin_background.texture.resource_path == "res://assets/stages/noir.jpg", "A saved chart override should load the selected painting in gameplay")
	_assert(controller.stage_motion.stage_id == "noir", "Stage motion should follow the chart override")
	_assert(controller.hud.combo_plate.stage_id == "noir" and controller.lane.drum_pad.frame == 2, "The stage override selects the painting, drum illustration and ink stamp together")
	_assert(controller.hud.meter.accent == Color("#e8dfcb"), "The override should also select the noir score gauge")
	_assert_stage_notes(controller, "noir_don", "noir_ka")
	# A skin may pin just one stroke to the rooftop art, even on a different stage.
	var skin_path := folder.path_join("skin.json")
	for lane_name: String in ["don", "ka"]:
		var skin := FileAccess.open(skin_path, FileAccess.WRITE)
		skin.store_string(JSON.stringify({"note_" + lane_name: "res://assets/notes/note_%s.png" % lane_name}))
		skin.close()
		controller.theme = TaikoTheme.load_active("res://themes/default/theme.json", skin_path)
		controller._load_sample_chart()
		_assert_stage_notes(controller, "note_don" if lane_name == "don" else "noir_don", "note_ka" if lane_name == "ka" else "noir_ka")
	DirAccess.remove_absolute(skin_path)
	SongStage.set_override(chart_path, "auto")
	controller.free()
	state.clear_selection()
	DirAccess.remove_absolute(chart_path)
	DirAccess.remove_absolute(folder)


func _assert_stage_notes(controller: Node, don_name: String, ka_name: String) -> void:
	var don := load("res://assets/notes/%s.png" % don_name) as Texture2D
	var ka := load("res://assets/notes/%s.png" % ka_name) as Texture2D
	_assert(don != null and ka != null, "Both stage note textures must be imported")
	for note in controller.chart.notes:
		var expected := don if note.lane == "don" else ka
		_assert(controller.lane.note_nodes[note.id].texture == expected, "Normal and big %s sprites must use the selected stage or skin art" % note.lane)
	_assert(controller.hud._don_hint.texture == don and controller.hud._ka_hint.texture == ka, "Ready hints must match the playing sprites after stage selection or a chart reload")


func _test_ready_loads_session_selected_course_from_multi_course_chart() -> void:
	var state = get_root().get_node_or_null("SessionState")
	_assert(state != null, "SessionState autoload should exist")
	if state == null:
		return
	var chart_path := "user://selected_multi_song.tja"
	var audio_path := "user://selected_multi.ogg"
	var chart := FileAccess.open(chart_path, FileAccess.WRITE)
	chart.store_string("""TITLE:Selected Multi
GENRE:Jazz
WAVE:selected_multi.ogg
BPM:120
COURSE:Easy
LEVEL:2
#START
1000,
#END

COURSE:Hard
LEVEL:7
#START
1200,
#END
""")
	chart.close()
	var audio := FileAccess.open(audio_path, FileAccess.WRITE)
	audio.store_buffer(FileAccess.get_file_as_bytes("res://assets/sample/sample.ogg"))
	audio.close()
	state.selected_tja_path = chart_path
	state.selected_audio_path = ""
	state.selected_course_name = "Hard"
	state.selected_course_index = 1

	var controller := _new_controller()
	_assert(controller.skin_background.texture != null and controller.skin_background.texture.resource_path == "res://assets/stages/noir.jpg", "A selected course should inherit the Jazz stage from its chart")
	_assert(controller.chart.title == "Selected Multi", "Gameplay should load selected multi-course chart title")
	_assert(controller.chart.course == "Hard", "Gameplay should load the selected course from a multi-course TJA")
	_assert(controller.chart.level == 7, "Gameplay should load selected course metadata")
	controller._set_paused(true)
	controller._set_paused(false)
	_assert(controller.hud.status_label.text == "Selected Multi" and controller.hud.difficulty_label.text == "Hard · Level 7", "Returning to ready restores the song and difficulty")
	controller.hud.start_button.pressed.emit()
	_assert(controller.playing and not controller.hud.controls_legend.visible, "The ready button starts the song and clears the controls")
	_assert(controller.chart.notes.size() == 2, "Gameplay should load selected course notes")
	_assert(controller.audio_player.stream != null, "Gameplay should resolve selected chart relative WAVE from the TJA folder")
	controller.free()
	state.clear_selection()
	DirAccess.remove_absolute(chart_path)
	DirAccess.remove_absolute(audio_path)


func _test_ready_loads_duplicate_named_course_by_index() -> void:
	var state = get_root().get_node_or_null("SessionState")
	_assert(state != null, "SessionState autoload should exist")
	if state == null:
		return
	var chart_path := "user://duplicate_course_song.tja"
	var chart := FileAccess.open(chart_path, FileAccess.WRITE)
	chart.store_string("""TITLE:Duplicate Course
BPM:120
COURSE:Hard
LEVEL:4
#START
1000,
#END

COURSE:Hard
LEVEL:7
#START
1200,
#END
""")
	chart.close()
	state.selected_tja_path = chart_path
	state.selected_audio_path = ""
	state.selected_course_name = "Hard"
	state.selected_course_index = 1

	var controller := _new_controller()
	_assert(controller.chart.course == "Hard", "Gameplay should load duplicate selected course name")
	_assert(controller.chart.level == 7, "Gameplay should use selected course index when names are duplicated")
	_assert(controller.chart.notes.size() == 2, "Gameplay should load notes for the selected duplicate course index")
	controller.free()
	state.clear_selection()
	DirAccess.remove_absolute(chart_path)


func _test_loads_sample_chart() -> void:
	var controller := _new_controller()
	_assert(controller.chart != null, "Sample chart should load from sample.tja")
	_assert(controller.chart.title == "GDTaiko Sample", "Sample title should match fixture")
	_assert(controller.chart.wave == "sample.ogg", "Sample wave should match fixture")
	_assert(controller.chart.notes.size() == 6, "Sample chart should include 6 supported notes")
	_assert(controller.chart.notes[0]["lane"] == NoteModel.DON, "First sample note should be Don")
	_assert(is_equal_approx(controller.chart.notes[0]["time_sec"], 0.0), "First sample note should be at time 0.0")
	controller.free()


func _test_textures_and_spawned_notes() -> void:
	var controller := _new_controller()
	_assert(controller.lane.get_node_or_null("LaneBackground") != null, "Gameplay lane should build skin background")
	_assert(controller.lane.note_nodes.size() == controller.chart.notes.size(), "lane should track one sprite per note")
	var first_note: String = controller.chart.notes[0]["id"]
	var second_note: String = controller.chart.notes[1]["id"]
	_assert(controller.lane.note_nodes.has(first_note), "spawned note should be tracked by id")
	_assert(controller.lane.note_nodes.has(second_note), "spawned note should be tracked by id")
	_assert((controller.lane.note_nodes[first_note] as Sprite2D).texture != null, "Don note sprite should have texture")
	_assert((controller.lane.note_nodes[second_note] as Sprite2D).texture != null, "Ka note sprite should have texture")
	controller.free()


func _test_start_song_resets_state() -> void:
	var controller := _new_controller()
	controller.scoring.apply_judgment("perfect")
	controller.scoring.apply_judgment("good")
	controller._start_song()
	_assert(controller.playing, "start action should set playing=true")
	_assert(controller.scoring.score == 0, "start action should reset score")
	_assert(controller.scoring.combo == 0, "start action should reset combo")
	_assert(controller.hud.status_label.text == "Playing", "HUD should say Playing after start")
	controller.free()


func _test_input_actions_start_and_hit() -> void:
	var controller := _new_controller()
	var start_event := InputEventAction.new()
	start_event.action = "taiko_start"
	start_event.pressed = true
	controller._unhandled_input(start_event)
	_assert(controller.playing, "taiko_start action should start playback")

	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "taiko_don action should hit the first Don")
	_assert(controller.scoring.combo == 1, "taiko_don action should update combo")
	var score: int = controller.scoring.score
	controller._unhandled_input(start_event)
	_assert(controller.scoring.score == score and controller.scoring.combo == 1 and controller.chart.notes[0]["state"] == NoteModel.HIT, "Pressing Start during play must not discard the run")
	controller.free()


func _test_escape_toggles_pause_and_resume() -> void:
	var controller := _new_controller()
	controller._start_song()

	var escape_event := InputEventKey.new()
	escape_event.keycode = KEY_ESCAPE
	escape_event.pressed = true
	controller._unhandled_input(escape_event)
	_assert(controller.gameplay_paused, "Escape should pause gameplay")
	_assert(controller.pause_menu.visible, "Escape should show pause menu")

	controller._unhandled_input(escape_event)
	_assert(not controller.gameplay_paused, "Escape should resume gameplay when paused")
	_assert(not controller.pause_menu.visible, "Resume should hide pause menu")
	controller.free()


func _test_pause_freezes_song_clock() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller._process(0.5)
	var before_pause: float = controller.clock.time_sec()
	var stage_time: float = controller.stage_motion.elapsed
	_assert(stage_time > 0.0, "Stage scenery should move during gameplay")

	controller._set_paused(true)
	controller._process(0.5)
	_assert(controller.stage_motion.elapsed == stage_time, "Pause should freeze stage motion")
	_assert(is_equal_approx(controller.clock.time_sec(), before_pause), "Paused gameplay should not advance the song clock")

	controller._set_paused(false)
	controller._process(0.5)
	_assert(controller.stage_motion.elapsed > stage_time, "Stage motion should resume with the song")
	_assert(controller.clock.time_sec() > before_pause, "Resumed gameplay should advance the song clock")
	controller.free()


func _test_restart_from_pause_restarts_song() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller._hit(NoteModel.DON)
	_assert(controller.scoring.score > 0, "Precondition: first hit should score before restart")

	controller._set_paused(true)
	controller._restart_song()
	_assert(controller.playing, "Restart from pause should keep gameplay playing")
	_assert(not controller.gameplay_paused, "Restart should clear paused state")
	_assert(not controller.pause_menu.visible, "Restart should hide pause menu")
	_assert(controller.scoring.score == 0, "Restart should reset score")
	_assert(controller.chart.notes[0]["state"] == NoteModel.PENDING, "Restart should reset note states")
	controller.free()


func _test_return_to_song_select_requests_scene_change() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller._set_paused(true)
	controller._return_to_song_select()
	_assert(not controller.playing, "Returning to song select should stop gameplay")
	_assert(not controller.gameplay_paused, "Returning to song select should clear paused state")
	_assert(controller.get_meta("last_scene_request", "") == "res://scenes/SongSelect.tscn", "Return action should request the song select scene")
	controller.free()


func _test_input_feedback_before_song_start() -> void:
	var controller := _new_controller()
	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)
	_assert(not controller.playing, "Don input before start should not start playback")
	_assert(controller.skin_background.material == null, "A practice stroke must leave the stage painting still")
	_assert(controller.lane.get_meta("last_feedback_lane", "") == NoteModel.DON, "Don input before start should still pulse the drum skin")
	_assert(controller.get_meta("last_sfx_lane", "") == NoteModel.DON, "Don input before start should still play the Don hit sound")
	controller.free()


func _test_ka_input_action_hits_ka() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller.clock.advance(1.5)

	var ka_event := InputEventAction.new()
	ka_event.action = "taiko_ka"
	ka_event.pressed = true
	controller._unhandled_input(ka_event)

	_assert(controller.chart.notes[1]["state"] == NoteModel.HIT, "taiko_ka action should hit the first Ka")
	_assert(controller.scoring.combo == 1, "taiko_ka action should update combo")
	_assert(controller.get_meta("last_sfx_lane", "") == NoteModel.KA, "Ka input should play the Ka hit sound")
	controller.free()


func _test_process_moves_notes() -> void:
	var controller := _new_controller()
	controller._start_song()
	var first_note_id: String = controller.chart.notes[0]["id"]
	var sprite := controller.lane.note_nodes[first_note_id] as Sprite2D
	var start_x := sprite.position.x
	controller._process(0.25)
	_assert(sprite.position.x < start_x, "process should move spawned notes toward the hit target")
	_assert(controller.frame_monitor.active_notes == controller.lane.active_sprites.size(), "process should update frame monitor active note count")
	_assert(controller.frame_monitor.missed_frames == 1, "process should update frame monitor missed frame count")
	controller.free()


func _test_immediate_don_hit() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller._hit("don")
	_assert(controller.scoring.score == 1000, "Hitting first Don at time 0 should score perfect")
	_assert(controller.scoring.combo == 1, "Hitting first Don should increment combo to 1")
	_assert(not controller.lane.note_nodes[controller.chart.notes[0]["id"]].visible, "Consumed note should disappear in the input callback")
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "First sample note should become hit")
	_assert(controller.lane.get_meta("last_feedback_lane", "") == NoteModel.DON, "Don hit should pulse the note lane skin")
	controller.free()


func _test_big_don_input_hits_and_scores_distinctly() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "big_don_1",
		"time_sec": 0.0,
		"lane": NoteModel.DON,
		"kind": NoteModel.BIG_DON,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller._hit(NoteModel.DON)
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "Don input should hit big Don notes")
	_assert(controller.scoring.score == 2000, "Big Don perfect should score double a small Don")
	_assert(_has_effect(controller.hit_effects, "hit", "perfect", NoteModel.BIG_DON), "Big Don hit should spawn a distinct hit effect")
	controller.free()


func _test_big_ka_input_hits_and_scores_distinctly() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "big_ka_1",
		"time_sec": 0.0,
		"lane": NoteModel.KA,
		"kind": NoteModel.BIG_KA,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller._hit(NoteModel.KA)
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "Ka input should hit big Ka notes")
	_assert(controller.scoring.score == 2000, "Big Ka perfect should score double a small Ka")
	_assert(_has_effect(controller.hit_effects, "hit", "perfect", NoteModel.BIG_KA), "Big Ka hit should spawn a distinct hit effect")
	controller.free()


func _test_immediate_don_hit_spawns_effect() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller._hit("don")
	_assert(_has_effect(controller.hit_effects, "hit", "perfect"), "Perfect hit should spawn a hit effect")
	controller.free()


func _test_comic_milestones() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller.audio_player.stop()
	controller.chart.notes.clear()
	for i in range(82):
		controller.chart.notes.append({"id": str(i), "time_sec": float(i), "lane": "don", "kind": "don", "state": NoteModel.PENDING})
	controller.soul_gauge.configure(controller.chart.notes)
	var stage = controller.skin_background
	var motion = controller.stage_motion
	var plate = controller.hud.combo_plate
	for combo in range(1, 82):
		var was_clear: bool = motion.cleared
		controller.apply_replay_input("don", float(combo - 1))
		_assert(motion.cleared == controller.soul_gauge.is_clear(), "Stage lighting follows the actual clear threshold")
		var celebration: bool = (not was_clear and motion.cleared) or combo in [5, 10, 16, 20, 32, 40, 50, 60, 64, 80]
		_assert((motion.burst > 0.0) == celebration, "Only milestones and first clear trigger a burst at %d" % combo)
		if combo in [8, 16, 32, 64]:
			_assert(motion.stamp == combo, "Perfect streak %d should be recognized from actual judgments" % combo)
		motion.advance(2.0, false)
		_assert(controller.hud.judgment_label.text == "Perfect" and stage.get_child_count() == 0, "Perfect should show its grade without drawing a second stamp on the stage")
		if combo in [5, 10, 20, 40, 50, 60, 80]:
			_assert(plate.milestone == combo and plate.stamp_left > 0.0, "Streak %d should trigger its HUD celebration" % combo)
		else:
			_assert(plate.stamp_left == 0.0, "An ordinary note should not replay a milestone")
		controller.hud._process(1.0)
	controller._process_misses(82.0)
	_assert(plate.break_left > 0.0 and plate.count == 81, "A broken streak retires the celebration and retains its final count")
	controller._start_song()
	_assert(not plate.visible, "Restart clears all active feedback")
	_assert(not motion.cleared and motion.burst == 0.0, "Retry removes clear lighting and stage celebrations")
	controller.free()


func _test_good_combo_and_clear() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	for i in 54:
		controller.chart.notes.append({"id": str(i), "time_sec": float(i), "lane": "don", "kind": "don", "state": NoteModel.PENDING})
	controller._start_song()
	controller.audio_player.stop()
	var motion = controller.stage_motion
	var cheers := 0
	for i in 40:
		motion.advance(1.0, false)
		motion.cue.stop()
		controller.apply_replay_input("don", i + 0.063)
		_assert(controller.scoring.goods == i + 1 and motion.perfect_run == 0, "Only Good hits in the combo run")
		if i + 1 in [10, 20, 40]:
			var expected = motion.MAJOR if i + 1 == 40 else motion.COMBO
			_assert(motion.cue.playing and motion.cue.stream == expected and motion.burst > 0, "Combo %d earns its own sound and burst" % (i + 1))
		elif motion.cue.playing:
			_assert(motion.cue.stream == motion.CROWD and controller.soul_gauge.is_clear(), "Only first clear can also sound")
			cheers += 1
	_assert(cheers == 1, "Crossing the threshold cheers once")
	controller._process_misses(40.3)
	motion.advance(12.0, false)
	_assert(controller.scoring.combo == 0 and motion.burst == 0 and motion.cleared and motion._encore_time >= 12.0, "Clear ambience outlasts a miss and all bursts")
	var before_pause: float = motion._encore_time
	controller._set_paused(true)
	controller._process(1.0)
	controller._set_paused(false)
	_assert(motion._encore_time == before_pause, "Pause freezes the encore")
	for i in range(41, 51):
		motion.advance(0.2, false)
		controller.apply_replay_input("don", i + (0.063 if i % 2 else 0.0))
	_assert(controller.scoring.combo == 10 and motion.cue.playing and motion.cue.stream == motion.COMBO, "Mixed hits can earn a fresh 10 after a break")
	controller._start_song()
	_assert(not motion.cleared and motion._encore_time == 0 and not motion.cue.playing, "Restart ends the encore")
	controller.free()


func _test_long_combo() -> void:
	var controller := _new_controller()
	controller.audio_player.stream = null
	var motion = controller.stage_motion
	# Dense Perfect runs put 96 and 192 wings immediately before both hundreds.
	for perfect in [false, true]:
		var spacing := 0.11 if perfect else 0.2
		controller.chart.notes.clear()
		for i in 221:
			controller.chart.notes.append({"id": str(i), "time_sec": i * spacing, "lane": "don", "kind": "don", "state": NoteModel.PENDING})
		controller._start_song()
		for i in 220:
			motion.advance(spacing, false)
			controller.apply_replay_input("don", i * spacing + (0.0 if perfect else 0.063))
			var combo := i + 1
			if combo % 50 == 0:
				_assert(motion.combo_stamp == combo and controller.hud.combo_plate.milestone == combo, "Long streak shows %d on both stage and HUD" % combo)
				_assert(motion.cue.playing and motion.cue.stream == motion.MILESTONES[combo], "Long streak %d always has a distinct cue" % combo)
			if combo == 203:
				_assert(motion.combo_stamp == 200 and controller.hud.combo_plate.count == 203, "The award holds its number while the live counter advances")
		_assert(controller.scoring.combo == 220 and motion.perfect_run == (220 if perfect else 0), "Both Good and Perfect reach 220 without changing judgments")
		_assert(motion.cleared and motion.combo_stamp == 0, "Clear survives the last milestone")
	motion.reset_performance()
	motion.perfect_run = 31
	motion.react(200, true, "perfect")
	_assert(motion.cleared and motion.perfect_run == 32 and motion.cue.stream == motion.MILESTONES[200], "200 wins a simultaneous clear and wings without losing progress")
	motion.advance(2.0, false)
	motion.react(250, true, "roll", 20)
	_assert(motion.combo_stamp == 250 and motion.cue.stream == motion.MILESTONES[150], "A roll can earn 250")
	motion.advance(2.0, false)
	motion.react(300, true, "good")
	motion.perfect_run = 31
	motion.advance(0.1, false)
	motion.react(301, true, "perfect")
	_assert(motion.combo_stamp == 300 and motion.cue.stream == motion.MILESTONES[200], "The next hit cannot cut off a hundred")
	controller._start_song()
	_assert(motion.combo_stamp == 0 and not motion.cue.playing, "Retry clears a live combo award")
	controller.free()


func _test_stage_reactions() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	for i in 12:
		controller.chart.notes.append({"id": str(i), "time_sec": float(i), "lane": "don", "kind": "don", "state": NoteModel.PENDING})
	controller._start_song()
	controller.audio_player.stop()
	var motion = controller.stage_motion
	controller.apply_replay_input("don", 0.0)
	controller.apply_replay_input("don", 1.063)
	_assert(motion.perfect_run == 0 and controller.scoring.combo == 2, "Good breaks only the Perfect run")
	controller.apply_replay_input("don", 2.0)
	controller.apply_replay_input("don", 2.45)
	_assert(motion.perfect_run == 1, "A free stroke does not change precision")
	controller.apply_replay_input("ka", 3.0)
	_assert(motion.perfect_run == 0, "Wrong-color misses break precision")
	controller.apply_replay_input("don", 3.0)
	controller._process_misses(4.3)
	_assert(motion.perfect_run == 0, "Expired notes break precision")
	controller.apply_replay_input("don", 5.0)
	controller.apply_replay_input("don", 6.12)
	_assert(motion.perfect_run == 0, "Bad breaks precision")

	motion.reset_performance()
	for i in 15:
		motion.react(i + 1, false, "perfect")
		motion.advance(0.25, false)
	motion.react(0, false, "roll", 1)
	motion.react(0, false, "balloon", 2)
	_assert(motion.perfect_run == 15 and motion.roll_heat > 0.0, "Long-note taps build heat but never farm Perfect")
	motion.react(16, false, "perfect")
	_assert(motion.stamp == 16 and motion.cue.stream == motion.RUSH, "Precision earns its own stamp and sound")
	_assert(motion.cue.bus == &"SFX" and motion.cue.max_polyphony == 1, "Stage cues share one SFX voice")
	controller._set_paused(true)
	var heat: float = motion.roll_heat
	controller._process(0.5)
	_assert(motion.roll_heat == heat and not motion.cue.playing, "Pause freezes heat and cuts the one-shot")
	controller._set_paused(false)
	motion.advance(1.1, false)
	motion.react(0, false, "pop", 10)
	_assert(motion.burst > 0.0 and not motion.cue.playing, "Back-to-back prizes keep visuals but suppress extra sounds")
	for i in range(17, 33):
		motion.advance(0.2, false)
		motion.react(i, i == 32, "perfect")
	_assert(motion.cleared and motion.stamp == 32 and motion.cue.stream == motion.FLARE, "A rare streak wins a simultaneous clear without losing the light change")
	motion.advance(0.93, false)
	motion.react(40, true, "roll", 10)
	_assert(motion.stamp == 32 and motion.cue.stream == motion.FLARE, "A lower prize cannot overwrite the wings")
	motion.advance(2.0, false)
	_assert(motion.cleared and motion.stamp == 0 and motion.roll_heat == 0.0, "Clear ambience persists beyond the wings")
	controller._start_song()
	_assert(motion.perfect_run == 0 and not motion.cue.playing, "Retry clears the run and reward sound")
	motion.perfect_run = 15
	motion.react(16, false, "perfect")
	motion.advance(0.8, false)
	motion.react(20, false, "good")
	_assert(motion.cue.stream == motion.COMBO, "Combo has its own cooldown after a short Perfect sweep")
	motion.reset_performance()
	motion.react(40, true, "good")
	_assert(motion.cleared and motion.cue.stream == motion.CROWD, "First clear takes precedence over a combo sound")
	motion.advance(1.1, false)
	motion.react(60, true, "roll", 20)
	_assert(motion.cue.stream == motion.CROWD, "Combo sounds let the cheer finish")
	motion.advance(1.0, false)
	motion.react(80, true, "roll", 40)
	_assert(motion.cue.stream == motion.MAJOR, "A roll extending the combo earns the larger cue")
	motion.reset_performance()
	motion.react(0, true, "pop", 3)
	_assert(motion.cleared and motion.cue.stream == motion.CROWD, "An ordinary clear wins over a balloon pop")
	motion.reset_performance()
	for taps in range(1, 11):
		motion.advance(0.3, false)
		motion.react(0, false, "roll", taps)
	_assert(motion.burst > 0.0 and not motion.cue.playing, "Slow taps earn visual feedback without the speed cue")
	motion.reset_performance()
	for taps in range(1, 11):
		motion.advance(0.1, false)
		motion.react(0, false, "roll", taps)
	_assert(motion.roll_heat > 0.8 and motion.cue.playing and motion.cue.stream == motion.RUSH, "Fast taps unlock a sweep at the same count")
	controller.free()


func _test_process_misses_marks_pending_as_missed() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller._process_misses(10.0)
	var miss_count := 0
	for note in controller.chart.notes:
		if String(note.get("state", NoteModel.PENDING)) == NoteModel.MISSED:
			miss_count += 1
	_assert(miss_count == controller.chart.notes.size(), "All pending notes should be marked missed at late time")
	_assert(controller.scoring.misses == controller.chart.notes.size(), "Miss count should match number of missed notes")
	_assert(controller.scoring.combo == 0, "Combo should be zero after miss processing")
	_assert(not controller.lane.has_meta("last_feedback_lane"), "An expired note must not simulate a player stroke")
	controller.free()


func _test_free_strokes_in_chart_rests() -> void:
	var controller := _new_controller()
	controller.chart = GameplayController.TjaParser.parse_file("res://tests/fixtures/tja/free_strokes.tja")
	controller._start_song()
	controller.clock.configure(null, 0.0)
	controller.apply_replay_input(NoteModel.DON, -0.151)
	_assert(controller.scoring.misses == 0 and not controller.hud.judgment_label.visible, "An early stroke before the first note should be free")
	for i in range(5):
		controller.apply_replay_input(controller.chart.notes[i].lane, i * 0.25)
	var score: int = controller.scoring.score
	var gauge: float = controller.soul_gauge.value
	controller.hud._process(1.0)
	var tags: Array[String] = []
	controller.game_event.connect(func(tag: String, _payload: Dictionary, _timestamp: int): tags.append(tag))

	controller.clock.fallback_time_sec = 2.0
	controller._hit(NoteModel.DON)
	controller.apply_replay_input(NoteModel.KA, 2.849)
	_assert(controller.lane.get_meta("last_feedback_lane") == NoteModel.KA, "A free rim stroke should still light the drum")
	_assert(controller.replay_recorder.inputs.size() == 1 and controller.replay_recorder.inputs[0].lane == NoteModel.DON, "Record the manual free stroke once")
	_assert(tags == ["player_response", "empty_hit", "player_response", "empty_hit"], "Rest strokes should only emit input and empty-stroke markers")
	_assert(controller.scoring.combo == 5 and controller.scoring.misses == 0 and controller.scoring.score == score and controller.soul_gauge.value == gauge, "Both colors should preserve the score, combo and gauge in a chart rest")
	_assert(not controller.hud.judgment_label.visible and controller.hud.combo_plate.break_left == 0.0 and not _has_effect(controller.hit_effects, "miss", "miss"), "A free stroke should neither display a judgment nor break the streak plate")

	controller.apply_replay_input(NoteModel.KA, 3.0)
	_assert(controller.scoring.combo == 6 and controller.chart.notes[5].state == NoteModel.HIT, "A free stroke should leave the next note playable")
	controller.apply_replay_input(NoteModel.DON, 4.151)
	_assert(controller.scoring.misses == 0 and controller.scoring.combo == 6, "A late stroke outside the window must not charge a second miss")
	controller._process_misses(4.151)
	controller._process_misses(4.5)
	_assert(controller.scoring.misses == 1 and controller.scoring.combo == 0 and tags.count("note_miss") == 1, "Only the expired pending note should break the streak")
	controller.free()


func _test_wrong_lane_in_note_window() -> void:
	var controller := _new_controller()
	controller._start_song()
	controller.apply_replay_input(NoteModel.KA, 0.0)
	_assert(controller.scoring.misses == 1 and controller.chart.notes[0].state == NoteModel.PENDING, "A wrong-color stroke on a pending note retains its existing penalty")
	controller.apply_replay_input(NoteModel.DON, 0.0)
	_assert(controller.scoring.perfects == 1, "A wrong-color stroke does not consume the pending note")
	controller.free()


func _test_roll_hit_without_normal_note() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "roll_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "roll",
		"kind": "roll_start",
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller.clock.advance(1.0)

	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)

	_assert(controller.scoring.roll_hits == 1, "Pressing Don during active roll should increment roll hit count")
	_assert(controller.scoring.score == 100, "Roll hit should add 100 score")
	_assert(controller.scoring.combo == 0, "Roll hit should not change combo")
	for i in 4:
		controller._unhandled_input(don_event)
	_assert(controller.stage_motion.cleared and controller.stage_motion.burst > 0.0, "A roll can cross the clear threshold")
	controller.stage_motion.advance(2.0, false)
	for i in 5:
		controller._unhandled_input(don_event)
	_assert(controller.stage_motion.burst > 0.0, "The tenth roll tap celebrates even without a combo")
	controller.free()


func _test_roll_extends_existing_combo_and_keeps_earned_points() -> void:
	var controller := _new_controller()
	controller.chart = GameplayController.TjaParser.parse_file("res://tests/fixtures/tja/streak_roll.tja")
	controller._start_song()
	controller.clock.configure(null, 0.0)
	for i in range(5):
		controller.apply_replay_input(controller.chart.notes[i].lane, i * 0.25)
	_assert(controller.scoring.combo == 5 and controller.scoring.score == 5100, "The fixture builds five progressively more valuable beats")
	var before_roll: float = controller.soul_gauge.value
	controller.apply_replay_input(NoteModel.KA, 2.0)
	controller.apply_replay_input(NoteModel.DON, 2.5)
	controller.apply_replay_input(NoteModel.KA, 3.5)
	controller.apply_replay_input(NoteModel.KA, 3.51)
	_assert(controller.scoring.roll_hits == 3 and controller.scoring.combo == 8 and controller.scoring.max_combo == 8, "Only the three taps inside the yellow bar should extend the streak")
	_assert(controller.scoring.score == 5418 and controller.soul_gauge.value > before_roll and controller.soul_gauge.value < 100.0, "Roll taps earn 105, 106 and 107 points and only part of the chart gauge")
	controller.apply_replay_input(NoteModel.DON, 4.0)
	_assert(controller.scoring.score == 6498 and controller.scoring.combo == 9, "The next normal beat carries the roll's bonus")
	var before_miss: float = controller.soul_gauge.value
	controller._process_misses(4.401)
	_assert(controller.scoring.combo == 0 and controller.scoring.score == 6498 and controller.soul_gauge.value == before_miss, "The expired note should break the bonus and preserve earned score and gauge")
	controller.apply_replay_input(NoteModel.DON, 5.0)
	_assert(controller.scoring.score == 7498 and controller.scoring.combo == 1, "The first hit after the break starts at base value")
	controller.free()


func _test_active_roll_is_not_missed_at_start_expiry() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "roll_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "roll",
		"kind": "roll_start",
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller._process_misses(1.25)
	_assert(controller.chart.notes[0]["state"] == NoteModel.PENDING, "Active roll should not miss before its end")
	_assert(controller.playing, "Single-roll chart should keep playing while roll is active")
	controller.free()


func _test_roll_finishes_without_miss_after_duration() -> void:
	var controller := _new_controller()
	controller.audio_player.stream = null
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "roll_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "roll",
		"kind": "roll_start",
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller._process_misses(3.2)
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "Expired roll should complete without miss")
	_assert(controller.scoring.misses == 0, "Expired roll should not increment misses")
	_assert(controller.playing == false, "Single-roll chart should finish after roll duration")
	controller.free()


func _test_normal_note_inside_roll_window_takes_priority() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "roll_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "roll",
		"kind": "roll_start",
		"state": NoteModel.PENDING,
	})
	controller.chart.notes.append({
		"id": "don_1",
		"time_sec": 1.5,
		"lane": NoteModel.DON,
		"kind": NoteModel.DON,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller.clock.advance(1.5)

	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)

	_assert(controller.chart.notes[1]["state"] == NoteModel.HIT, "Normal Don note should be hittable during active roll")
	_assert(controller.scoring.combo == 1, "Normal Don hit should update combo during active roll")
	_assert(controller.scoring.roll_hits == 0, "Normal Don priority should not also score a roll hit")
	controller.free()


func _test_balloon_hits_clear_note() -> void:
	var controller := _new_controller()
	controller.audio_player.stream = null
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "balloon_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "balloon",
		"kind": "balloon_start",
		"required_hits": 2,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller.clock.advance(1.0)

	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)
	_assert(controller.scoring.roll_hits == 1, "First balloon hit should count as roll hit")
	_assert(controller.scoring.score == 100, "First balloon hit should award roll score")
	_assert(controller.chart.notes[0]["state"] == NoteModel.PENDING, "Balloon should remain pending before required hits")

	controller._unhandled_input(don_event)
	_assert(controller.scoring.balloons_cleared == 1, "Required balloon hit should clear balloon")
	_assert(controller.stage_motion.cleared, "Balloon hits can trigger stage clear lighting")
	_assert(controller.scoring.score == 5100, "Balloon clear should add clear score after prior roll hit")
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "Cleared balloon should become hit")
	_assert(controller.playing == false, "Single-balloon chart should finish when balloon clears")
	controller.free()


func _test_balloon_hit_immediately_inflates_sprite() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "balloon_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "balloon",
		"kind": "balloon_start",
		"required_hits": 4,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller.clock.advance(1.0)
	controller.lane.update_notes(controller.chart.notes, 1.0, controller.timing_map)
	var before_scale := (controller.lane.note_nodes["balloon_1"] as Sprite2D).scale.x

	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)

	var after_scale := (controller.lane.note_nodes["balloon_1"] as Sprite2D).scale.x
	_assert(controller.chart.notes[0]["balloon_hits"] == 1, "Balloon hit should store hit count on the note")
	_assert(after_scale > before_scale, "Balloon hit should immediately inflate the visible sprite")
	controller.free()


func _test_balloon_expires_without_miss_when_not_cleared() -> void:
	var controller := _new_controller()
	controller.audio_player.stream = null
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "balloon_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "balloon",
		"kind": "balloon_start",
		"required_hits": 3,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller._process_misses(3.2)
	_assert(controller.chart.notes[0]["state"] == NoteModel.HIT, "Expired balloon should be consumed without normal miss")
	_assert(controller.scoring.misses == 0, "Expired balloon should not increment misses")
	_assert(controller.scoring.balloons_cleared == 0, "Uncleared expired balloon should not count as cleared")
	_assert(controller.playing == false, "Single-balloon chart should finish after duration")
	controller.free()


func _test_cleared_balloon_does_not_score_again() -> void:
	var controller := _new_controller()
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "balloon_1",
		"time_sec": 1.0,
		"duration_sec": 2.0,
		"lane": "balloon",
		"kind": "balloon_start",
		"required_hits": 1,
		"state": NoteModel.PENDING,
	})
	controller.chart.notes.append({
		"id": "don_future",
		"time_sec": 4.0,
		"lane": NoteModel.DON,
		"kind": NoteModel.DON,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller.clock.advance(1.0)

	var don_event := InputEventAction.new()
	don_event.action = "taiko_don"
	don_event.pressed = true
	controller._unhandled_input(don_event)
	controller._unhandled_input(don_event)

	_assert(controller.scoring.balloons_cleared == 1, "Cleared balloon should not clear again while chart continues")
	_assert(controller.scoring.score == 5000, "Second hit after clear should not add duplicate balloon score")
	_assert(controller.chart.notes[1]["state"] == NoteModel.PENDING, "Future note should keep chart playing for regression")
	controller.free()


func _test_gogo_event_updates_scoring_before_hit() -> void:
	var controller := _new_controller()
	controller.chart.timing_events.append({
		"time_sec": 0.0,
		"type": "gogo",
		"value": true,
	})
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, 0.0)
	controller._hit(NoteModel.DON)
	_assert(controller.scoring.score == 1200, "GOGO event at current time should multiply normal hit score")
	controller.free()


func _test_gogo_event_updates_lane_overlay() -> void:
	var controller := _new_controller()
	controller.chart.timing_events.append({
		"time_sec": 0.0,
		"type": "gogo",
		"value": true,
	})
	controller._start_song()
	controller._update_timing_states(0.0)
	var overlay := controller.lane.get_node("GogoOverlay") as CanvasItem
	_assert(overlay.visible, "GOGO timing event should show lane overlay")
	controller.free()


func _test_config_offsets_apply_to_clock_and_input() -> void:
	var controller := _new_controller()
	controller.game_config.chart_offset_ms = 250
	controller.game_config.input_offset_ms = 100
	controller._load_sample_chart()
	_assert(controller.audio_player.bus == "Music", "Gameplay music should use the Music audio bus")
	_assert(is_equal_approx(controller.clock.chart_offset_sec, controller.chart.offset_sec + 0.25), "Config chart offset should apply to song clock")
	controller._start_song()
	controller.audio_player.stop()
	controller.clock.configure(null, controller.chart.offset_sec + 0.25)
	controller._hit(NoteModel.DON)
	var recorded_time: float = float(controller.replay_recorder.inputs[0]["time_sec"])
	var expected_time: float = float(controller.chart.offset_sec) + 0.35
	_assert(absf(recorded_time - expected_time) <= 0.05, "Config input offset should apply to recorded hit time")
	_assert(controller.replay_recorder.input_offset_ms == 100, "Replay metadata should preserve input offset")
	controller.free()


func _test_song_finish_shows_result_payload() -> void:
	var controller := _new_controller()
	controller.audio_player.stream = null
	controller.chart.notes.clear()
	controller.chart.notes.append({
		"id": "don_1",
		"time_sec": 0.0,
		"lane": NoteModel.DON,
		"kind": NoteModel.DON,
		"state": NoteModel.PENDING,
	})
	controller._start_song()
	controller._hit(NoteModel.DON)

	var result_screen = controller.get("result_screen")
	var last_result = controller.get("last_result")
	_assert(controller.playing == false, "Single-note chart should stop when final note is resolved")
	_assert(result_screen != null, "Controller should expose a result screen")
	_assert(result_screen != null and result_screen.visible, "Result screen should be visible after song finish")
	_assert(not controller.hud.visible and result_screen.difficulty_label.text == "Oni · Level 1", "Results replace the live score and retain chart difficulty")
	_assert(last_result is Dictionary, "Controller should expose a result payload")
	if last_result is Dictionary:
		_assert(last_result["score"] == 1000, "Result payload should include final score")
		_assert(last_result.has("song_key"), "Result payload should include song key for score storage")
		_assert(last_result.has("course"), "Result payload should include course for score storage")
		if last_result.has("song_key"):
			_assert(last_result["song_key"] != "", "Result payload song key should not be empty")
		if last_result.has("course"):
			_assert(last_result["course"] == "Oni", "Result payload should include course for score storage")
		_assert(last_result["max_combo"] == 1, "Result payload should include max combo")
		_assert(last_result["perfects"] == 1, "Result payload should include perfect count")
		_assert(is_equal_approx(float(last_result["gauge"]), 100.0), "A perfect single-note chart should earn its full gauge")
		_assert(last_result["clear"] == true, "A full chart gauge should clear")
	controller._restart_song()
	_assert(controller.hud.visible and not result_screen.visible, "Retry restores the live HUD")
	controller.free()


func _test_music_and_notes_must_both_finish() -> void:
	var state := get_root().get_node("SessionState")
	state.selected_tja_path = "res://tests/fixtures/tja/song_outro.tja"
	state.selected_course_name = "Easy"
	var controller := _new_controller()
	var duration: float = controller.audio_player.stream.get_length()
	var endings: Array[String] = []
	controller.game_event.connect(func(tag: String, payload: Dictionary, _timestamp: int):
		if tag == "song_end":
			endings.append(payload.reason)
	)
	controller._start_song()
	controller.apply_replay_input(NoteModel.DON, 0.0)
	_assert(controller.playing and controller.last_result.is_empty() and not controller.result_screen.visible, "The final hit must leave the music outro playing")
	controller._set_paused(true)
	controller._process(1.0)
	_assert(controller.last_result.is_empty() and endings.is_empty(), "Pausing the outro must not complete the song")
	controller._restart_song()
	controller._process_misses(1.0)
	_assert(endings == ["restarted"] and not controller.result_screen.visible, "Retry discards the first outro and a final miss waits for the new outro")
	controller.audio_player.seek(duration - 0.15)
	await _wait_for_music_end(controller)
	_assert(controller.result_screen.visible and controller.last_result.get("misses") == 1 and endings == ["restarted", "completed"], "Natural audio end presents exactly one result")

	state.selected_course_name = "Hard"
	controller._load_sample_chart()
	controller._start_song()
	controller.audio_player.seek(duration - 0.15)
	await _wait_for_music_end(controller)
	_assert(controller.playing and not controller.result_screen.visible, "Music ending first must leave a later note playable")
	_assert(controller.clock.time_sec() >= duration - 0.05, "Chart time must continue from the end of the recording")
	controller._process(1.3)
	_assert(controller.result_screen.visible and controller.last_result.get("misses") == 1, "A post-audio note's expiry completes the chart")
	controller.free()
	state.clear_selection()


func _wait_for_music_end(controller: Node) -> void:
	var timeout := create_timer(2.0)
	while controller.audio_player.playing and timeout.time_left > 0.0:
		await process_frame
	await process_frame
	_assert(not controller.audio_player.playing, "The sample recording should reach natural EOF")


func _test_free_instantiated_scene() -> void:
	var controller := _new_controller()
	_assert(is_instance_valid(controller), "Controller instance should be valid before cleanup")
	controller.free()


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)


func _has_effect(hit_effects: Node, kind: String, judgment: String, note_kind: String = "") -> bool:
	for effect in hit_effects.effects:
		if effect.get_meta("effect_type", "") == kind and effect.get_meta("judgment", "") == judgment:
			if note_kind != "" and effect.get_meta("note_kind", "") != note_kind:
				continue
			return true
	return false
