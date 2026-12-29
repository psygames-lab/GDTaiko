extends Node2D
class_name HitEffects

const MAX_VISIBLE := 3

class Impact extends Node2D:
	const MARKS := preload("res://assets/stages/impact_marks.webp")
	const COLUMN := {"rooftop": 0, "parade": 1, "noir": 2}
	const DON := Color("#ff6a3d")
	const KA := Color("#55d7ff")
	const IVORY := Color("#fff4d2")
	const OUTLINE := Color("#241a21")
	var stage_id := "rooftop"
	var judgment := ""
	var rim := false
	var age := 0.0
	var duration := 0.18
	var fresh := true

	func _draw() -> void:
		var t := clampf(age / duration, 0.0, 1.0)
		var travel := 1.0 - (1.0 - t) * (1.0 - t)
		var ink := KA if rim else DON
		if judgment == "miss" or judgment == "bad":
			var tint := Color("#d98686") if judgment == "miss" else Color("#bcacca")
			var center := Vector2.DOWN * travel * 7.0
			for side in [0.0, PI]:
				var start := float(side) + 0.28
				draw_arc(center, 20.0 + 8.0 * travel, start, start + 1.0, 12, tint, 3.0, true)
			return
		if judgment == "roll":
			# The roll body stays readable through a small, open flick.
			for side: float in [-1, 1]:
				var d := Vector2(side * 0.53, -0.85)
				var start := 24.0 + 14.0 * travel
				var length := 21.0 * (1.0 - t)
				_draw_ray(d, start - 1, length + 5, 5.5, OUTLINE)
				_draw_ray(d, start, length, 3.5, ink)
			var arc := 15.0 + 12.0 * travel
			draw_arc(Vector2.ZERO, arc, PI * 1.14, PI * 1.86, 16, OUTLINE, 8.0, true)
			draw_arc(Vector2.ZERO, arc, PI * 1.16, PI * 1.84, 16, IVORY, 3.5, true)
			return

		var strong := judgment == "perfect" or judgment == "pop"
		if strong:
			_draw_stage_ink(t)
		_draw_burst(t, travel, ink, strong)
		if judgment == "pop":
			_draw_flash((1.0 - t) * 33.0)
			return

		if rim:
			# Open the arcs at twelve and six o'clock, matching the playable rim glyph.
			var offset := 2.0 + 11.0 * smoothstep(0.0, 0.46, t) - 4.0 * smoothstep(0.46, 1.0, t)
			for side: float in [-1.0, 1.0]:
				var at := Vector2(side * offset, 0)
				var angle := PI if side < 0 else 0.0
				draw_arc(at, 27, angle - 0.91, angle + 0.91, 26, OUTLINE, 12, true)
				draw_arc(at, 27, angle - 0.91, angle + 0.91, 26, ink, 8, true)
				draw_arc(at, 27, angle - 0.74, angle + 0.74, 22, IVORY, 3, true)
		else:
			var radius := center_radius(t)
			draw_circle(Vector2.ZERO, radius, OUTLINE, true, -1, true)
			draw_circle(Vector2.ZERO, radius - 3, ink, true, -1, true)
			draw_circle(Vector2.ZERO, radius * 0.42 + 2, OUTLINE, true, -1, true)
			draw_circle(Vector2.ZERO, radius * 0.42, IVORY, true, -1, true)
		# A contact flash is gone before the rebound finishes.
		if t < 0.42:
			_draw_flash(25.0 * (1.0 - smoothstep(0.15, 0.42, t)))

	func center_radius(t: float) -> float:
		# A quick inward stroke, an elastic release, then a short settle.
		return 27.0 - 11.0 * smoothstep(0.0, 0.19, t) + 16.0 * smoothstep(0.19, 0.60, t) - 5.0 * smoothstep(0.60, 1.0, t)

	func _draw_stage_ink(t: float) -> void:
		var size := 102.0 + 42.0 * smoothstep(0.0, 0.26, t) - 21.0 * smoothstep(0.26, 1.0, t)
		var cell := Vector2(MARKS.get_width() / 3.0, MARKS.get_height())
		var src := Rect2(Vector2(cell.x * COLUMN.get(stage_id, 0), 0), cell)
		var dst := Rect2(Vector2(-size * 0.56, -size * 0.5), Vector2.ONE * size)
		draw_texture_rect_region(MARKS, dst, src, Color(1, 1, 1, 1.0 - smoothstep(0.3, 0.86, t)))

	func _draw_burst(t: float, travel: float, ink: Color, strong: bool) -> void:
		# Long lines fly back toward the drum. Keep the approach side short.
		var force := 1.0 if strong else 0.69
		var spread := 0.42 if rim else 0.72
		for side: float in [-1, 1]:
			for i in 3:
				var dir := Vector2.from_angle(PI + side * (0.16 + i * spread * 0.65))
				var base := (23.0 + (44.0 + i * 5) * travel) * force
				var length := (45.0 - 9 * i + side * 4.0) * (1.0 - t) * force
				_draw_ray(dir, base, length, 5.0 - i, IVORY if i == 1 else ink)
			var short_dir := Vector2(0.56, side * 0.83)
			_draw_ray(short_dir, 19 + travel * 28, 21 * (1.0 - t) * force, 3.0, ink)

	func _draw_ray(dir: Vector2, start: float, length: float, width: float, color: Color) -> void:
		if length < 1.0:
			return
		var at := dir * start
		var tip := at + dir * length
		var edge := dir.orthogonal() * width
		draw_colored_polygon(PackedVector2Array([at - edge, tip, at + edge]), color)

	func _draw_flash(radius: float) -> void:
		if radius < 1.0:
			return
		var star := PackedVector2Array()
		for i in 12:
			var r := radius * (0.36 if i % 2 else 1.0)
			star.append(Vector2.from_angle(i * TAU / 12.0 - 0.23) * r)
		draw_colored_polygon(star, IVORY)

var stage_id := "rooftop"
var effects: Array[Impact] = []

func _ready() -> void:
	# Incoming notes (z = 2) always read on top of a target burst.
	z_index = 1
	set_process(not effects.is_empty())

func spawn_hit(at: Vector2, judgment: String, note_kind: String = "") -> void:
	_spawn(at, "hit", judgment.to_lower(), note_kind)

func spawn_miss(at: Vector2) -> void:
	_spawn(at, "miss", "miss", "")

func spawn_roll(at: Vector2, lane_name: String, popped: bool = false) -> void:
	_spawn(at, "roll", "pop" if popped else "roll", lane_name)

func _spawn(at: Vector2, kind: String, judgment: String, note_kind: String) -> void:
	# Reserve the bright center for the newest strike during a roll.
	for previous in effects:
		if previous.position == at:
			previous.age = maxf(previous.age, previous.duration * 0.58)
			previous.fresh = false
			previous.modulate.a = minf(previous.modulate.a, 0.18)
			previous.queue_redraw()
	var effect: Impact
	if effects.size() == MAX_VISIBLE:
		effect = effects.pop_front()
		move_child(effect, -1)
	else:
		effect = Impact.new()
		add_child(effect)
	effect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	effect.stage_id = stage_id
	effect.position = at
	effect.judgment = judgment
	effect.rim = note_kind == "ka" or note_kind == "big_ka"
	effect.age = 0.0
	effect.fresh = true
	effect.modulate = Color.WHITE
	effect.scale = Vector2.ONE * (1.28 if note_kind.begins_with("big_") or judgment == "pop" else 1.0)
	match judgment:
		"roll", "bad", "miss":
			effect.duration = 0.11
		"perfect", "pop":
			effect.duration = 0.22
		_:
			effect.duration = 0.15
	effect.set_meta("effect_type", kind)
	effect.set_meta("judgment", judgment)
	effect.set_meta("note_kind", note_kind)
	effects.append(effect)
	effect.queue_redraw()
	set_process(true)

func _process(delta: float) -> void:
	for index in range(effects.size() - 1, -1, -1):
		var effect := effects[index]
		if effect.fresh:
			effect.fresh = false
			continue
		effect.age += delta
		if effect.age >= effect.duration:
			effects.remove_at(index)
			effect.hide()
			effect.queue_free()
		else:
			effect.modulate.a = minf(effect.modulate.a, 1.0 - smoothstep(0.20, 1.0, effect.age / effect.duration))
			effect.queue_redraw()
	set_process(not effects.is_empty())

func clear_effects() -> void:
	for effect in effects:
		effect.hide()
		effect.queue_free()
	effects.clear()
	set_process(false)
