extends SceneTree
## Rendered timing check with the bundled chart and the actual gameplay audio mix.
const Runtime = preload("res://addons/psygodot/psych_runtime.gd")
const Gameplay = preload("res://scenes/Gameplay.tscn")
var runtime := Runtime.new()
var game
var responses := 0
var perfects := 0
var end_reason := ""


func _initialize() -> void:
	call_deferred("_run")


func _record(tag: String, payload: Dictionary, timestamp_usec: int) -> void:
	var row: Dictionary = runtime.log_event("gameplay", tag, payload, timestamp_usec)
	if tag == "player_response" or tag == "note_hit":
		var marker: Dictionary = runtime.trigger_manager.marker_for(row)
		if not marker.is_empty():
			runtime.send_trigger(row, marker.code)
	if tag == "player_response":
		responses += 1
	elif tag == "note_hit" and payload.judgment == "perfect":
		perfects += 1
	elif tag == "song_end":
		end_reason = payload.reason


func _action(action_name: String) -> void:
	var event := InputEventAction.new()
	event.action = action_name
	event.pressed = true
	game._unhandled_input(event)


func _save_template(stream: AudioStreamWAV, destination: String) -> Error:
	# The project imports compressed WAVs. Preserve the original kit sample for matching.
	var source := ProjectSettings.globalize_path(stream.resource_path)
	if source.get_extension().to_lower() == "wav" and FileAccess.file_exists(source):
		return DirAccess.copy_absolute(source, destination)
	return stream.save_to_wav(destination)


func _run() -> void:
	var out := ProjectSettings.globalize_path("res://output/obs-hit-trial")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			out = arg.trim_prefix("--output-dir=")
	root.add_child(runtime)
	game = Gameplay.instantiate()
	root.add_child(game)
	if game.chart == null or game.audio_player.stream == null:
		printerr("Bundled sample chart and music are required")
		quit(1)
		return
	var config := {"game_name":"gdtaiko", "study_id":"obs-hit-trial", "participant_label":"automated-QA",
		"output_dir":out,
		"marker_config":JSON.parse_string(FileAccess.get_file_as_string("res://telemetry/marker_config.json")),
		"metadata":{"input_method":"scripted actions via manual handler", "chart_path":game.current_chart_path,
			"drum_kit":game.game_config.drum_kit, "judgment_label_home_xy":[148,164],
			"judgment_label_size":[224,56], "viewport_size":[1280,720]}}
	var session: Dictionary = await runtime.start_recorded_session(config)
	if session.is_empty():
		printerr("Capture failed: ", runtime.capture_error)
		quit(1)
		return
	print("Taiko timing trial: ", session.output_dir)
	var don_error := _save_template(game.don_sfx_player.stream, session.output_dir.path_join("don.wav"))
	var ka_error := _save_template(game.ka_sfx_player.stream, session.output_dir.path_join("ka.wav"))
	game.game_event.connect(_record)
	await create_timer(0.8).timeout
	_action("taiko_start")
	var deadline := Time.get_ticks_msec() + 30000
	var expected := 0
	for note in game.chart.notes:
		var target := float(note.time_sec) - float(game.game_config.input_offset_ms) / 1000.0
		if target < 0.5:
			continue
		expected += 1
		while game.playing and game.clock.time_sec() < target and Time.get_ticks_msec() < deadline:
			await process_frame
		if not game.playing or Time.get_ticks_msec() >= deadline:
			break
		_action("taiko_" + String(note.lane))
	while game.playing and Time.get_ticks_msec() < deadline:
		await process_frame
	await create_timer(0.7).timeout
	var ok := expected > 1 and responses == expected and perfects == expected and end_reason == "completed" and don_error == OK and ka_error == OK
	await runtime.finish_recorded_session("completed" if ok else "fixture_failed")
	runtime.shutdown()
	print("Taiko trial result: responses=", responses, " perfects=", perfects, " expected=", expected, " song_end=", end_reason, " templates=", [don_error,ka_error])
	quit(0 if ok else 1)
