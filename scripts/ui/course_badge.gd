extends Button

const Style := preload("res://scripts/ui/comic_style.gd")
const TIERS := ["easy", "normal", "hard", "oni", "edit", "tower", "dan"]
const STICKER_REGIONS := [
	Rect2(14, 1020, 290, 227),
	Rect2(315, 994, 299, 256),
	Rect2(628, 982, 283, 268),
	Rect2(947, 975, 285, 278),
]
const SHORT_TITLES := ["EDIT", "TWR", "DAN"]

@export_storage var tier := -1
@export_storage var level := 0
@export_storage var short_title := ""


static func _tier_index(course: String) -> int:
	var key := course.strip_edges().to_lower()
	if key.is_valid_int() and int(key) >= 0 and int(key) < TIERS.size():
		return int(key)
	return TIERS.find(key)


static func description(course: String, chart_level: int) -> String:
	var index := _tier_index(course)
	var title: String = TIERS[index].capitalize() if index >= 0 else course
	return "%s · Level %d" % [title, chart_level] if chart_level >= 0 else title


func set_course(course: String, chart_level: int) -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	tier = _tier_index(course)
	level = chart_level
	short_title = ""
	if tier >= STICKER_REGIONS.size():
		short_title = SHORT_TITLES[tier - STICKER_REGIONS.size()]
	elif tier < 0:
		short_title = course.strip_edges().left(5).to_upper()
		if short_title.is_empty():
			short_title = "?"
	tooltip_text = description(course, level)
	accessibility_name = tooltip_text
	custom_minimum_size = Vector2(70, 71)
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	toggle_mode = true
	flat = true


func _draw() -> void:
	var font := Style.display_font()
	var center_x := size.x * 0.5
	if tier >= 0 and tier < STICKER_REGIONS.size():
		var source: Rect2 = STICKER_REGIONS[tier]
		var height := 47.0 if button_pressed else 43.0
		var extent := source.size * (height / source.size.y)
		var position := Vector2(center_x, 24.0) - extent * 0.5
		draw_texture_rect_region(Style.STAGE_INK, Rect2(position, extent), source)
	else:
		var title_x := center_x - font.get_string_size(short_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x * 0.5
		draw_string(font, Vector2(title_x, 32), short_title, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Style.INK)

	var chart_level := str(level) if level >= 0 else "?"
	var level_width := font.get_string_size(chart_level, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	var level_x := center_x - level_width * 0.5
	if button_pressed or is_hovered():
		var left := minf(level_x - 5.0, center_x - 20.0)
		var right := size.x - left
		var stroke := PackedVector2Array([
			Vector2(left, 49), Vector2(right - 5, 46), Vector2(right - 8, 51),
			Vector2(right, 50), Vector2(right - 4, 65), Vector2(left + 5, 69),
			Vector2(left + 8, 65), Vector2(left, 66),
		])
		draw_colored_polygon(stroke, Style.INK if button_pressed else Style.GOLD)
	draw_string(font, Vector2(level_x, 64), chart_level, HORIZONTAL_ALIGNMENT_LEFT, -1, 23, Style.GOLD if button_pressed else Style.INK)
