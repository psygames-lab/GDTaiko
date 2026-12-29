extends SceneTree

const MenuSfx := preload("res://scripts/audio/menu_sfx.gd")

var failures := 0


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	change_scene_to_file("res://scenes/Main.tscn")
	await scene_changed
	await process_frame
	var main := current_scene
	var audio := root.get_node("MenuAudio") as AudioStreamPlayer
	_check(not audio.playing and audio.bus == &"SFX", "Opening the menu should be quiet and use the SFX bus")

	_key(KEY_DOWN)
	await process_frame
	_check(main.options_button.has_focus() and audio.stream == MenuSfx.MOVE, "Moving keyboard focus plays the paper flick")

	audio.stream = null
	await create_timer(0.09).timeout
	var motion := InputEventMouseMotion.new()
	motion.position = main.play_button.get_global_rect().get_center()
	motion.relative = Vector2(7, 4)
	root.push_input(motion, true)
	await process_frame
	_check(audio.stream == MenuSfx.MOVE, "Moving the pointer onto a different button plays the flick")

	_key(KEY_ENTER)
	await scene_changed
	_check(current_scene.name == "Options" and audio.stream == MenuSfx.CONFIRM, "Enter confirms and the cue survives the scene change")
	# Exercise the cues without saving changes to the player's configuration.
	current_scene.config = null
	var toggle := current_scene.debug_monitor_checkbox as CheckBox
	toggle.set_pressed_no_signal(false)
	toggle.button_pressed = true
	_check(audio.stream == MenuSfx.CONFIRM, "Switching on uses the stamp")
	toggle.button_pressed = false
	_check(audio.stream == MenuSfx.BACK, "Switching off uses the paper swipe")
	audio.play_cue(MenuSfx.MOVE)
	_check(audio.stream == MenuSfx.BACK, "A quick hover must not cut off a button press")
	audio.next_move_msec = 0
	audio.stream = null
	var slider := current_scene.sfx_volume_slider as HSlider
	slider.drag_started.emit()
	slider.value = 0.58
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	motion.position = slider.get_global_rect().get_center()
	root.push_input(motion, true)
	await process_frame
	_check(audio.stream == null, "Slider motion should not stack menu sounds")
	slider.drag_ended.emit(true)
	_check(audio.stream == MenuSfx.MOVE, "A changed slider plays a single release cue")
	_key(KEY_ESCAPE)
	await scene_changed
	_check(current_scene.name == "Main" and audio.stream == MenuSfx.BACK, "Escape plays the distinct return sound")
	await process_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = current_scene.options_button.get_global_rect().get_center()
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)
	await scene_changed
	_check(current_scene.name == "Options" and audio.stream == MenuSfx.CONFIRM, "A mouse click confirms with the same cue")
	await create_timer(0.30).timeout

	if failures == 0:
		print("PASS: MenuAudio")
	quit(1 if failures else 0)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event)
	event.pressed = false
	root.push_input(event)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)
