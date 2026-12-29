extends Node2D
class_name GameplayController

signal game_event(tag: String, payload: Dictionary, timestamp_usec: int)

const TjaParser := preload("res://scripts/chart/tja_parser.gd")
const TimingMap := preload("res://scripts/chart/timing_map.gd")
const Judge := preload("res://scripts/gameplay/judge.gd")
const Scoring := preload("res://scripts/gameplay/scoring.gd")
const SoulGauge := preload("res://scripts/gameplay/soul_gauge.gd")
const SongClock := preload("res://scripts/gameplay/song_clock.gd")
const RollManager := preload("res://scripts/gameplay/roll_manager.gd")
const BalloonManager := preload("res://scripts/gameplay/balloon_manager.gd")
const NoteLane := preload("res://scripts/gameplay/note_lane.gd")
const ComicStyle := preload("res://scripts/ui/comic_style.gd")
const CourseBadge := preload("res://scripts/ui/course_badge.gd")
const MenuSfx := preload("res://scripts/audio/menu_sfx.gd")
const HitEffects := preload("res://scripts/gameplay/hit_effects.gd")
const FrameMonitor := preload("res://scripts/debug/frame_monitor.gd")
const TaikoTheme := preload("res://scripts/theme/taiko_theme.gd")
const AudioFile := preload("res://scripts/audio/audio_file.gd")
const TaikoHud := preload("res://scripts/ui/hud.gd")
const ResultScreen := preload("res://scripts/ui/result_screen.gd")
const NoteModel := preload("res://scripts/gameplay/note_model.gd")
const ReplayRecorder := preload("res://scripts/replay/replay_recorder.gd")
const GameConfig := preload("res://scripts/config/game_config.gd")
const ResultScene := preload("res://scenes/Result.tscn")

const HIT_POSITION := Vector2(NoteLane.HIT_X, NoteLane.NOTE_Y)
const SAMPLE_CHART_PATH := "res://assets/sample/sample.tja"
const SongStage := preload("res://scripts/theme/song_stage.gd")
const StageMotion := preload("res://scripts/gameplay/stage_motion.gd")
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)
const SONG_SELECT_SCENE_PATH := "res://scenes/SongSelect.tscn"

var chart
var timing_map := TimingMap.new()
var judge := Judge.new()
var scoring := Scoring.new()
var soul_gauge := SoulGauge.new()
var roll_manager := RollManager.new()
var balloon_manager := BalloonManager.new()
var clock: SongClock
var lane: NoteLane
var hit_effects: HitEffects
var frame_monitor: FrameMonitor
var hud: TaikoHud
var result_screen: ResultScreen
var replay_recorder: ReplayRecorder
var audio_player: AudioStreamPlayer
var don_sfx_player: AudioStreamPlayer
var ka_sfx_player: AudioStreamPlayer
var skin_background: TextureRect
var stage_motion: StageMotion
var pause_button: Button
var pause_menu: CanvasLayer
var resume_button: Button
var restart_button: Button
var back_to_select_button: Button
var game_config: GameConfig
var theme: TaikoTheme
var don_texture: Texture2D
var ka_texture: Texture2D
var playing := false
var gameplay_paused := false
var last_result: Dictionary = {}
var current_chart_path := SAMPLE_CHART_PATH
var _music_pending := false
var _event_song_active := false
var _event_song_time_sec := 0.0
var _event_input_source := "manual"
var _event_input_index := 0


func _ready() -> void:
	_build_scene()
	_load_sample_chart()


func _process(delta: float) -> void:
	_update_frame_monitor(delta)
	if not gameplay_paused and not result_screen.visible:
		stage_motion.advance(delta, scoring.gogo_active)
	if not playing or gameplay_paused:
		return
	clock.advance(delta)
	var song_time := clock.time_sec()
	_event_song_time_sec = song_time
	_update_timing_states(song_time)
	lane.update_notes(chart.notes, song_time, timing_map)
	_process_misses(song_time)


func _unhandled_input(event: InputEvent) -> void:
	if result_screen.visible:
		if event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_return_to_song_select()
		return
	if _is_pause_event(event):
		_toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if gameplay_paused:
		return
	if not playing and (event.is_action_pressed("taiko_start") or event.is_action_pressed("ui_accept")):
		_start_song()
	elif event.is_action_pressed("taiko_don"):
		_hit(NoteModel.DON)
	elif event.is_action_pressed("taiko_ka"):
		_hit(NoteModel.KA)


func _build_scene() -> void:
	game_config = GameConfig.new()
	game_config.load_config()
	game_config.apply_to_project()
	theme = TaikoTheme.load_active()

	_add_skin_background()

	audio_player = AudioStreamPlayer.new()
	audio_player.name = "Audio"
	audio_player.bus = "Music"
	audio_player.finished.connect(_on_music_finished)
	add_child(audio_player)

	don_sfx_player = _build_hit_sfx_player("DonSfx", theme.drum_sound(game_config.drum_kit, "don"))
	ka_sfx_player = _build_hit_sfx_player("KaSfx", theme.drum_sound(game_config.drum_kit, "ka"))

	clock = SongClock.new()
	add_child(clock)

	lane = NoteLane.new()
	lane.name = "Lane"
	add_child(lane)
	lane.build_skin()
	lane.apply_theme(theme)

	hit_effects = HitEffects.new()
	hit_effects.name = "HitEffects"
	add_child(hit_effects)

	frame_monitor = FrameMonitor.new()
	frame_monitor.name = "FrameMonitor"
	frame_monitor.position = Vector2(1032.0, 16.0)
	frame_monitor.visible = game_config.show_debug_monitor
	frame_monitor.build()
	add_child(frame_monitor)

	hud = TaikoHud.new()
	hud.name = "Hud"
	hud.build()
	hud.start_button.pressed.connect(_start_song)
	hud.show_timing = game_config.show_debug_monitor
	add_child(hud)

	result_screen = ResultScene.instantiate() as ResultScreen
	result_screen.name = "Result"
	add_child(result_screen)
	result_screen.build()
	result_screen.songs_requested.connect(_return_to_song_select)
	result_screen.retry_requested.connect(_restart_song)
	result_screen.apply_theme(theme)

	_build_pause_controls()


func _update_frame_monitor(delta: float) -> void:
	if frame_monitor == null:
		return
	var active_note_count := 0
	if lane != null:
		active_note_count = lane.active_sprites.size()
	frame_monitor.update_metrics(delta, active_note_count)


func _add_skin_background() -> void:
	skin_background = TextureRect.new()
	skin_background.name = "SkinBackground"
	skin_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	skin_background.stretch_mode = TextureRect.STRETCH_SCALE
	skin_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin_background.modulate = Color(1.0, 1.0, 1.0, 0.78)
	skin_background.z_index = -100
	add_child(skin_background)
	skin_background.size = VIEWPORT_SIZE
	stage_motion = StageMotion.new()
	add_child(stage_motion)


func _load_sample_chart() -> void:
	var chart_path := SAMPLE_CHART_PATH if OS.has_feature("editor") else "res://songs/block-party-beat/block-party-beat.tja"
	var audio_path := ""
	var selected_course_name := ""
	var selected_course_index := -1
	var session := get_node_or_null("/root/SessionState")
	if session != null and String(session.get("selected_tja_path")) != "":
		chart_path = String(session.get("selected_tja_path"))
		audio_path = String(session.get("selected_audio_path"))
		selected_course_name = String(session.get("selected_course_name"))
		selected_course_index = int(session.get("selected_course_index"))
	current_chart_path = chart_path
	chart = _parse_selected_chart(chart_path, selected_course_name, selected_course_index)
	if chart == null:
		push_error("Failed to load chart from %s" % chart_path)
		hud.set_status("Missing chart")
		return
	var stage_id := SongStage.resolve_for_chart(chart_path, String(chart.metadata.get("GENRE", "")))
	skin_background.texture = SongStage.load_texture(stage_id)
	stage_motion.set_stage(stage_id)
	lane.set_drum_stage(stage_id)
	hit_effects.stage_id = stage_id
	don_texture = theme.get_note_don_texture(stage_id)
	if don_texture == null:
		don_texture = _load_note_texture("res://assets/notes/note_don.png", Color.RED)
	ka_texture = theme.get_note_ka_texture(stage_id)
	if ka_texture == null:
		ka_texture = _load_note_texture("res://assets/notes/note_ka.png", Color.CORNFLOWER_BLUE)
	lane.configure(don_texture, ka_texture)
	hud.set_note_textures(don_texture, ka_texture)
	hud.apply_theme(theme, stage_id)
	if audio_path == "":
		audio_path = _resolve_chart_audio_path(chart_path, String(chart.wave))
	var loaded_stream := AudioFile.load_stream(audio_path)
	if loaded_stream is AudioStreamWAV and loaded_stream.loop_mode != AudioStreamWAV.LOOP_DISABLED:
		loaded_stream = loaded_stream.duplicate()
		loaded_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	elif (loaded_stream is AudioStreamOggVorbis or loaded_stream is AudioStreamMP3) and loaded_stream.loop:
		loaded_stream = loaded_stream.duplicate()
		loaded_stream.loop = false
	audio_player.stream = loaded_stream
	clock.configure(audio_player, chart.offset_sec + (float(game_config.chart_offset_ms) / 1000.0))
	_build_timing_map()
	lane.spawn_notes(chart.notes)
	lane.update_notes(chart.notes, clock.chart_offset_sec, timing_map)
	hud.update_score(scoring.score, scoring.combo)
	hud.update_gauge(soul_gauge.value)
	_show_ready()


func _show_ready() -> void:
	if chart == null:
		hud.set_status("Missing chart")
	else:
		hud.set_status("Ready", chart.title, CourseBadge.description(chart.course, chart.level))


func _start_song() -> void:
	if chart == null:
		return
	_end_song_event("restarted")
	_set_paused(false)
	for note in chart.notes:
		note["state"] = NoteModel.PENDING
		if balloon_manager.is_balloon(note):
			note["balloon_hits"] = 0
	lane.spawn_notes(chart.notes)
	lane.update_notes(chart.notes, clock.chart_offset_sec, timing_map)
	lane.clear_input_feedback()
	hit_effects.clear_effects()
	hud.reset_feedback()
	scoring.reset()
	stage_motion.reset_performance()
	soul_gauge.configure(chart.notes)
	roll_manager.reset()
	balloon_manager.reset()
	scoring.set_gogo(false)
	hud.set_gogo(false)
	result_screen.hide_result()
	hud.show()
	pause_button.show()
	last_result = {}
	replay_recorder = ReplayRecorder.new()
	replay_recorder.start(_chart_replay_hash(current_chart_path), chart.course, int(round((chart.offset_sec + (float(game_config.chart_offset_ms) / 1000.0)) * 1000.0)), game_config.input_offset_ms)
	clock.reset()
	_event_input_index = 0
	_event_song_time_sec = clock.chart_offset_sec
	_event_song_active = true
	if game_event.has_connections():
		game_event.emit("song_start", {
			"chart_path": current_chart_path,
			"course": chart.course,
			"chart_offset_sec": clock.chart_offset_sec,
			"input_offset_ms": game_config.input_offset_ms,
			"notes": chart.notes,
		}, Time.get_ticks_usec())
	_music_pending = audio_player.stream != null
	if _music_pending:
		audio_player.stop()
		audio_player.play()
	playing = true
	hud.update_score(scoring.score, scoring.combo)
	hud.update_gauge(soul_gauge.value)
	hud.set_status("Playing")


func _build_pause_controls() -> void:
	pause_button = Button.new()
	pause_button.name = "PauseButton"
	pause_button.focus_mode = Control.FOCUS_NONE
	ComicStyle.sticker_button(pause_button, "Pause", ComicStyle.BEAT_INK, ComicStyle.PAUSE)
	pause_button.tooltip_text = "Pause (Esc)"
	pause_button.position = Vector2(1192, 15)
	pause_button.size = Vector2(58, 58)
	pause_button.z_index = 100
	pause_button.pressed.connect(_toggle_pause)
	add_child(pause_button)

	pause_menu = CanvasLayer.new()
	pause_menu.name = "PauseMenu"
	pause_menu.layer = 20
	pause_menu.visible = false
	add_child(pause_menu)

	var overlay := ColorRect.new()
	overlay.name = "PauseOverlay"
	overlay.position = Vector2.ZERO
	overlay.size = VIEWPORT_SIZE
	overlay.color = Color(0.0, 0.0, 0.0, 0.48)
	pause_menu.add_child(overlay)

	var panel := Panel.new()
	panel.name = "PausePanel"
	panel.position = Vector2(440.0, 210.0)
	panel.size = Vector2(400.0, 280.0)
	panel.add_theme_stylebox_override("panel", ComicStyle.box(ComicStyle.INK, ComicStyle.PAPER, 4))
	pause_menu.add_child(panel)

	var title := ComicStyle.sticker(ComicStyle.STAGE_INK, ComicStyle.PAUSED, Rect2(81, -34, 238, 105))
	title.name = "PauseTitle"
	title.accessibility_name = "Paused"
	panel.add_child(title)

	resume_button = _pause_menu_button("ResumeButton", "Resume", Vector2(65, 74))
	restart_button = _pause_menu_button("RestartButton", "Restart", Vector2(87, 137))
	back_to_select_button = _pause_menu_button("BackToSelectButton", "Song Select", Vector2(66, 200))
	panel.add_child(resume_button)
	panel.add_child(restart_button)
	panel.add_child(back_to_select_button)
	resume_button.pressed.connect(_resume_song)
	restart_button.pressed.connect(_restart_song)
	back_to_select_button.pressed.connect(_return_to_song_select)
	var actions := [resume_button, restart_button, back_to_select_button]
	for i in actions.size():
		var button: Button = actions[i]
		button.focus_neighbor_top = button.get_path_to(actions[posmod(i - 1, actions.size())])
		button.focus_neighbor_bottom = button.get_path_to(actions[(i + 1) % actions.size()])
		button.focus_previous = button.focus_neighbor_top
		button.focus_next = button.focus_neighbor_bottom


func _pause_menu_button(button_name: String, text: String, position: Vector2) -> Button:
	var button := Button.new()
	button.name = button_name
	button.text = text.to_upper()
	ComicStyle.button(button, button_name == "ResumeButton")
	button.add_theme_font_size_override("font_size", 27)
	button.position = position
	button.size = Vector2(260, 57)
	button.rotation_degrees = 1.5 if button_name == "RestartButton" else -1.0
	return button


func _is_pause_event(event: InputEvent) -> bool:
	return event.is_action_pressed("ui_cancel")


func _toggle_pause() -> void:
	MenuSfx.cue(self, MenuSfx.BACK if gameplay_paused else MenuSfx.CONFIRM)
	_set_paused(not gameplay_paused)


func _resume_song() -> void:
	MenuSfx.cue(self, MenuSfx.BACK)
	_set_paused(false)


func _restart_song() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	_set_paused(false)
	_start_song()


func _return_to_song_select() -> void:
	MenuSfx.cue(self, MenuSfx.BACK)
	_end_song_event("song_select")
	playing = false
	_set_paused(false)
	if audio_player != null:
		audio_player.stop()
	set_meta("last_scene_request", SONG_SELECT_SCENE_PATH)
	call_deferred("_change_scene_to_file", SONG_SELECT_SCENE_PATH)


func _change_scene_to_file(path: String) -> void:
	if is_inside_tree():
		get_tree().change_scene_to_file(path)


func _set_paused(paused: bool) -> void:
	var changed := gameplay_paused != paused
	gameplay_paused = paused
	if paused:
		stage_motion.cue.stop()
	if pause_menu != null:
		pause_menu.visible = gameplay_paused
		if gameplay_paused:
			resume_button.grab_focus()
	if audio_player != null:
		audio_player.stream_paused = gameplay_paused
	if hud != null:
		if gameplay_paused or playing:
			hud.set_status("Paused" if gameplay_paused else "Playing")
		else:
			_show_ready()
	if changed and _event_song_active and game_event.has_connections():
		game_event.emit("pause" if paused else "resume", {
			"last_observed_song_time_sec": _event_song_time_sec,
		}, Time.get_ticks_usec())


func _hit(lane_name: String, record_replay_input: bool = true) -> void:
	if not playing or chart == null:
		_play_drum_stroke(lane_name)
		return
	var song_time := clock.time_sec() + (float(game_config.input_offset_ms) / 1000.0)
	_apply_hit_at(lane_name, song_time, record_replay_input)


func apply_replay_input(lane_name: String, replay_song_time_sec: Variant = null) -> void:
	if not playing or chart == null:
		return
	var song_time := clock.time_sec()
	if replay_song_time_sec != null:
		song_time = float(replay_song_time_sec)
	_apply_hit_at(lane_name, song_time, false)


func _apply_hit_at(lane_name: String, song_time: float, record_replay_input: bool) -> void:
	_play_drum_stroke(lane_name)
	_event_song_time_sec = song_time
	_event_input_source = "manual" if record_replay_input else "replay"
	_event_input_index += 1
	if game_event.has_connections():
		game_event.emit("player_response", {
			"lane": lane_name,
			"song_time_sec": song_time,
			"source": _event_input_source,
			"input_index": _event_input_index,
		}, Time.get_ticks_usec())
	if replay_recorder != null and record_replay_input:
		replay_recorder.record_input(song_time, lane_name)
	_update_timing_states(song_time)
	var best_note: Dictionary = {}
	var best_error := INF
	var wrong_lane_in_window := false

	for note in chart.notes:
		if String(note.get("state", NoteModel.PENDING)) != NoteModel.PENDING:
			continue
		if balloon_manager.is_balloon(note):
			continue
		if roll_manager.is_roll(note):
			continue
		var error := absf(float(note["time_sec"]) - song_time)
		if error > Judge.BAD_SEC:
			continue
		if String(note.get("lane", NoteModel.DON)) != lane_name:
			wrong_lane_in_window = true
			continue
		if error < best_error:
			best_error = error
			best_note = note

	if best_note.is_empty():
		if _apply_active_long_note_hit(song_time, lane_name):
			return
		_handle_unmatched_stroke(lane_name, song_time, wrong_lane_in_window)
		return

	var result := judge.judge(float(best_note["time_sec"]), song_time)

	best_note["state"] = NoteModel.HIT
	lane.hide_note(String(best_note["id"]))
	var note_kind := String(best_note.get("kind", lane_name))
	soul_gauge.apply_judgment(result["judgment"], note_kind, scoring.combo, String(best_note["id"]))
	scoring.apply_judgment(result["judgment"], note_kind)
	stage_motion.react(scoring.combo, soul_gauge.is_clear(), result["judgment"])
	hit_effects.spawn_hit(HIT_POSITION, result["judgment"], note_kind)
	hud.update_score(scoring.score, scoring.combo)
	hud.update_gauge(soul_gauge.value)
	hud.show_judgment(result["judgment"], result["timing_error_ms"])
	if game_event.has_connections():
		_emit_note_event("note_hit", best_note, song_time, {
			"judgment": result["judgment"],
			"timing_error_ms": result["timing_error_ms"],
		})
	_process_song_finished()


func _apply_active_long_note_hit(song_time: float, lane_name: String) -> bool:
	if _apply_active_balloon_hit(song_time, lane_name):
		return true
	return _apply_active_roll_hit(song_time, lane_name)


func _apply_active_balloon_hit(song_time: float, lane_name: String) -> bool:
	for note in chart.notes:
		if String(note.get("state", NoteModel.PENDING)) != NoteModel.PENDING:
			continue
		if not balloon_manager.is_balloon(note):
			continue
		if not roll_manager.is_active(note, song_time):
			continue
		var popped := balloon_manager.register_hit(note)
		soul_gauge.apply_long_hit(String(note["id"]))
		stage_motion.react(0, soul_gauge.is_clear(), "pop" if popped else "balloon", note["balloon_hits"])
		hud.update_gauge(soul_gauge.value)
		hit_effects.spawn_roll(HIT_POSITION, lane_name, popped)
		if popped:
			note["state"] = NoteModel.HIT
			lane.hide_note(String(note["id"]))
			scoring.apply_balloon_clear()
			if game_event.has_connections():
				_emit_note_event("balloon_hit", note, song_time, {
					"hits": note["balloon_hits"], "cleared": true,
				})
			_process_song_finished()
		else:
			scoring.apply_balloon_hit()
			lane.update_notes([note], song_time, timing_map)
			if game_event.has_connections():
				_emit_note_event("balloon_hit", note, song_time, {
					"hits": note["balloon_hits"], "cleared": false,
				})
		hud.update_score(scoring.score, scoring.combo)
		return true
	return false


func _apply_active_roll_hit(song_time: float, lane_name: String) -> bool:
	for note in chart.notes:
		if String(note.get("state", NoteModel.PENDING)) != NoteModel.PENDING:
			continue
		if not roll_manager.is_roll(note):
			continue
		if not roll_manager.is_active(note, song_time):
			continue
		roll_manager.register_hit(note)
		hit_effects.spawn_roll(HIT_POSITION, lane_name)
		scoring.apply_roll_hit()
		soul_gauge.apply_long_hit(String(note["id"]))
		hud.update_score(scoring.score, scoring.combo)
		hud.update_gauge(soul_gauge.value)
		var taps := roll_manager.hit_count(String(note["id"]))
		stage_motion.react(scoring.combo, soul_gauge.is_clear(), "roll", taps)
		hud.show_roll_count(taps)
		if game_event.has_connections():
			_emit_note_event("roll_hit", note, song_time, {
				"hits": taps,
			})
		return true
	return false


func _handle_unmatched_stroke(lane_name: String, song_time: float, wrong_lane_in_window: bool) -> void:
	if wrong_lane_in_window:
		scoring.apply_judgment("miss")
		stage_motion.react(0, soul_gauge.is_clear(), "miss")
		hit_effects.spawn_miss(HIT_POSITION)
		hud.update_score(scoring.score, scoring.combo)
		hud.show_judgment("miss", 0.0)
	if game_event.has_connections():
		game_event.emit("empty_hit", {
			"lane": lane_name, "song_time_sec": song_time,
			"source": _event_input_source, "input_index": _event_input_index,
			"score": scoring.score, "combo": scoring.combo,
		}, Time.get_ticks_usec())


func _build_timing_map() -> void:
	timing_map = TimingMap.new()
	for event in chart.timing_events:
		timing_map.add_event(float(event["time_sec"]), String(event["type"]), event["value"])


func _update_timing_states(song_time: float) -> void:
	var gogo := false
	for event in chart.timing_events:
		if String(event["type"]) == "gogo" and float(event["time_sec"]) <= song_time:
			gogo = bool(event["value"])
	scoring.set_gogo(gogo)
	hud.set_gogo(gogo)
	lane.set_gogo(gogo)


func _process_misses(song_time: float) -> void:
	if chart == null:
		return
	_event_song_time_sec = song_time
	for note in chart.notes:
		if String(note.get("state", NoteModel.PENDING)) != NoteModel.PENDING:
			continue
		var expiry_time := float(note["time_sec"])
		if balloon_manager.is_balloon(note):
			expiry_time += float(note.get("duration_sec", 0.0))
			if judge.is_expired(expiry_time, song_time):
				note["state"] = NoteModel.HIT
				lane.hide_note(String(note["id"]))
				if game_event.has_connections():
					_emit_note_event("balloon_end", note, song_time, {
						"source": "game", "input_index": 0, "cleared": false,
						"hits": int(note.get("balloon_hits", 0)),
					})
			continue
		if roll_manager.is_roll(note):
			expiry_time += float(note.get("duration_sec", 0.0))
			if judge.is_expired(expiry_time, song_time):
				note["state"] = NoteModel.HIT
				lane.hide_note(String(note["id"]))
				if game_event.has_connections():
					_emit_note_event("roll_end", note, song_time, {
						"source": "game", "input_index": 0,
						"hits": roll_manager.hit_count(String(note["id"])),
					})
			continue
		if judge.is_expired(expiry_time, song_time):
			note["state"] = NoteModel.MISSED
			scoring.apply_judgment("miss")
			stage_motion.react(0, soul_gauge.is_clear(), "miss")
			hit_effects.spawn_miss(HIT_POSITION)
			hud.update_score(scoring.score, scoring.combo)
			hud.show_judgment("miss", 0.0)
			lane.hide_note(String(note["id"]))
			if game_event.has_connections():
				_emit_note_event("note_miss", note, song_time, {
					"source": "game", "input_index": 0, "reason": "expired",
				})
	_process_song_finished()


func _on_music_finished() -> void:
	_music_pending = false
	if playing and clock.using_audio_position:
		# Remaining chart notes continue from the end of the recording.
		clock.fallback_time_sec = audio_player.stream.get_length()
		_event_song_time_sec = clock.time_sec()
	_process_song_finished()


func _process_song_finished() -> void:
	if not playing or gameplay_paused or _music_pending:
		return
	for note in chart.notes:
		if String(note.get("state", NoteModel.PENDING)) == NoteModel.PENDING:
			return
	playing = false
	last_result = _build_result_payload()
	if replay_recorder != null:
		replay_recorder.set_result(last_result)
	_end_song_event("completed")
	pause_button.hide()
	hud.hide()
	var state := get_node_or_null("/root/SessionState")
	var cover := String(state.selected_cover_path) if state != null and state.selected_tja_path == current_chart_path else ""
	result_screen.show_result(last_result, chart.title, cover, SoulGauge.CLEAR_THRESHOLD, chart.level)


func _emit_note_event(tag: String, note: Dictionary, song_time: float, details: Dictionary) -> void:
	if not game_event.has_connections():
		return
	var payload := {
		"note_id": note["id"], "lane": note["lane"],
		"scheduled_time_sec": note["time_sec"], "song_time_sec": song_time,
		"source": _event_input_source, "input_index": _event_input_index,
		"score": scoring.score, "combo": scoring.combo,
	}
	payload.merge(details, true)
	game_event.emit(tag, payload, Time.get_ticks_usec())


func _end_song_event(reason: String) -> void:
	if not _event_song_active:
		return
	_event_song_active = false
	if game_event.has_connections():
		game_event.emit("song_end", {
			"reason": reason, "result": _build_result_payload(),
			"last_observed_song_time_sec": _event_song_time_sec,
		}, Time.get_ticks_usec())


func _exit_tree() -> void:
	_end_song_event("scene_exit")


func _build_result_payload() -> Dictionary:
	return {
		"score": scoring.score,
		"song_key": current_chart_path,
		"course": chart.course,
		"max_combo": scoring.max_combo,
		"perfects": scoring.perfects,
		"goods": scoring.goods,
		"bads": scoring.bads,
		"misses": scoring.misses,
		"gauge": soul_gauge.value,
		"clear": soul_gauge.is_clear(),
	}


func _build_hit_sfx_player(player_name: String, stream: AudioStream) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.name = player_name
	player.bus = "SFX"
	player.max_polyphony = 4
	player.stream = stream
	add_child(player)
	return player


func _play_drum_stroke(lane_name: String) -> void:
	lane.show_input_feedback(lane_name)
	set_meta("last_sfx_lane", lane_name)
	var player := don_sfx_player if lane_name == NoteModel.DON else ka_sfx_player
	if player == null or player.stream == null:
		return
	player.play()


func _parse_selected_chart(chart_path: String, course_name: String, course_index: int) -> Variant:
	if course_name != "":
		var candidates := TjaParser.parse_courses_file(chart_path)
		if course_index >= 0 and course_index < candidates.size():
			var indexed_candidate = candidates[course_index]
			if String(indexed_candidate.course).to_lower() == course_name.to_lower():
				return indexed_candidate
		for candidate in candidates:
			if String(candidate.course).to_lower() == course_name.to_lower():
				return candidate
	return TjaParser.parse_file(chart_path)


func _resolve_chart_audio_path(chart_path: String, wave_path: String) -> String:
	if wave_path == "":
		return ""
	if wave_path.begins_with("res://") or wave_path.begins_with("user://") or wave_path.is_absolute_path():
		return wave_path
	return chart_path.get_base_dir().path_join(wave_path)


func _load_note_texture(path: String, fallback_color: Color) -> Texture2D:
	if ResourceLoader.exists(path):
		var texture := load(path)
		if texture is Texture2D:
			return texture

	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var center := Vector2(64.0, 64.0)
	var radius := 48.0
	for x in range(0, 128):
		for y in range(0, 128):
			var point := Vector2(x, y)
			if center.distance_to(point) <= radius:
				image.set_pixel(x, y, fallback_color)
	return ImageTexture.create_from_image(image)


func _chart_replay_hash(path: String) -> String:
	if FileAccess.file_exists(path):
		return FileAccess.get_file_as_string(path).sha256_text()
	return path.sha256_text()
