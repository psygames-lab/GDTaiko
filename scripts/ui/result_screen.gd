extends CanvasLayer
class_name ResultScreen

signal songs_requested
signal retry_requested

const ComicStyle := preload("res://scripts/ui/comic_style.gd")
const CourseBadge := preload("res://scripts/ui/course_badge.gd")
const ScoreStore := preload("res://scripts/storage/score_store.gd")
const SongJackets := preload("res://scripts/ui/song_jackets.gd")
const SongEntry := preload("res://scripts/song/song_entry.gd")
const SoulMeter := preload("res://scripts/ui/soul_meter.gd")
const SoulGauge := preload("res://scripts/gameplay/soul_gauge.gd")
const GRADES := ["perfects", "goods", "bads", "misses"]
const COLORS := [ComicStyle.GOLD, ComicStyle.BLUE, Color("#b9a2d8"), ComicStyle.PINK]

var title_label: Label
var difficulty_label: Label
var score_label: Label
var combo_label: Label
var combo_caption: Label
var gauge_label: Label
var gauge_caption: Label
var stamp: TextureRect
var _star_tip: TextureRect
var overlay: ColorRect
var panel: ColorRect
var jacket: TextureRect
var meter: SoulMeter
var breakdown: Control
var grade_labels: Array[Label] = []
var songs_button: Button
var retry_button: Button
var last_result: Dictionary = {}
var score_store := ScoreStore.new()


func build() -> void:
	if panel != null:
		return
	layer = 20
	overlay = ColorRect.new()
	overlay.color = Color(0.05, 0.04, 0.08, 0.78)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var frame := Panel.new()
	frame.add_theme_stylebox_override("panel", ComicStyle.box(ComicStyle.PAPER, ComicStyle.INK, 0))
	overlay.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	frame.offset_left = -437
	frame.offset_right = 437
	frame.offset_top = -263
	frame.offset_bottom = 263
	ComicStyle.ink_cut(frame, 12, 3)
	panel = ColorRect.new()
	panel.color = ComicStyle.INK
	frame.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 8
	panel.offset_right = -8
	panel.offset_top = 8
	panel.offset_bottom = -8
	ComicStyle.ink_cut(panel, 12, 0)

	title_label = _label("Result", Rect2(26, 6, 584, 57), 37)
	title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	difficulty_label = _label("", Rect2(620, 6, 208, 57), 24, ComicStyle.GOLD)
	difficulty_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	difficulty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var jacket_frame := ColorRect.new()
	jacket_frame.color = ComicStyle.PAPER
	jacket_frame.position = Vector2(26, 75)
	jacket_frame.size = Vector2(236, 236)
	ComicStyle.ink_cut(jacket_frame, 14, 0)
	panel.add_child(jacket_frame)
	jacket = TextureRect.new()
	jacket.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	jacket.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	jacket.position = Vector2(5, 5)
	jacket.size = Vector2(226, 226)
	ComicStyle.ink_cut(jacket, 14, 1)
	jacket_frame.add_child(jacket)

	stamp = ComicStyle.sticker(ComicStyle.STAGE_INK, ComicStyle.CLEAR, Rect2(631, 79, 204, 99))
	stamp.rotation_degrees = -3
	panel.add_child(stamp)
	# The star extends into the gap beside START on the sheet.
	_star_tip = ComicStyle.sticker(ComicStyle.STAGE_INK, Rect2(492, 647, 96, 43), Rect2(168, -13.5, 33.6, 13.8))
	stamp.add_child(_star_tip)
	_label("SCORE", Rect2(296, 68, 188, 33), 24, ComicStyle.GOLD)
	score_label = _label("0", Rect2(291, 92, 369, 84), 76)
	combo_caption = _label("MAX COMBO", Rect2(296, 191, 162, 29), 23, ComicStyle.BLUE)
	combo_label = _label("0", Rect2(296, 218, 150, 65), 49)
	gauge_caption = _label("", Rect2(482, 191, 208, 29), 23, ComicStyle.BLUE)
	gauge_label = _label("", Rect2(625, 184, 199, 44), 35)
	gauge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	meter = SoulMeter.new()
	meter.position = Vector2(479, 240)
	meter.size = Vector2(349, 38)
	meter.accent = ComicStyle.BLUE
	panel.add_child(meter)

	breakdown = Control.new()
	breakdown.position = Vector2(26, 333)
	breakdown.size = Vector2(804, 16)
	breakdown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	breakdown.draw.connect(_draw_breakdown)
	panel.add_child(breakdown)
	for i in GRADES.size():
		var grade: String = ["Perfect", "Good", "Bad", "Miss"][i]
		var badge := ComicStyle.sticker(ComicStyle.BEAT_INK, ComicStyle.GRADES[grade], Rect2(26 + i * 201, 357, 110, 53))
		badge.accessibility_name = grade
		panel.add_child(badge)
		var count := _label("0", Rect2(137 + i * 201, 362, 70, 41), 30, COLORS[i])
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grade_labels.append(count)

	songs_button = _button("Song Select", Rect2(56, 424, 324, 66), true)
	retry_button = _button("Play Again", Rect2(472, 421, 316, 66), false)
	retry_button.rotation_degrees = 1.5
	songs_button.pressed.connect(func(): songs_requested.emit())
	retry_button.pressed.connect(func(): retry_requested.emit())
	songs_button.focus_neighbor_left = songs_button.get_path_to(retry_button)
	songs_button.focus_neighbor_right = songs_button.focus_neighbor_left
	retry_button.focus_neighbor_left = retry_button.get_path_to(songs_button)
	retry_button.focus_neighbor_right = retry_button.focus_neighbor_left
	songs_button.focus_next = songs_button.focus_neighbor_right
	songs_button.focus_previous = songs_button.focus_next
	retry_button.focus_next = retry_button.focus_neighbor_left
	retry_button.focus_previous = retry_button.focus_next
	hide_result()


func show_result(result: Dictionary, title := "", cover_path := "", threshold := SoulGauge.CLEAR_THRESHOLD, level := -1) -> void:
	build()
	last_result = result.duplicate()
	_save_best_result(result)
	var song := SongEntry.new()
	song.title = title
	song.cover_path = cover_path
	jacket.texture = SongJackets.texture_for(song)
	title_label.text = title.get_slice(" · ", 0) if not title.is_empty() else "Result"
	difficulty_label.text = CourseBadge.description(result.get("course", ""), level)
	score_label.text = str(int(result.get("score", 0)))
	var best := int(result.get("max_combo", 0))
	var full: bool = best > 0 and result.get("bads", -1) == 0 and result.get("misses", -1) == 0
	combo_caption.text = "FULL COMBO!" if full else "MAX COMBO"
	combo_caption.add_theme_color_override("font_color", ComicStyle.GOLD if full else ComicStyle.BLUE)
	combo_label.text = str(best)
	combo_label.add_theme_color_override("font_color", ComicStyle.GOLD if full else ComicStyle.PAPER)
	for i in GRADES.size():
		grade_labels[i].text = str(int(result.get(GRADES[i], 0)))
	breakdown.queue_redraw()
	var gauge := float(result.get("gauge", 0.0))
	meter.clear_threshold = threshold
	meter.set_value(gauge)
	gauge_caption.text = "GAUGE   /   CLEAR %d%%" % meter.clear_threshold
	# A near miss must not round up to the clear line.
	if gauge < meter.clear_threshold:
		gauge = minf(gauge, meter.clear_threshold - 0.1)
	gauge_label.text = "%.1f%%" % gauge
	var passed := bool(result.get("clear", false))
	stamp.accessibility_name = "Clear" if passed else "Failed"
	(stamp.texture as AtlasTexture).region = ComicStyle.CLEAR if passed else ComicStyle.FAILED
	_star_tip.visible = passed
	show()
	if is_inside_tree():
		songs_button.grab_focus()


func _draw_breakdown() -> void:
	var width := breakdown.size.x - 10.0
	breakdown.draw_set_transform_matrix(Transform2D(Vector2.RIGHT, Vector2(-10.0 / breakdown.size.y, 1), Vector2(10, 0)))
	var total := 0
	for grade in GRADES:
		total += int(last_result.get(grade, 0))
	if total == 0:
		breakdown.draw_rect(Rect2(0, 0, width, breakdown.size.y), Color("#504951"))
		return
	var start := 0.0
	for i in GRADES.size():
		var segment := width * int(last_result.get(GRADES[i], 0)) / total
		if segment > 0:
			breakdown.draw_rect(Rect2(start, 0, segment, breakdown.size.y), COLORS[i])
		start += segment


func apply_theme(theme: Variant) -> void:
	if panel != null:
		panel.color = theme.result_panel_color


func _save_best_result(result: Dictionary) -> void:
	var song_key := String(result.get("song_key", ""))
	var course := String(result.get("course", ""))
	if song_key != "" and course != "":
		score_store.save_result(song_key, course, result)


func hide_result() -> void:
	hide()


func _label(word: String, bounds: Rect2, font_size: int, tint := ComicStyle.PAPER) -> Label:
	var label := Label.new()
	label.text = word
	label.position = bounds.position
	label.size = bounds.size
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_override("font", ComicStyle.display_font())
	label.add_theme_color_override("font_color", tint)
	label.add_theme_font_size_override("font_size", font_size)
	panel.add_child(label)
	return label


func _button(word: String, bounds: Rect2, primary: bool) -> Button:
	var button := Button.new()
	button.text = word
	button.position = bounds.position
	button.size = bounds.size
	button.add_theme_font_size_override("font_size", 28)
	ComicStyle.button(button, primary)
	panel.add_child(button)
	return button
