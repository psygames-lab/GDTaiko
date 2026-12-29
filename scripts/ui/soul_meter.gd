extends Control
class_name SoulMeter

const GAIN_SECONDS := 0.20
const LOSS_SECONDS := 0.34
const INK := Color("#201b22")
const GOLD := Color("#ffc64c")

var accent := Color("#ff9f1c"):
	set(tint):
		accent = tint
		queue_redraw()
var clear_threshold: float = preload("res://scripts/gameplay/soul_gauge.gd").CLEAR_THRESHOLD:
	set(percent):
		clear_threshold = clampf(percent, 0.0, 100.0)
		queue_redraw()

var value := 0.0
var trail_value := 0.0
var gain_pulse := 0.0
var _loss_left := 0.0
var _loss_start := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(gain_pulse > 0.0 or _loss_left > 0.0)


func set_value(percent: float) -> void:
	var next := clampf(percent, 0.0, 100.0)
	if value == next:
		return
	if next > value:
		gain_pulse = 1.0
		if next >= trail_value:
			_loss_left = 0.0
			trail_value = next
		else:
			_loss_start = trail_value
			_loss_left = LOSS_SECONDS
	else:
		gain_pulse = 0.0
		_loss_left = LOSS_SECONDS
		_loss_start = maxf(value, trail_value)
		trail_value = _loss_start
	value = next
	set_process(true)
	queue_redraw()


func reset_meter() -> void:
	value = 0.0
	trail_value = 0.0
	gain_pulse = 0.0
	_loss_left = 0.0
	set_process(false)
	queue_redraw()


func _process(delta: float) -> void:
	gain_pulse = move_toward(gain_pulse, 0.0, delta / GAIN_SECONDS)
	if _loss_left > 0.0:
		_loss_left = maxf(0.0, _loss_left - delta)
		trail_value = lerpf(value, _loss_start, smoothstep(0.0, 1.0, _loss_left / LOSS_SECONDS))
	set_process(gain_pulse > 0.0 or _loss_left > 0.0)
	queue_redraw()


func gate_position() -> float:
	return 5.0 + (size.x - 10.0) * clear_threshold / 100.0


func _ink_shape(rect: Rect2) -> PackedVector2Array:
	var cut := minf(rect.size.y * 0.69, rect.size.x * 0.22)
	var w := rect.size.x
	var h := rect.size.y
	var shape := PackedVector2Array([
		Vector2(cut, 0), Vector2(w - cut * 0.28, 0),
		Vector2(w - cut * 0.46, h * 0.21), Vector2(w, h * 0.15),
		Vector2(w - cut * 0.89, h * 0.77), Vector2(w - cut, h),
		Vector2(cut * 0.12, h), Vector2(cut * 0.32, h * 0.76),
		Vector2(0, h * 0.84), Vector2(cut * 0.23, h * 0.47),
	])
	for index in shape.size():
		shape[index] += rect.position
	return shape


func _draw_track_band(track: PackedVector2Array, rect: Rect2, color: Color) -> void:
	var band := PackedVector2Array([
		rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y),
	])
	for section in Geometry2D.intersect_polygons(track, band):
		draw_colored_polygon(section, color)


func _draw_track_line(track: PackedVector2Array, start: Vector2, end: Vector2, color: Color, weight: float) -> void:
	# Only the two cut ends need clipping.
	if minf(start.x, end.x) >= track[0].x and maxf(start.x, end.x) <= track[5].x:
		draw_line(start, end, color, weight, true)
	else:
		for section in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([start, end]), track):
			draw_polyline(section, color, weight, true)


func _draw() -> void:
	var width := size.x - 10.0
	var height := size.y - 8.0
	if width < 8.0 or height < 4.0:
		return
	var left := 5.0
	var top := 4.0
	var bottom := top + height
	var head := left + width * value / 100.0
	var trail := left + width * trail_value / 100.0
	var gate := gate_position()
	var cleared := value >= clear_threshold
	var highlight := accent.lerp(Color.WHITE, 0.78)
	var frame := accent.lerp(GOLD, 0.64) if cleared else accent.darkened(0.18)
	var track := _ink_shape(Rect2(left, top, width, height))
	draw_colored_polygon(_ink_shape(Rect2(Vector2(0, 1), size - Vector2(0, 1))), INK)
	var rim := _ink_shape(Rect2(Vector2(1, 0), size - Vector2(2, 3)))
	draw_colored_polygon(rim, INK.lerp(accent, 0.22))
	draw_polyline(PackedVector2Array([rim[9], rim[0], rim[1], rim[2], rim[3]]), frame, 1.7, true)
	draw_polyline(PackedVector2Array([rim[3], rim[4], rim[5], rim[6]]), frame.darkened(0.35), 1.7, true)
	draw_colored_polygon(track, INK)
	if trail > head:
		_draw_track_band(track, Rect2(head, top, trail - head, height), INK.lerp(accent, 0.46))
	if head > left:
		_draw_track_band(track, Rect2(left, top, head - left, height), accent)
		_draw_track_band(track, Rect2(left, bottom - height * 0.28, head - left, height * 0.28), Color(INK, 0.23))
		_draw_track_line(track, Vector2(left, top + 1.5), Vector2(head, top + 1.5), highlight, 1.4)
	var slant := minf(6.0, width / 52.0)
	for index in range(1, 25):
		var x := left + width * index / 25.0
		var stripe := Color(INK, 0.73) if x < maxf(head, trail) else INK.lerp(accent, 0.4)
		_draw_track_line(track, Vector2(x + slant, top), Vector2(x - slant, bottom), stripe, 2.0)
	if gain_pulse > 0.0 and head > left:
		var wave := maxf(left, head - gain_pulse * minf(36.0, head - left))
		_draw_track_line(track, Vector2(wave, top), Vector2(maxf(left, wave - 5), bottom), Color(highlight, gain_pulse * 0.85), 3.0)
		_draw_track_line(track, Vector2(head, top), Vector2(head, bottom), Color(highlight, gain_pulse), 2.5)
	# The clear gate stays visible even when the fill passes under it.
	var marker := GOLD.lightened(0.48) if cleared else GOLD
	draw_line(Vector2(gate, top), Vector2(gate, bottom), INK, 4.0)
	draw_line(Vector2(gate, top), Vector2(gate, bottom), marker, 1.7)
	draw_colored_polygon(PackedVector2Array([Vector2(gate - 5, 0), Vector2(gate + 5, 0), Vector2(gate + 1, top + 6)]), marker)
