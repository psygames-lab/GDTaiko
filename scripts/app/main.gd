extends Control

const GameConfig := preload("res://scripts/config/game_config.gd")

const StageMotion := preload("res://scripts/gameplay/stage_motion.gd")
const SongStage := preload("res://scripts/theme/song_stage.gd")
const ComicStyle := preload("res://scripts/ui/comic_style.gd")
const MenuSfx := preload("res://scripts/audio/menu_sfx.gd")
const VIEWPORT_SIZE := Vector2(1280.0, 720.0)

static var _last_stage := ""

var stage_motion: StageMotion
var play_button: Button
var options_button: Button
var quit_button: Button


func _ready() -> void:
	var config := GameConfig.new()
	config.load_config()
	config.apply_to_project()
	build()


func _process(delta: float) -> void:
	if stage_motion != null:
		stage_motion.advance(delta, false)


func build() -> void:
	if play_button != null:
		return
	_add_background()

	var dim := ColorRect.new()
	dim.name = "BackgroundDim"
	dim.color = Color("#19102020")
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var title := ComicStyle.sticker(ComicStyle.MENU_INK, ComicStyle.LOGO, Rect2(42, 41, 585, 259))
	title.name = "Title"
	title.accessibility_name = "GDTaiko"
	title.rotation_degrees = -2
	add_child(title)

	play_button = _menu_button("Play", ComicStyle.PLAY, Rect2(114, 321, 364, 112), -2.0)
	play_button.pressed.connect(_on_play_pressed)
	options_button = _menu_button("Options", ComicStyle.OPTIONS, Rect2(154, 454, 303, 95), 2.0)
	options_button.pressed.connect(_on_options_pressed)
	quit_button = _menu_button("Quit", ComicStyle.QUIT, Rect2(191, 572, 234, 68), -3.0)
	quit_button.pressed.connect(_on_quit_pressed)
	_add_fullscreen_button()
	if is_inside_tree():
		play_button.grab_focus()


func _add_fullscreen_button() -> void:
	var button := Button.new()
	button.name = "FullscreenButton"
	button.accessibility_name = "Toggle fullscreen"
	button.tooltip_text = "Toggle fullscreen (F11)"
	button.position = Vector2(1142, 22)
	button.size = Vector2(115, 54)
	button.rotation_degrees = -4
	button.text = "F11"
	button.add_theme_font_size_override("font_size", 27)
	ComicStyle.button(button, true)
	button.draw.connect(_draw_fullscreen_icon.bind(button))
	button.pressed.connect(_toggle_fullscreen)
	add_child(button)
	if is_inside_tree():
		get_window().size_changed.connect(button.queue_redraw)


func _draw_fullscreen_icon(button: Button) -> void:
	var center := button.size * 0.5
	var full := is_inside_tree() and get_window().mode == Window.MODE_EXCLUSIVE_FULLSCREEN
	for direction in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)]:
		var corner: Vector2 = center + direction * (Vector2(28, 4) if full else Vector2(38, 13))
		var arm: Vector2 = direction * (9 if full else -9)
		button.draw_polyline([corner + Vector2(arm.x, 0), corner, corner + Vector2(0, arm.y)], ComicStyle.INK, 3.5, true)


func _toggle_fullscreen() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	get_node("/root/SessionState").toggle_fullscreen()


func _menu_button(caption: String, region: Rect2, bounds: Rect2, tilt: float) -> Button:
	var button := Button.new()
	button.name = caption + "Button"
	button.position = bounds.position
	button.size = bounds.size
	button.pivot_offset = bounds.size * 0.5
	button.rotation_degrees = tilt
	ComicStyle.sticker_button(button, caption, ComicStyle.MENU_INK, region)
	var cursor := button.get_node("FocusArrow") as TextureRect
	cursor.offset_left = -66
	cursor.offset_right = 7
	cursor.offset_top = -27
	cursor.offset_bottom = 27
	button.focus_entered.connect(_lift_button.bind(button, 1.08))
	button.focus_exited.connect(_lift_button.bind(button, 1.0))
	add_child(button)
	return button


func _lift_button(button: Button, amount: float) -> void:
	button.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(button, "scale", Vector2.ONE * amount, 0.11)


func _add_background() -> void:
	var choices := SongStage.OPTIONS.slice(1)
	choices.erase(_last_stage)
	_last_stage = choices.pick_random()
	var cover := "res://assets/stages/menu_%s.png" % _last_stage
	var texture := load(cover) as Texture2D if ResourceLoader.exists(cover) else SongStage.load_texture(_last_stage)
	if texture != null:
		var background := TextureRect.new()
		background.name = "Background"
		background.position = Vector2.ZERO
		background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		background.stretch_mode = TextureRect.STRETCH_SCALE
		background.texture = texture
		add_child(background)
		background.size = VIEWPORT_SIZE
		background.set_anchors_preset(Control.PRESET_FULL_RECT)
		stage_motion = StageMotion.new()
		stage_motion.z_index = 0
		add_child(stage_motion)
		stage_motion.set_stage(_last_stage, true)
		return

	var fallback := ColorRect.new()
	fallback.name = "Background"
	fallback.color = Color(0.06, 0.07, 0.09)
	fallback.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fallback)


func _on_play_pressed() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	get_tree().change_scene_to_file("res://scenes/SongSelect.tscn")


func _on_options_pressed() -> void:
	MenuSfx.cue(self, MenuSfx.CONFIRM)
	get_node("/root/SessionState").options_from_song_select = false
	get_tree().change_scene_to_file("res://scenes/Options.tscn")


func _on_quit_pressed() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	MenuSfx.cue(self, MenuSfx.BACK)
	await get_tree().create_timer(MenuSfx.BACK.get_length()).timeout
	get_tree().quit()
