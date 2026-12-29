extends CanvasLayer
class_name TaikoHud

const ComicStyle := preload("res://scripts/ui/comic_style.gd")
const Scoring := preload("res://scripts/gameplay/scoring.gd")
const ComboPlate := preload("res://scripts/ui/combo_plate.gd")
const SoulMeter := preload("res://scripts/ui/soul_meter.gd")
const GOLD := Color("#ffc65b")
const CREAM := Color("#fff4d2")
const INK := Color("#241c27")
const STAGE_ACCENTS := {
	"rooftop": Color("#57e3ff"),
	"parade": Color("#ffb333"),
	"noir": Color("#e8dfcb"),
}

# Reuse one judgment label so dense notes stay readable.
class HitPopup extends Label:
	var art := ComicStyle.sticker(ComicStyle.BEAT_INK, ComicStyle.GRADES.Perfect, Rect2(48, 0, 128, 56))
	var home := Vector2.ZERO
	var elapsed := 0.0
	var lifetime := 0.4
	var lift := 24.0
	var punch := 0.22
	var tilt := -0.07
	var flare := false
	var ink := Color.WHITE
	var glyph_width := 0.0

	func strike(word: String, tint: Color, seconds: float, rise: float, kick: float, angle: float, sparks: bool) -> void:
		text = word
		# Keep the text for accessibility, diagnostics and live roll counts.
		art.visible = ComicStyle.GRADES.has(word)
		self_modulate.a = 0.0 if art.visible else 1.0
		if art.visible:
			(art.texture as AtlasTexture).region = ComicStyle.GRADES[word]
			art.size.x = 144.0 if sparks else 110.0
			art.position.x = (size.x - art.size.x) * 0.5
		ink = tint
		lifetime = seconds
		lift = rise
		punch = kick
		tilt = angle
		flare = sparks
		var font := get_theme_font("font")
		glyph_width = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size")).x
		add_theme_color_override("font_color", ink)
		elapsed = 0.0
		show()
		advance(0.0)

	func advance(delta: float) -> void:
		if not visible:
			return
		elapsed += delta
		var t := minf(elapsed / lifetime, 1.0)
		if t >= 1.0:
			hide()
			return
		var settle := pow(1.0 - minf(elapsed / 0.14, 1.0), 2.0)
		position = home + Vector2(5.0 * t, -lift * (1.0 - pow(1.0 - t, 2.0)))
		scale = Vector2.ONE * (1.0 + punch * settle)
		rotation = tilt * (0.35 + 0.65 * settle)
		modulate.a = 1.0 - smoothstep(0.55, 1.0, t)
		queue_redraw()

	func _draw() -> void:
		if not flare or elapsed > 0.20:
			return
		var t := elapsed / 0.20
		var c := Color(ink, 1.0 - t)
		for side: float in [-1.0, 1.0]:
			var p := size * 0.5 + Vector2(side * (glyph_width * 0.5 + 8.0 + 15.0 * t), -4)
			draw_line(p, p + Vector2(side * 10, -5), c, 2.5, true)
			draw_line(p + Vector2(0, 8), p + Vector2(side * 6, 10), c, 1.5, true)

var score_label: Label
var score_caption: Label
var gauge_underline: TextureRect
var gauge_label: Label
var clear_label: Label
var combo_plate: ComboPlate
var judgment_label: HitPopup
var timing_label: Label
var _timing_tag := ComicStyle.strip(ComicStyle.TAPE)
var controls_legend: HBoxContainer
var start_button: Button
var _don_hint: TextureRect
var _ka_hint: TextureRect
var status_label: Label
var difficulty_label: Label
var gogo_label: Label
var top_band: TextureRect
var bottom_band: TextureRect
var meter: SoulMeter
var show_timing := false
var _last_combo := 0
var _last_score := 0
var _score_kick := 0.0

func build(don_texture: Texture2D = null, ka_texture: Texture2D = null) -> void:
	if score_label != null:
		return
	gauge_underline = _band("GaugeUnderline", Rect2(216, 7, 856, 92), GOLD)
	top_band = _band("TopBand", Rect2(211, 2, 856, 92), Color("#211d24"))
	bottom_band = _band("BottomBand", Rect2(224, 84, 832, 147), Color("#15131bea"))
	bottom_band.flip_h = true

	meter = SoulMeter.new()
	meter.name = "SoulMeter"
	meter.position = Vector2(376, 40)
	meter.size = Vector2(448, 32)
	meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(meter)

	var gauge_caption := _label("GAUGE", Vector2(300, 20), 17, Vector2(76, 20))
	gauge_caption.add_theme_color_override("font_color", CREAM)
	gauge_label = _label("0%", Vector2(298, 38), 33, Vector2(78, 38))
	var gate_x := meter.position.x + meter.gate_position()
	clear_label = _label("", Vector2(gate_x - 56, 20), 17, Vector2(112, 20))
	clear_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	update_gauge(0.0)
	score_caption = _label("SCORE", Vector2(834, 20), 17, Vector2(146, 20))
	score_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label = _label("0", Vector2(834, 38), 33, Vector2(146, 38))
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	score_label.pivot_offset = Vector2(146, 20)
	score_label.add_theme_color_override("font_color", CREAM)

	judgment_label = _popup(Vector2(148, 158), Vector2(224, 56), 38, ComicStyle.display_font())
	judgment_label.add_child(judgment_label.art)
	timing_label = Label.new()
	timing_label.position = Vector2(70, -33)
	timing_label.size = Vector2(84, 32)
	timing_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	timing_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	timing_label.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	timing_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timing_label.add_theme_font_override("font", ComicStyle.display_font())
	timing_label.add_theme_font_size_override("font_size", 20)
	timing_label.add_theme_color_override("font_color", INK)
	timing_label.add_theme_stylebox_override("normal", _timing_tag)
	timing_label.hide()
	judgment_label.add_child(timing_label)
	combo_plate = ComboPlate.new()
	combo_plate.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	combo_plate.name = "ComboPlate"
	combo_plate.position = Vector2(90, 360)
	combo_plate.size = Vector2(380, 88)
	combo_plate.clip_contents = true
	combo_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(combo_plate)
	combo_plate.reset()
	gogo_label = _label("", Vector2(380, 19), 18, Vector2(77, 21))
	gogo_label.add_theme_color_override("font_color", GOLD)
	controls_legend = HBoxContainer.new()
	controls_legend.position = Vector2(302, 146)
	controls_legend.size = Vector2(674, 53)
	controls_legend.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_legend.add_theme_constant_override("separation", 8)
	add_child(controls_legend)
	_don_hint = _add_control_hint("Don", "taiko_don")
	_ka_hint = _add_control_hint("Ka", "taiko_ka")
	start_button = Button.new()
	start_button.custom_minimum_size.x = 212
	start_button.focus_mode = Control.FOCUS_NONE
	ComicStyle.sticker_button(start_button, "Start", ComicStyle.STAGE_INK, ComicStyle.START)
	for state in ["normal", "hover", "pressed"]:
		var style := start_button.get_theme_stylebox(state) as StyleBoxTexture
		style.expand_margin_right -= 102
	controls_legend.add_child(start_button)
	var space := _keycap("taiko_start", ComicStyle.TAPE, 94)
	space.position = Vector2(118, 2)
	start_button.add_child(space)
	set_note_textures(don_texture, ka_texture)
	status_label = _label("Ready", Vector2(302, 108), 29, Vector2(454, 35))
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status_label.add_theme_color_override("font_color", GOLD)
	difficulty_label = _label("", Vector2(770, 111), 22, Vector2(202, 30))
	difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	difficulty_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	difficulty_label.add_theme_color_override("font_color", CREAM)
	set_process(false)

func _add_control_hint(caption: String, action: String) -> TextureRect:
	var glyph := TextureRect.new()
	glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glyph.custom_minimum_size = Vector2(40, 40)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	controls_legend.add_child(glyph)
	var label := Label.new()
	label.text = caption
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", ComicStyle.display_font())
	label.add_theme_font_size_override("font_size", 27)
	label.add_theme_color_override("font_color", CREAM)
	controls_legend.add_child(label)
	controls_legend.add_child(_keycap(action, ComicStyle.DON_KEY if action == "taiko_don" else ComicStyle.KA_KEY, 57))
	controls_legend.add_spacer(false)
	return glyph

func _keycap(action: String, region: Rect2, width: int) -> Label:
	var key := Label.new()
	key.name = action
	key.text = _key_hint(action)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	key.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	key.custom_minimum_size = Vector2(width, 48)
	key.add_theme_font_override("font", ComicStyle.display_font())
	key.add_theme_font_size_override("font_size", 28 if key.text.length() == 1 else 20)
	key.add_theme_color_override("font_color", INK)
	var cap := ComicStyle.strip(region)
	cap.content_margin_left = 12
	cap.content_margin_right = 12
	cap.content_margin_bottom = 6 if region != ComicStyle.TAPE else 0
	key.add_theme_stylebox_override("normal", cap)
	return key

func set_note_textures(don: Texture2D, ka: Texture2D) -> void:
	_don_hint.texture = don
	_don_hint.visible = don != null
	_ka_hint.texture = ka
	_ka_hint.visible = ka != null

func _key_hint(action: String) -> String:
	var names := PackedStringArray()
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
			names.append(OS.get_keycode_string(key))
	return "/".join(names) if not names.is_empty() else "—"

func update_score(score: int, combo: int) -> void:
	if score != _last_score:
		_score_kick = 1.0 if score > _last_score else 0.0
		score_label.text = str(score)
		score_label.scale = Vector2.ONE * (1.0 + 0.08 * _score_kick)
		_last_score = score
		set_process(true)
	if combo == _last_combo:
		return
	_last_combo = combo
	score_caption.text = "SCORE  ×%.2f" % Scoring.combo_multiplier(combo) if combo > 0 else "SCORE"
	combo_plate.update_combo(combo)
	set_process(true)

func show_roll_count(hits: int) -> void:
	timing_label.hide()
	judgment_label.strike("ROLL ×%d" % hits, GOLD, 0.42, 7.0, 0.10, -0.04, false)
	set_process(true)

func show_judgment(judgment: String, timing_error_ms: float = 0.0) -> void:
	timing_label.hide()
	if judgment.is_empty():
		judgment_label.hide()
		return
	var word := judgment.capitalize()
	var tint := Color("#a4edeb")
	var rise := 22.0
	var kick := 0.18
	var perfect := judgment.to_lower() == "perfect"
	if perfect:
		tint = GOLD
		rise = 28.0
		kick = 0.32
	elif judgment.to_lower() in ["bad", "miss"]:
		tint = Color("#e1a5ad")
		rise = -9.0
		kick = 0.05
	if show_timing and judgment.to_lower() != "miss":
		word += "  %+.0f ms" % timing_error_ms
	elif judgment.to_lower() in ["good", "bad"] and timing_error_ms != 0.0:
		var early := timing_error_ms < 0.0
		timing_label.text = "EARLY" if early else "LATE"
		_timing_tag.modulate_color = ComicStyle.BLUE if early else ComicStyle.GOLD
		timing_label.show()
	judgment_label.strike(word, tint, 0.38, rise, kick, -0.06, perfect)
	set_process(true)

func _process(delta: float) -> void:
	combo_plate.advance(delta)
	judgment_label.advance(delta)
	_score_kick = move_toward(_score_kick, 0.0, delta * 7.0)
	score_label.scale = Vector2.ONE * (1.0 + 0.08 * _score_kick)
	set_process(combo_plate.animating() or judgment_label.visible or _score_kick > 0.0)

func update_gauge(value: float) -> void:
	meter.set_value(value)
	gauge_label.text = "%d%%" % floori(meter.value)
	var cleared := meter.value >= meter.clear_threshold
	clear_label.text = "CLEARED!" if cleared else "CLEAR %d%%" % meter.clear_threshold
	clear_label.add_theme_color_override("font_color", GOLD if cleared else CREAM)

func reset_feedback() -> void:
	_last_combo = 0
	_last_score = 0
	_score_kick = 0.0
	combo_plate.reset()
	judgment_label.hide()
	timing_label.hide()
	score_caption.text = "SCORE"
	score_label.text = "0"
	score_label.scale = Vector2.ONE
	meter.reset_meter()
	update_gauge(0.0)
	set_process(false)

func apply_theme(theme: Variant, stage_id: String) -> void:
	var accent: Color = STAGE_ACCENTS[stage_id]
	combo_plate.stage_id = stage_id
	combo_plate.accent = accent
	top_band.self_modulate = theme.hud_top_band_color if theme.custom_hud_band else Color("#111019").lerp(accent, 0.06)
	bottom_band.self_modulate = Color(theme.hud_top_band_color, 0.96)
	gauge_underline.self_modulate = accent
	gauge_label.add_theme_color_override("font_color", accent)
	score_caption.add_theme_color_override("font_color", accent)
	score_label.add_theme_color_override("font_color", accent.lerp(Color.WHITE, 0.76))
	meter.accent = theme.gauge_fill_color if theme.custom_gauge_fill else accent

func set_status(state: String, title := "", difficulty := "") -> void:
	process_mode = Node.PROCESS_MODE_DISABLED if state == "Paused" else Node.PROCESS_MODE_INHERIT
	status_label.text = title if state == "Ready" else state
	difficulty_label.text = difficulty
	var show_help := state != "Playing" and state != "Paused"
	bottom_band.visible = show_help
	controls_legend.visible = state == "Ready"
	difficulty_label.visible = controls_legend.visible
	status_label.visible = show_help

func set_gogo(active: bool) -> void:
	gogo_label.text = "GOGO" if active else ""

func _popup(at: Vector2, extent: Vector2, font_size: int, font: Font) -> HitPopup:
	var popup := HitPopup.new()
	popup.home = at
	popup.position = at
	popup.size = extent
	popup.pivot_offset = extent * 0.5
	popup.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	popup.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_theme_font_override("font", font)
	popup.add_theme_font_size_override("font_size", font_size)
	popup.add_theme_color_override("font_outline_color", INK)
	popup.add_theme_constant_override("outline_size", 8)
	popup.add_theme_color_override("font_shadow_color", Color("#752e26"))
	popup.add_theme_constant_override("shadow_offset_y", 4)
	add_child(popup)
	popup.hide()
	return popup

func _band(node_name: String, bounds: Rect2, tint: Color) -> TextureRect:
	var band := ComicStyle.sticker(ComicStyle.BEAT_INK, ComicStyle.TAPE, bounds)
	band.name = node_name
	band.self_modulate = tint
	add_child(band)
	return band

func _label(word: String, at: Vector2, font_size: int, extent: Vector2) -> Label:
	var label := Label.new()
	label.text = word
	label.position = at
	label.size = extent
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", ComicStyle.display_font())
	label.add_theme_font_size_override("font_size", font_size)
	add_child(label)
	return label
