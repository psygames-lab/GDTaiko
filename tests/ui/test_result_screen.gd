extends SceneTree

const ResultScreen := preload("res://scripts/ui/result_screen.gd")
const ScoreStore := preload("res://scripts/storage/score_store.gd")

var failed_count := 0


func _init() -> void:
	call_deferred("_test_result")


func _test_result() -> void:
	var screen := ResultScreen.new()
	root.add_child(screen)
	screen.build()
	_assert(not screen.visible, "Result screen should start hidden")
	var overlay = screen.get("overlay")
	var panel = screen.get("panel")
	_assert(overlay != null, "Result screen should include a full-screen overlay")
	_assert(panel != null, "Result screen should include a centered panel")
	_assert(panel.get_global_rect().get_center().is_equal_approx(overlay.get_rect().get_center()), "Result panel should share the viewport center")
	_assert(panel != null and panel.size.x >= 560.0, "Result panel should have stable width")

	screen.show_result({
		"score": 1234,
		"max_combo": 56,
		"perfects": 7,
		"goods": 8,
		"bads": 1,
		"misses": 2,
		"gauge": 80.07,
		"clear": true,
	})
	_assert(screen.visible, "Result screen should show after result payload")
	_assert(screen.score_label.text == "1234", "Score label should show payload score")
	_assert(screen.combo_label.text == "56", "Combo label should show payload max combo")
	_assert(screen.grade_labels.map(func(label): return label.text) == ["7", "8", "1", "2"], "Each judgment segment should show its own total")
	_assert(screen.gauge_label.text == "80.1%" and screen.meter.value == 80.07, "Results round to one decimal without changing the meter")
	_assert(screen.stamp.accessibility_name == "Clear" and screen.stamp.texture.region == ResultScreen.ComicStyle.CLEAR, "Clear result uses the clear stamp")
	screen.show_result({"max_combo": 215, "goods": 215, "bads": 0, "misses": 0, "clear": true})
	_assert(screen.combo_caption.text == "FULL COMBO!" and screen.combo_label.text == "215", "Good hits qualify for a full combo")
	screen.show_result({"max_combo": 150, "bads": 1, "misses": 0, "clear": true})
	_assert(screen.combo_caption.text == "MAX COMBO", "A Bad breaks full combo even without a miss")
	screen.show_result({"gauge": 59.99, "clear": false, "course": "3"}, "Sample", "", 60.0, 7)
	_assert(screen.gauge_label.text == "59.9%" and screen.stamp.texture.region == ResultScreen.ComicStyle.FAILED and screen.gauge_caption.text.contains("60%"), "A near miss still shows the gap to the clear threshold")
	_assert(screen.difficulty_label.text == "Oni · Level 7", "Numeric courses use the same names as song selection")
	_assert(screen.songs_button.has_focus(), "The result is immediately operable with the keyboard")
	var action := InputEventAction.new()
	action.action = "ui_right"
	action.pressed = true
	root.push_input(action)
	_assert(screen.retry_button.has_focus(), "Right selects Play Again")
	var retries := [0]
	screen.retry_requested.connect(func(): retries[0] += 1)
	action.action = "ui_accept"
	root.push_input(action)
	action.pressed = false
	root.push_input(action)
	_assert(retries[0] == 1, "Accept activates the selected result action exactly once")
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_DPAD_LEFT
	pad.pressed = true
	root.push_input(pad)
	_assert(screen.songs_button.has_focus(), "The D-pad returns focus to Song Select")
	var returns := [0]
	screen.songs_requested.connect(func(): returns[0] += 1)
	pad.button_index = JOY_BUTTON_A
	root.push_input(pad)
	pad.pressed = false
	root.push_input(pad)
	_assert(returns[0] == 1, "The controller accept button activates Song Select")

	var store := ScoreStore.new()
	store.path = "user://test_result_screen_scores.json"
	DirAccess.remove_absolute(store.path)
	screen.score_store = store
	screen.show_result({
		"song_key": "song_hash",
		"course": "Oni",
		"score": 2000,
		"max_combo": 10,
		"clear": true,
	})
	screen.show_result({
		"song_key": "song_hash",
		"course": "Oni",
		"score": 1000,
		"max_combo": 20,
		"clear": true,
	})
	_assert(store.best_result("song_hash", "Oni")["score"] == 2000, "Result screen should persist only best score")
	DirAccess.remove_absolute(store.path)

	screen.hide_result()
	_assert(not screen.visible, "Result screen should hide on request")
	screen.free()

	if failed_count == 0:
		print("PASS: ResultScreen")
		quit(0)
	else:
		push_error("FAIL: ResultScreen tests failed with %d assertion(s)." % failed_count)
		quit(1)


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
