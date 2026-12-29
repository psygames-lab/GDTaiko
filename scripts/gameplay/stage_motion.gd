extends Node2D

const Style := preload("res://scripts/ui/comic_style.gd")
const WINGS := preload("res://assets/stages/perfect_wings.png")
const COMBO := preload("res://assets/sfx/stage_combo.wav")
const MAJOR := preload("res://assets/sfx/stage_major.wav")
const RUSH := preload("res://assets/sfx/stage_rush.wav")
const CROWD := preload("res://assets/sfx/stage_crowd.wav")
const FLARE := preload("res://assets/sfx/stage_flare.wav")
const MILESTONES := {
	50: preload("res://assets/sfx/combo_50.wav"),
	100: preload("res://assets/sfx/combo_100.wav"),
	150: preload("res://assets/sfx/combo_150.wav"),
	200: preload("res://assets/sfx/combo_200.wav"),
}
const RUSH_THRESHOLD := 0.82
const SWEEP_COOLDOWN := 2.8
const LIGHTS := preload("res://scripts/gameplay/stage_lights.gdshader")
const PAPER := [Color("#c6462c"), Color("#ffdb85"), Color("#236676"), Color("#ffedcb")]

var stage_id := ""
var elapsed := 0.0
var energy := 0.0
var cleared := false
var burst := 0.0
var perfect_run := 0
var stamp := 0
var combo_stamp := 0
var _tier := 0
var roll_heat := 0.0
var cue := AudioStreamPlayer.new()
var _next_sweep := 0.0
var _next_combo := 0.0
var _age := 0.0
var _encore := 0.0
var _encore_time := 0.0
var _menu := false
var _lights := ShaderMaterial.new()


func _init() -> void:
	z_index = -90
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cue.bus = &"SFX"
	add_child(cue)
	_lights.shader = LIGHTS
	var wash := ColorRect.new()
	wash.size = Vector2(1280, 720)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wash.material = _lights
	wash.show_behind_parent = true
	add_child(wash)


func set_stage(id: String, menu := false) -> void:
	_menu = menu
	_lights.set_shader_parameter("menu", menu)
	stage_id = id
	_lights.set_shader_parameter("scene", ["rooftop", "parade", "noir"].find(id))
	elapsed = 0.0
	reset_performance()


func reset_performance() -> void:
	cue.stop()
	_next_sweep = 0.0
	_next_combo = 0.0
	perfect_run = 0
	stamp = 0
	combo_stamp = 0
	roll_heat = 0.0
	energy = 0.0
	_age = 0.0
	burst = 0.0
	cleared = false
	_encore = 0.0
	_encore_time = 0.0
	advance(0.0, false)


# Unjudged taps charge the lights without advancing or breaking precision.
func react(combo: int, clear: bool, judgment: String, taps := 0) -> void:
	var mark := 0
	var rush := false
	if taps > 0:
		var previous := roll_heat
		roll_heat = minf(1.0, roll_heat + 0.24)
		rush = previous < RUSH_THRESHOLD and roll_heat >= RUSH_THRESHOLD
	else:
		perfect_run = perfect_run + 1 if judgment == "perfect" else 0
		if perfect_run in [8, 16] or (perfect_run > 0 and perfect_run % 32 == 0):
			mark = perfect_run

	# Resolve the whole stroke before playing anything. Clear lighting always latches.
	var first_clear := clear and not cleared
	cleared = cleared or clear
	var strength := 0.0
	var sound: AudioStream
	# Every 50 takes the stage even when the previous stroke earned wings.
	var milestone := combo > 0 and combo % 50 == 0
	if milestone:
		combo_stamp = combo
		_tier = combo if combo <= 200 else (200 if combo % 100 == 0 else 150)
		strength = 1.1 + _tier * 0.003
		sound = MILESTONES[_tier]
	elif combo_stamp > 0:
		if judgment in ["bad", "miss"]:
			combo_stamp = 0
			burst = 0.0
		return
	elif mark >= 32:
		strength = 1.35
		sound = FLARE
	elif first_clear:
		strength = 1.25
		sound = CROWD
	elif combo > 0 and combo % 40 == 0:
		strength = 1.1
		sound = MAJOR
	elif combo == 10 or (combo > 0 and combo % 20 == 0):
		strength = 0.62 if combo == 10 else 0.8
		sound = COMBO
	elif mark == 16:
		strength = 0.86
		sound = RUSH
	elif rush:
		strength = 1.0
		sound = RUSH
	elif judgment == "pop" or taps == 10 or (taps > 0 and taps % 20 == 0):
		strength = 0.95 if taps >= 10 else 0.68
		if judgment == "pop" and taps >= 5:
			sound = RUSH
	elif combo == 5 or taps == 5:
		strength = 0.47
	elif mark == 0:
		return

	# Only a long combo can replace the wings during their reveal.
	var protected := _age < 0.85 and burst >= 0.68
	if milestone or (stamp < 32 and (not protected or strength > burst)):
		stamp = 0 if milestone else mark
		burst = strength
		_age = 0.0

	# A silent flash must not swallow the combo cue. Give longer sounds room to finish.
	if sound == null or (sound == RUSH and elapsed < _next_sweep):
		return
	var combo_cue := sound == COMBO or sound == MAJOR
	if combo_cue and elapsed < _next_combo:
		return
	cue.stream = sound
	cue.volume_db = -5.0 if sound == FLARE else -10.0
	if milestone:
		cue.volume_db = -6.0 if _tier % 100 == 0 else -4.0
	cue.play()
	_next_combo = elapsed + maxf(0.65 if sound == RUSH else 1.0, sound.get_length())
	_next_sweep = maxf(_next_sweep, elapsed + (0.85 if combo_cue else SWEEP_COOLDOWN))


func advance(delta: float, gogo: bool) -> void:
	elapsed += delta
	_age += delta
	if _age >= 1.8 or (combo_stamp > 0 and _age >= _combo_duration()):
		burst = 0.0
		stamp = 0
		combo_stamp = 0
	roll_heat = move_toward(roll_heat, 0.0, delta * 1.2)
	_lights.set_shader_parameter("roll_heat", roll_heat)
	if cleared:
		_encore_time += delta
		_encore = minf(1.0, _encore_time * 1.4)
	var pulse := burst * smoothstep(0.0, 0.12, _age) * (1.0 - smoothstep(0.18, 1.4, _age))
	_lights.set_shader_parameter("pulse", pulse)
	_lights.set_shader_parameter("encore", _encore)
	energy = move_toward(energy, 1.0 if gogo else 0.0, delta * 1.6)
	_lights.set_shader_parameter("elapsed", elapsed)
	_lights.set_shader_parameter("energy", energy)
	queue_redraw()


func _draw() -> void:
	match stage_id:
		"rooftop":
			_firework(Vector2(717, 68) if _menu else Vector2(546, 127), fmod(elapsed + 0.55, 5.3), Color("#ffce80"))
			_firework(Vector2(1080, 51), fmod(elapsed + 2.9, 5.3), Color("#84edff"), 0.63)
			if burst > 0.0:
				_firework(Vector2(609, 124), _age, Color("#ffb4cc"), 0.35 + burst * 0.52)
				if burst >= 0.75 and _age > 0.12:
					_firework(Vector2(919, 99), _age - 0.12, Color("#ffe28d"), 0.55)
			if cleared:
				# Stagger the finale across the skyline, leaving the lane clear.
				_firework(Vector2(785, 143), fmod(_encore_time - 0.7, 3.9), Color("#ffe783"), 1.06)
				_firework(Vector2(641, 153), fmod(_encore_time - 2.0, 3.9), Color("#ff96bd"), 0.91)
				_firework(Vector2(928, 129), fmod(_encore_time - 3.3, 3.9), Color("#69ffeb"), 0.79)
			for i in 7:
				_wave_light(i)
		"parade":
			_draw_parade()
		"noir":
			_draw_noir()
	if combo_stamp > 0:
		_draw_combo()
	elif stamp > 0:
		_draw_precision()
	elif perfect_run % 32 >= 24:
		# Draw the two tips together over the last eight accurate notes.
		var steps := perfect_run % 32 - 24
		for direction: int in [-1, 1]:
			for i in 1 + (steps >> 1):
				var distance := 223 - steps * 14 + i * 20
				var at := Vector2(650 + direction * distance, 155 + sin(elapsed * 3.2 + i) * 5 - 6 * i)
				var height := (10.0 - 1.9 * i) * (0.87 + 0.13 * sin(elapsed * 5.0))
				_glint(at, Vector2.UP.rotated(direction * 0.26) * height, Color("#ffdf78", 0.90 - 0.13 * i))


func _glint(point: Vector2, up: Vector2, tint: Color) -> void:
	var side := up.orthogonal() * 0.63
	var a := (up + side) * 0.21
	var b := (up - side) * 0.21
	draw_colored_polygon([point + up, point + a, point + side, point - b, point - up, point - a, point - side, point + b], tint)


func _combo_duration() -> float:
	return 1.2 + _tier * 0.003


func _draw_combo() -> void:
	var age := _age / _combo_duration()
	var fade := 1.0 - smoothstep(0.74, 1.0, age)
	var open := smoothstep(0.0, 0.14, _age)
	var punch := 1.0 - smoothstep(0.11, 0.32, _age)
	var scale_up := 0.68 + 0.32 * open + 0.09 * punch
	var tint := Color("#50faff") if _tier == 50 else (Color("#ff708b") if _tier == 150 else Style.GOLD)
	var shadow := Color("#ec234f") if _tier >= 100 else Color("#1670ce")
	var center := Vector2(642 + (open - 1.0) * 72, 155 - 6 * (1.0 - fade))
	var half := 128.0 + _tier * 0.25
	if _tier >= 150:
		_draw_corner_rays(tint)
	# Torn streaks shoot out sideways, above the lane and below the gauge.
	for side: int in [-1, 1]:
		for i in 4 + _tier / 50:
			var t := clampf((_age - i * 0.029) / 0.72, 0.0, 1.0)
			if t < 0.02 or t > 0.98:
				continue
			var origin := center + Vector2(side * half * 0.55, 0)
			var offset := Vector2(side * (118 + i * 47 % 91), i * 41 % 105 - 50)
			var tip := origin + offset * (1.0 - pow(1.0 - t, 3))
			var tail := origin + offset * t
			var edge := Vector2.DOWN * (6 + _tier / 50) * (1.0 - t)
			draw_colored_polygon([tail - edge, tip, tail + edge], tint if i % 2 else Style.PAPER)
			_glint(tip, Vector2.UP * sin(PI * t) * 11, Color(tint, 1.0 - t))

	draw_set_transform(center, -0.052, Vector2.ONE * scale_up)
	var strip := Rect2(-half, -46, half * 2, 92)
	draw_texture_rect_region(Style.BEAT_INK, strip.grow(6), Style.PAINT, Color(tint, fade))
	draw_texture_rect_region(Style.BEAT_INK, strip.grow(3), Style.TAPE, Color(Style.INK, fade))
	if _tier == 200:
		_draw_crown(Vector2(-half - 8, -3), fade)
	var font := Style.LETTERING
	var number := str(combo_stamp)
	var large := 72 + _tier / 7
	var small := 39 + _tier / 10
	var digits := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, large).x
	var left := -(digits + 10 + font.get_string_size("COMBO", HORIZONTAL_ALIGNMENT_LEFT, -1, small).x) * 0.5
	for word: String in [number, "COMBO"]:
		var size := large if word == number else small
		var at := Vector2(left if word == number else left + digits + 10, size * 0.37)
		draw_string_outline(font, at + Vector2(-3, 4), word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 9, Color(shadow, fade))
		draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 7, Color(Style.INK, fade))
		draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(tint if word == number else Style.PAPER, fade))
	draw_set_transform(Vector2.ZERO)
	# The shine trails the ink so the number stays readable.
	for i in _tier / 25:
		var t := clampf((_age - 0.1 - i * 0.12) / 0.7, 0.0, 1.0)
		if t < 0.02 or t > 0.98:
			continue
		var side := 1 if i % 2 else -1
		var at := center + Vector2(side * (half + 33 * t - 16), i * 37 % 68 - 34 - t * 8)
		_glint(at, Vector2.UP.rotated(side * t * 0.5) * sin(PI * t) * 19, Color(tint, fade))


func _draw_corner_rays(tint: Color) -> void:
	# A second volley follows the crowd at 200, clear of the drummer and notes.
	for side: int in [-1, 1]:
		for i in (18 if _tier == 200 else 9):
			var t := (_age - (i % 9) * 0.024 - (0.6 if i >= 9 else 0.0)) / 0.55
			if t < 0.02 or t > 0.98:
				continue
			var foot := Vector2(640 + side * (610 - i * 29 % 242), 725)
			var tip := foot + Vector2(-side * (27 + i * 39 % 127), -100 - i * 97 % 190) * sin(t * PI)
			var edge := Vector2.RIGHT * (4 + i * 7 % 9)
			draw_colored_polygon([foot - edge, tip, foot + edge], Color(Style.INK, 0.82))
			draw_colored_polygon([foot - edge * 0.6, tip.lerp(foot, 0.08), foot + edge * 0.6], Style.PAPER if i % 3 == 0 else tint)


func _draw_crown(at: Vector2, fade: float) -> void:
	var points := PackedVector2Array([Vector2(-22, 22), Vector2(-39, -23), Vector2(-15, -8),
		Vector2(-8, -41), Vector2(8, -12), Vector2(29, -32), Vector2(23, 15), Vector2(-22, 22)])
	for i in points.size():
		points[i] += at
	draw_polyline(points, Color(Style.PAPER, fade), 11, true)
	draw_colored_polygon(points.slice(0, -1), Color(Style.GOLD, fade))
	draw_polyline(points, Color(Style.INK, fade), 5, true)
	draw_line(at + Vector2(-25, 12), at + Vector2(24, 5), Color(Style.INK, fade), 3, true)
	_glint(at + Vector2(-3, -2), Vector2(-2, -11), Color("#cf1746", fade))


func _draw_precision() -> void:
	var rare := stamp >= 32
	var duration := 1.65 if rare else (1.0 if stamp == 16 else 0.7)
	if _age >= duration:
		return
	var fade := 1.0 - smoothstep(duration * 0.64, duration, _age)
	var open: float = 1.0 - pow(1.0 - minf(_age / 0.23, 1.0), 3)
	var origin := Vector2(650, 156 + 9 * (1.0 - open) - 5 * (1.0 - fade))
	var accent := Color("#66efff") if stage_id == "rooftop" else Style.PAPER
	# A paired arc of glints grows into the wing tips, above the moving notes.
	for i in (14 if rare else 6):
		var sign_x := 1 if i % 2 else -1
		var t := clampf((_age - i * 0.024) / (1.1 if rare else 0.54), 0.0, 1.0)
		var gleam := sin(PI * t)
		if gleam < 0.05:
			continue
		var span := (262.0 if rare else 110.0) - i * 4.0
		var point := origin + Vector2(sign_x * span * (1.0 - pow(1.0 - t, 3)), (i % 3 - 1) * 29.0 * gleam - t * 10)
		var up := Vector2.UP.rotated(sign_x * (0.38 - t * 0.5)) * (13 - i % 4 * 2) * gleam
		_glint(point, up, Color(accent if i % 3 == 0 else Style.GOLD, fade))
	if stamp == 8:
		return

	if rare:
		# Reveal the printed art from its center without stretching the feathers.
		var width := WINGS.get_width() * (0.51 + 0.49 * open)
		var cut := Rect2((WINGS.get_width() - width) * 0.5, 0, width, WINGS.get_height())
		var size := cut.size * (357.0 / WINGS.get_width())
		draw_texture_rect_region(WINGS, Rect2(origin - size * 0.5 - Vector2(0, 9), size), cut, Color(Color.WHITE, fade))
	else:
		var strip := Rect2(origin - Vector2(77, 27), Vector2(154, 54))
		draw_texture_rect_region(Style.BEAT_INK, strip.grow(2), Style.TAPE, Color(accent, fade))
		draw_texture_rect_region(Style.BEAT_INK, strip, Style.TAPE, Color(Style.INK, fade))
	draw_set_transform(origin + Vector2.DOWN * 2, -0.09)
	var number := str(stamp)
	var font := Style.LETTERING
	var large := 40 if rare else 34
	var small := 29 if rare else 24
	var digits := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, large).x
	var left := -(digits + 7 + font.get_string_size("PERFECT", HORIZONTAL_ALIGNMENT_LEFT, -1, small).x) * 0.5
	draw_string(font, Vector2(left, large * 0.36), number, HORIZONTAL_ALIGNMENT_LEFT, -1, large, Color(Style.GOLD, fade))
	draw_string(font, Vector2(left + digits + 7, small * 0.37), "PERFECT", HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color(Style.PAPER, fade))
	draw_set_transform(Vector2.ZERO)


func _wave_light(i: int) -> void:
	var pivot := Vector2([9, 50, 77, 126, 1192, 1234, 1275][i], 738)
	var swing := (0.38 + _encore * 0.11) * sin(elapsed * (3.2 + 0.17 * i) + i * 2.2)
	var arm := Vector2.UP.rotated(swing)
	var hand := pivot + arm * (49 + i * 17 % 43)
	var tip := hand + Vector2(0, -38 - 9 * (i % 2)).rotated(swing * 1.4)
	var neon := Color("#ff4898") if i % 3 == 0 else Color("#45ebff")
	var shade := Color("#181429")
	draw_line(hand, tip, Color(neon, 0.19 + energy * 0.15), 12, true)
	draw_line(hand, tip, neon, 5, true)
	draw_line(hand, tip, Color("#fff4db"), 1.7, true)
	var side := arm.orthogonal()
	draw_colored_polygon([pivot - side * 11, hand - side * 5, hand + side * 5, pivot + side * 9], shade)
	draw_line(hand - side * 5, pivot - side * 11, Color(neon, 0.47), 1.5, true)
	draw_line(hand - arm * 14 - side * 6, hand - arm * 14 + side * 6, neon, 3, true)
	for knuckle in 4:
		var p := hand + side * (knuckle * 3.3 - 5)
		draw_line(p - arm * 5, p + arm * (7 - absf(knuckle - 1) * 1.5), shade, 4.2, true)
		draw_line(p + arm * 3, p + arm * 6, Color(neon, 0.57), 1.3, true)


func _firework(center: Vector2, age: float, tint: Color, size := 1.0) -> void:
	if age < 0.0 or age > 1.85:
		return
	for i in 32:
		var ray := Vector2.from_angle(i * 2.4) * (32 + i * 13 % 28) * size
		var trail := maxf(0.0, age - 0.24 - 0.04 * (i % 4))
		var tip := center + ray * (1.0 - exp(-age * 2.7)) + Vector2.DOWN * age * age * 8.0
		var tail := center + ray * (1.0 - exp(-trail * 2.7)) + Vector2.DOWN * trail * trail * 8.0
		var fade := (1.0 - smoothstep(0.51, 1.79, age)) * (0.75 + 0.21 * sin(i + age * 9.0))
		draw_line(tail, tip, Color(tint, fade * 0.78), 1.4, true)
		draw_circle(tip, 2.9 + energy, Color(tint, fade * 0.25), true, -1, true)
		draw_circle(tip, 1.1, Color("#fff1cc", fade), true, -1, true)


func _draw_parade() -> void:
	# A flock crosses the gap between the branches and the apartment balconies.
	for i in 7:
		var x := 232.0 + fmod(elapsed * 71.0 + 148 + i * 38 + 10 * sin(i * 4.61), 634.0)
		var y := (332 if _menu else 147) + 23 * sin(x * 0.011 + i * 0.87)
		var bird := Vector2(x, y)
		var wing := 6.0 + i % 4 * 1.6
		var flap := wing * (0.57 * sin(elapsed * 9.1 + i) - 0.25)
		var fade := smoothstep(300, 371, x) * (1.0 - smoothstep(728, 793, x))
		draw_polyline([bird + Vector2(-wing, flap), bird + Vector2(-wing * 0.4, flap * 0.64 - 1.6),
			bird, bird + Vector2(wing * 0.5, flap * 0.7 - 1.6), bird + Vector2(wing, flap)],
			Color("#203439", fade * 0.86), 1.7, true)

	# Tumbling paper in two planes, with a clear pocket around the drummer's face.
	for i in 68:
		var near := i >= 36
		var phase := elapsed * (3.3 + i % 5 * 0.39) + i * 17
		var speed := (85 if near else 41) + i % 21
		var y := fmod((i * 37 + i * i * 13) % 781 + elapsed * speed, 780.0) - 30.0
		if not _menu and y > 208 and y < 373:
			continue
		var x := fposmod(i * 907.0 + 160 * sin(i * 1.83) - elapsed * speed * 0.47 + 24 * sin(phase * 0.56), 1350.0) - 35.0
		var fade := smoothstep(70, 142, Vector2(x, y).distance_to(Vector2(732, 481)))
		if not _menu:
			fade *= smoothstep(0, 52, absf(y - 292) - 65)
			fade *= smoothstep(74, 119, Vector2(x, y).distance_to(Vector2(260, 164)))
		var paper: Color = PAPER[(i * 3 + i % 7) % PAPER.size()]
		paper.a = fade * (0.94 if near else 0.63)
		var axis := Vector2.from_angle(phase * 0.49)
		var center := Vector2(x, y)
		var end := axis * (7.5 if near else 3.4)
		var width := (1.0 + absf(cos(phase)) * 4.7) * (1.0 if near else 0.48)
		draw_line(center - end, center, paper, width, true)
		draw_line(center, center + end.rotated(0.45 * sin(phase)), paper.darkened(0.21), width, true)

	# Long foil streamers keep falling down both sides after clear.
	if cleared:
		for i in 14:
			var t := fmod(_encore_time * (0.22 + 0.023 * (i % 4)) + i * 0.37 + i * i * 0.051, 1.0)
			var x := 30 + i * 67 % 290 + 44 * sin(i + t * 5.0)
			var head := Vector2(x if i % 2 else 1280 - x, 404 + 400 * t)
			var fade := _encore * smoothstep(0.0, 0.15, t)
			var ribbon := Color("#ffe159" if i % 3 else "#f6412b", fade)
			var tail := head
			for j in range(1, 9):
				var point := head + Vector2(11 * sin(j * 0.9 + t * 15 + i), -j * 5.5)
				draw_line(tail, point, ribbon if j % 4 < 2 else ribbon.darkened(0.35), 4.5, true)
				tail = point

	# Confetti cannons rise from the lower corners, clear of the note lane.
	for i in int(46 * burst):
		var side := 1 if i % 2 == 0 else -1
		var x := (0 if side == 1 else 1280) + side * _age * (94 + i * 71 % 246)
		var y := 715 - _age * (515 + i * 137 % 290) + 510 * _age * _age
		var tip := Vector2.from_angle(_age * 6.0 + i * 1.7) * (6 + i % 5)
		var color: Color = PAPER[(i + i % 3) % PAPER.size()]
		color.a = 1.0 - smoothstep(0.74, 1.5, _age)
		draw_line(Vector2(x, y) - tip, Vector2(x, y) + tip, color, 3.0 + 2.0 * sin(i + _age * 9.0), true)


func _draw_noir() -> void:
	# Gold dust hangs in the light between bursts for the rest of the song.
	if cleared:
		for i in 18:
			var t := fmod(_encore_time * (0.19 + i * 13 % 17 * 0.009) + i * 0.39 + i * i * 0.073, 1.0)
			var p := Vector2(647 + i * 83 % 315 + 17 * sin(i + t * 5), 207 - 111 * t)
			var glow := _encore * sin(PI * t) * (0.75 + 0.25 * sin(16 * t + i))
			if glow < 0.04:
				continue
			draw_circle(p, 17 * glow, Color("#ffb830", 0.08 * glow), true, -1, true)
			draw_circle(p, 9 * glow, Color("#ffb830", 0.12 * glow), true, -1, true)
			_glint(p, Vector2.UP.rotated(0.35 * sin(i + t)) * (7 + i % 8) * glow, Color("#ffdf83", glow))
	# Catch a brief sparkle in the haze under the brass lamp.
	for i in int(19 * burst):
		var t := _age - i * 0.025
		var p := Vector2(683 + i * 107 % 263, 202 - (i * 31 + i * i * 7) % 66 - t * 29)
		var glow := sin(clampf(t * 3.8, 0.0, PI))
		if glow < 0.04:
			continue
		var up := Vector2.UP.rotated(0.39 * sin(i * 2.4 + t)) * glow * (5 + i * 7 % 9)
		draw_circle(p, up.length() * 1.3, Color("#ffbb59", glow * 0.12), true, -1, true)
		_glint(p, up, Color("#fff0bd", glow))
	# The rain stays outside the window, behind its sloping crossbar and mullions.
	for i in 82:
		var y := fmod(i * 79.0 + i * i * 7 + elapsed * (158 + i % 11 * 17), 250.0) - 18
		var x := 1025 + i * 83 % 215 - y * 0.034
		if absf(x - 1105) < 6 or absf(y + 6 - (142 - (x - 1020) * 0.12)) < 13:
			continue
		var drop := Vector2(x, y)
		var length := 6.0 + i % 12
		if not _menu:
			length = minf(length, 227.0 - y)
			if length <= 0.0:
				continue
		draw_line(drop, drop + Vector2(-0.5, length), Color(1, 0.91, 0.78, 0.12 + i % 6 * 0.055), 1, true)
	for i in 64:
		var y := fposmod(i * 37.0 - elapsed * (8 + i % 17), 350.0) + 72.0
		if not _menu and y > 227 and y < 354:
			continue
		var x := 551 + i * 107 % 455 + 21 * sin(elapsed * 0.83 + i)
		var axis := 828 + (y - 90) * (0.24 * sin(elapsed * 0.85) - 0.29)
		var fade := 1.0 - smoothstep(0, 64 + y * 0.55, absf(x - axis))
		fade *= smoothstep(93, 119, y) * (1.0 - smoothstep(360, 421, y))
		draw_circle(Vector2(x, y), 0.7 + i % 4 * 0.41, Color(1, 0.9, 0.72, fade * 0.76), true, -1, true)
