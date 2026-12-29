extends Control

const Style := preload("res://scripts/ui/comic_style.gd")
const MARKS := preload("res://assets/stages/impact_marks.webp")
const COLUMN := {"rooftop": 0, "parade": 1, "noir": 2}
const BREAK_SECONDS := 0.50
const STAMP_SECONDS := 0.74

var stage_id := "rooftop"
var accent := Style.BLUE
var count := 0
var milestone := 0
var stamp_left := 0.0
var break_left := 0.0
var kick := 0.0

func update_combo(next: int) -> void:
	if next == 0 and count >= 5 and visible and break_left <= 0.0:
		break_left = BREAK_SECONDS
		stamp_left = 0.0
		kick = 0.0
	elif next >= 5:
		count = next
		break_left = 0.0
		kick = 1.0
		if next in [5, 10] or next % 20 == 0 or next % 50 == 0:
			milestone = next
			stamp_left = STAMP_SECONDS
		show()
	queue_redraw()

func advance(delta: float) -> void:
	if not animating():
		return
	if break_left > 0.0:
		break_left = maxf(0.0, break_left - delta)
		if break_left <= 0.0:
			reset()
			return
	kick = move_toward(kick, 0.0, delta * 7.5)
	stamp_left = maxf(0.0, stamp_left - delta)
	queue_redraw()

func animating() -> bool:
	return kick > 0.0 or stamp_left > 0.0 or break_left > 0.0

func reset() -> void:
	count = 0
	milestone = 0
	kick = 0.0
	stamp_left = 0.0
	break_left = 0.0
	hide()

func _draw() -> void:
	var broken := break_left > 0.0
	var ink := Style.INK
	var paper := Color("#b7b2aa") if broken else Style.PAPER
	var color := Color("#8f8990") if broken else accent
	if not broken and count >= 50:
		paper = Style.GOLD if count >= 100 else Color("#76f4ff")
		color = Color("#ff704c") if count >= 200 else (Style.PINK if count >= 150 else paper)
	var fade := smoothstep(0.0, 0.24, break_left) if broken else 1.0
	var stamp := stamp_left / STAMP_SECONDS
	var strong := milestone > 0 and (milestone % 40 == 0 or milestone % 50 == 0)
	var unfold := 0.30 + 0.70 * smoothstep(0.0, 0.12, 1.0 - stamp)
	var wing := (32.0 if strong else 12.0) * unfold * smoothstep(0.0, 0.25, stamp)
	var left := 62.0 - wing
	var right := 278.0 + wing
	var plate := Rect2(left - 20, 1, right - left + 40, 82)
	draw_texture_rect_region(Style.BEAT_INK, plate.grow(2), Style.TAPE, Color(color, fade))
	draw_texture_rect_region(Style.BEAT_INK, plate, Style.TAPE, Color(ink, fade))
	var font: Font = Style.LETTERING
	var num_size := 61 + roundi(7 * kick)
	var digits := str(count)
	var num_width := font.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size).x
	if num_width > 94.0:
		num_size = floori(num_size * 94.0 / num_width)
		num_width = font.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size).x
	draw_string(font, Vector2(174 - num_width, 64), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, num_size, Color(paper, fade))
	draw_string(font, Vector2(184, 57), "COMBO", HORIZONTAL_ALIGNMENT_LEFT, -1, 31, Color(color, fade))
	# The first four fifties each leave a gold star until the streak breaks.
	if not broken:
		var stars := mini(4, count / 50)
		for i in stars:
			var center := Vector2(153 + 18 * i - (stars - 1) * 9, 76)
			var star := PackedVector2Array()
			for tip in 10:
				star.append(center + Vector2.UP.rotated(tip * PI / 5.0) * (8 if tip % 2 == 0 else 4))
			draw_colored_polygon(star, Style.GOLD)
			draw_polyline(star + PackedVector2Array([star[0]]), ink, 1.5, true)
	if broken:
		draw_line(Vector2(145, 16), Vector2(133, 37), Color(paper, fade), 2.5, true)
		draw_line(Vector2(133, 37), Vector2(141, 38), Color(paper, fade), 2.5, true)
		draw_line(Vector2(141, 38), Vector2(123, 69), Color(paper, fade), 2.5, true)
	elif stamp > 0.0 and milestone >= 10:
		var alpha := smoothstep(0.0, 0.23, stamp)
		var extent := (70.0 if strong else (42.0 if milestone == 10 else 53.0)) + 11.0 * pow(stamp, 6)
		var badge := Vector2(maxf(left - 13.0, extent * 0.5), 42.0)
		var cell := Vector2(MARKS.get_width() / 3.0, MARKS.get_height())
		var bounds := cell * (extent / maxf(cell.x, cell.y))
		draw_texture_rect_region(MARKS, Rect2(badge - bounds * 0.5, bounds), Rect2(Vector2(COLUMN[stage_id] * cell.x, 0), cell), Color(1, 1, 1, alpha))
		_draw_fanfare(Vector2(right - 3, 41), strong, 1.0 - stamp, alpha)

func _draw_fanfare(at: Vector2, strong: bool, travel: float, alpha: float) -> void:
	var rays := 5 if strong else 3
	var color := Color(accent, alpha)
	for i in range(rays):
		var dir := Vector2.from_angle(lerpf(-0.45, 0.45, float(i) / (rays - 1)))
		var side := dir.orthogonal()
		var base := at + dir * (4.0 + travel * 11.0)
		var tip := base + dir * ((34.0 if strong else 18.0) * (0.8 + 0.2 * (i % 2)) + travel * 8)
		match stage_id:
			"rooftop":
				var mid := base.lerp(tip, 0.5)
				draw_polyline(PackedVector2Array([base, mid + side * 3.0, mid - side * 3.0, tip]), color, 2.8, true)
			"parade":
				var tilt := side.rotated(travel + i)
				draw_colored_polygon(PackedVector2Array([tip, tip + tilt * 6.0, tip + tilt * 6.0 + dir * 8.0, tip + dir * 8.0]), Color(Style.PAPER, alpha) if i % 2 else color)
			"noir":
				draw_colored_polygon(PackedVector2Array([base - side * 1.8, tip, base + side * 1.8]), color)
