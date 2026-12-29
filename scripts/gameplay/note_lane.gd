extends Node2D
class_name NoteLane

const HIT_X := 260.0
const SPAWN_X := 1180.0
const LANE_WIDTH := 1280.0
const FEED_X := LANE_WIDTH - 48.0
const NOTE_Y := 292.0
const APPROACH_TIME_SEC := 2.0
const LANE_HEIGHT := 88.0
const LANE_INK := preload("res://scripts/gameplay/lane_ink.gdshader")
const PAPER := Color("#fff2cb")
const STAGE_ACCENTS := [Color("#55d7ff"), Color("#ffc448"), Color("#fff4dd")]
const INK := Color("#191322")
const TARGET_GLOW_SIZE := 108
const DRUM_X := 96.0
const DRUM_WIDTH := 116.0
const ROLL_CLIP_X := DRUM_X + DRUM_WIDTH * 0.5 + 8.0
const DRUM_ART_PATH := "res://assets/stages/lane_drums.webp"
const DRUM_SHADER := preload("res://scripts/gameplay/lane_drum.gdshader")
const DRUM_COLUMNS := {"rooftop": 0, "parade": 1, "noir": 2}
const NOTE_SCALE := 0.58
const BIG_NOTE_SCALE := 0.74
# The printed circle occupies 118 pixels of each 128-pixel stage note.
const NOTE_INK_RADIUS := 59.0
const BALLOON_NOTE_SCALE := 0.86
const DEFAULT_DRUM_PAD_COLOR := "#3f444a"
const DEFAULT_DRUM_FACE_COLOR := "#f3d6a3"
const DEFAULT_HIT_TARGET_COLOR := "#b9bec4"
const FEEDBACK_RELEASE_SEC := 0.10

class LaneNote extends Sprite2D:
	# A negative length selects the regular Sprite2D texture.
	var roll_length := -1.0
	var roll_radius := NOTE_INK_RADIUS * NOTE_SCALE

	func _draw() -> void:
		if roll_length < 0.0:
			return
		var tail := Vector2(roll_length, 0)
		var ink := Color("#352032")
		var gold := Color("#ffc452")
		draw_line(Vector2.ZERO, tail, ink, roll_radius * 2.0, true)
		draw_circle(Vector2.ZERO, roll_radius, ink, true, -1, true)
		draw_circle(tail, roll_radius, ink, true, -1, true)
		draw_line(Vector2.ZERO, tail, gold, roll_radius * 2.0 - 6.0, true)
		draw_circle(Vector2.ZERO, roll_radius - 3.0, gold, true, -1, true)
		draw_circle(tail, roll_radius - 3.0, gold, true, -1, true)
		# Keep the pattern moving with the roll even when both ends are offscreen.
		var hatch := Vector2(0.16, -0.33) * roll_radius
		var first := maxi(1, floori(-position.x / 28.0))
		var last := floori(minf(roll_length - 6.0, FEED_X - ROLL_CLIP_X - position.x + 28.0) / 28.0)
		for i in range(first, last + 1):
			var at := Vector2(i * 28.0, 0.0)
			draw_line(at - hatch, at + hatch, ink, 3.0, true)

var active_sprites: Dictionary = {}
var pooled_sprites: Array[LaneNote] = []
var note_clip: Control
var roll_clip: Control
var note_nodes: Dictionary = {}:
	get():
		return active_sprites
	set(value):
		active_sprites = value
var don_texture: Texture2D
var ka_texture: Texture2D
var balloon_texture: Texture2D
var lane_panel: ColorRect
var lane_border: ColorRect
var lane_text_strip: ColorRect
var lane_background: ColorRect
var gogo_overlay: CanvasItem
var drum_pad: Sprite2D
var drum_ink := ShaderMaterial.new()
var drum_rest_scale := Vector2.ONE
var hit_target: Sprite2D
var hit_target_ring: Sprite2D
var hit_target_glow: Sprite2D
var hit_target_base_color := Color.html(DEFAULT_HIT_TARGET_COLOR)
var feedback_tween: Tween


func build_skin() -> void:
	if get_node_or_null("LaneBackground") != null:
		return

	var panel_position := Vector2(0.0, NOTE_Y - (LANE_HEIGHT * 0.5))
	var panel_size := Vector2(LANE_WIDTH, LANE_HEIGHT)

	lane_border = ColorRect.new()
	lane_border.name = "LaneBorder"
	lane_border.position = panel_position - Vector2(0.0, 20.0)
	lane_border.size = panel_size + Vector2(0.0, 40.0)
	lane_border.color = Color.html("#d1a45f")
	lane_border.material = ShaderMaterial.new()
	lane_border.material.shader = LANE_INK
	lane_border.material.set_shader_parameter("height", lane_border.size.y)
	lane_border.material.set_shader_parameter("border", true)
	lane_border.z_index = -42
	add_child(lane_border)

	lane_panel = ColorRect.new()
	lane_panel.name = "LanePanel"
	lane_panel.position = panel_position - Vector2(0.0, 10.0)
	lane_panel.size = panel_size + Vector2(0.0, 20.0)
	lane_panel.color = Color.html("#101317")
	lane_panel.z_index = -41
	add_child(lane_panel)

	lane_background = ColorRect.new()
	lane_background.name = "LaneBackground"
	lane_background.position = lane_panel.position
	lane_background.size = lane_panel.size
	lane_background.color = Color(0.04, 0.04, 0.05, 0.78)
	lane_background.material = ShaderMaterial.new()
	lane_background.material.shader = LANE_INK
	lane_background.material.set_shader_parameter("height", lane_background.size.y)
	lane_background.z_index = -30
	add_child(lane_background)

	lane_text_strip = ColorRect.new()
	lane_text_strip.name = "LaneTextStrip"
	lane_text_strip.position = Vector2(panel_position.x, lane_panel.get_rect().end.y - 3)
	lane_text_strip.size = Vector2(panel_size.x, 3.0)
	lane_text_strip.color = Color.html("#2f3034")
	lane_text_strip.z_index = -31
	add_child(lane_text_strip)

	var feeder := Node2D.new()
	feeder.name = "InkFeeder"
	feeder.position = Vector2(FEED_X, NOTE_Y)
	feeder.z_index = 3
	feeder.draw.connect(_draw_feeder.bind(feeder))
	add_child(feeder)

	gogo_overlay = ColorRect.new()
	gogo_overlay.name = "GogoOverlay"
	gogo_overlay.position = lane_background.position
	gogo_overlay.size = lane_background.size
	gogo_overlay.color = Color(0.96, 0.52, 0.12, 0.22)
	gogo_overlay.material = lane_background.material
	gogo_overlay.visible = false
	gogo_overlay.z_index = -20
	add_child(gogo_overlay)

	drum_pad = Sprite2D.new()
	drum_pad.name = "DrumPad"
	drum_pad.texture = load(DRUM_ART_PATH) as Texture2D
	drum_pad.hframes = 3
	drum_rest_scale = Vector2.ONE * DRUM_WIDTH / drum_pad.get_rect().size.x
	drum_pad.position = Vector2(DRUM_X, NOTE_Y)
	drum_pad.scale = drum_rest_scale
	drum_pad.z_index = -10
	drum_ink.shader = DRUM_SHADER
	drum_pad.material = drum_ink
	add_child(drum_pad)
	set_drum_stage("rooftop")

	hit_target_glow = Sprite2D.new()
	hit_target_glow.name = "HitTargetGlow"
	hit_target_glow.texture = _make_glow_texture()
	hit_target_glow.position = Vector2(HIT_X, NOTE_Y)
	hit_target_glow.modulate = Color(hit_target_base_color, 0.45)
	hit_target_glow.visible = false
	hit_target_glow.z_index = -7
	add_child(hit_target_glow)

	hit_target_ring = Sprite2D.new()
	hit_target_ring.name = "HitTargetRing"
	hit_target_ring.draw.connect(_draw_ring)
	hit_target_ring.position = Vector2(HIT_X, NOTE_Y)
	hit_target_ring.modulate = hit_target_base_color
	hit_target_ring.z_index = -6
	add_child(hit_target_ring)

	hit_target = Sprite2D.new()
	hit_target.name = "HitTarget"
	hit_target.draw.connect(_draw_reticle)
	hit_target.position = Vector2(HIT_X, NOTE_Y)
	hit_target.z_index = -5
	add_child(hit_target)

	var timing_line := Node2D.new()
	timing_line.name = "TimingLine"
	timing_line.position = Vector2(HIT_X, NOTE_Y)
	timing_line.z_index = -4
	timing_line.draw.connect(_draw_pointers.bind(timing_line))
	add_child(timing_line)


func _draw_ring() -> void:
	# Two uneven brush passes around the same fixed center as the incoming note.
	for start: float in [-1.88, 1.26]:
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		for i in 53:
			var t := i / 52.0
			var a := start + t * 3.32
			var radius := 39.0 + sin(a * 5.0) * 0.9 + sin(a * 19.0) * 0.45
			var width := 1.0 + 6.0 * pow(sin(t * PI), 0.7)
			outer.append(Vector2.from_angle(a) * (radius + width * 0.6))
			inner.append(Vector2.from_angle(a) * (radius - width * 0.4))
		inner.reverse()
		outer.append_array(inner)
		hit_target_ring.draw_colored_polygon(outer, Color.WHITE)
		hit_target_ring.draw_polyline(outer, Color.WHITE, 0.9, true)


func _draw_reticle() -> void:
	var accent: Color = STAGE_ACCENTS[drum_pad.frame]
	for start: float in [-1.42, 1.72]:
		hit_target.draw_arc(Vector2.ZERO, 46, start, start + 1.03, 24, accent, 3.0, true)
		hit_target.draw_arc(Vector2.ZERO, 33, start + 0.65, start + 2.26, 32, Color(PAPER, 0.62), 1.5, true)
		hit_target.draw_arc(Vector2.ZERO, 45, start + 1.86, start + 2.39, 12, PAPER, 1.4, true)
	var glint := PackedVector2Array([Vector2(0, -13), Vector2(2, -2), Vector2(8, 0), Vector2(2, 2),
		Vector2(0, 13), Vector2(-2, 2), Vector2(-8, 0), Vector2(-2, -2)])
	hit_target.draw_colored_polygon(glint, PAPER)


func _draw_pointers(marker: Node2D) -> void:
	for side: float in [-1, 1]:
		var tip := Vector2(0, 36 * side)
		var arrow := PackedVector2Array([tip, Vector2(-14, 62 * side), Vector2(0, 58 * side), Vector2(15, 64 * side)])
		marker.draw_colored_polygon(arrow, PAPER)
		marker.draw_polyline(arrow + PackedVector2Array([tip]), INK, 3, true)
		marker.draw_line(Vector2(0, 49 * side), Vector2(0, 65 * side), INK, 2, true)


func _draw_feeder(feeder: Node2D) -> void:
	# The ink overlaps the clip edge only above and below the playable strip.
	var edge := PackedVector2Array([Vector2(-15, -58), Vector2(48, -61), Vector2(48, 58),
		Vector2(-12, 57), Vector2(1, 42), Vector2(0, -39)])
	feeder.draw_colored_polygon(edge, INK)
	for side: float in [-1, 1]:
		feeder.draw_colored_polygon(PackedVector2Array([Vector2(-35, 54 * side),
			Vector2(48, 46 * side), Vector2(48, 52 * side)]), PAPER)
	for x: float in [6, 24]:
		var arrow := PackedVector2Array([Vector2(x, 1), Vector2(x + 19, -19), Vector2(x + 11, -2), Vector2(x + 18, 18)])
		feeder.draw_colored_polygon(arrow, PAPER if x < 20 else Color("#ac8465"))


func set_drum_stage(stage_id: String) -> void:
	drum_pad.frame = DRUM_COLUMNS[stage_id]
	lane_background.material.set_shader_parameter("accent", STAGE_ACCENTS[drum_pad.frame])
	if hit_target != null:
		hit_target.queue_redraw()


func set_gogo(enabled: bool) -> void:
	if gogo_overlay == null:
		return
	gogo_overlay.visible = enabled


func apply_theme(theme: Variant) -> void:
	if lane_background != null:
		lane_background.color = theme.lane_color
	if lane_panel != null:
		lane_panel.color = theme.lane_panel_color
	if lane_border != null:
		lane_border.color = theme.lane_border_color
	if lane_text_strip != null:
		lane_text_strip.color = theme.lane_text_strip_color
	if drum_pad != null:
		# Preserve the printed colors for the default skin; custom inks tint the same details.
		var body: Color = theme.drum_body_color
		var face: Color = theme.drum_face_color
		drum_ink.set_shader_parameter("shell_tint", Color(body, 0.0 if body == Color.html(DEFAULT_DRUM_PAD_COLOR) else body.a))
		drum_ink.set_shader_parameter("head_tint", Color(face, 0.0 if face == Color.html(DEFAULT_DRUM_FACE_COLOR) else face.a))
	if hit_target_ring != null:
		hit_target_ring.modulate = theme.hit_target_color
		hit_target_base_color = theme.hit_target_color
	if hit_target_glow != null:
		hit_target_glow.modulate = Color(hit_target_base_color, 0.45)
	if gogo_overlay != null:
		gogo_overlay.color = Color(theme.gogo_color, 0.22)


func show_input_feedback(lane_name: String) -> void:
	set_meta("last_feedback_lane", lane_name)
	if feedback_tween != null and feedback_tween.is_valid():
		feedback_tween.kill()
	if drum_pad != null:
		var center := lane_name == "don"
		drum_pad.scale = drum_rest_scale * (0.95 if center else 1.045)
		drum_ink.set_shader_parameter("rim_hit", not center)
		drum_ink.set_shader_parameter("flash", 1.0)
	if hit_target_glow != null:
		hit_target_glow.visible = true
		hit_target_glow.scale = Vector2(1.12, 1.12)
		hit_target_glow.modulate = Color(hit_target_base_color, 0.45)
	if hit_target_ring != null:
		hit_target_ring.scale = Vector2(1.08, 1.08)
		hit_target_ring.modulate = hit_target_base_color
	if is_inside_tree():
		_start_input_feedback_release()


func clear_input_feedback() -> void:
	if feedback_tween != null and feedback_tween.is_valid():
		feedback_tween.kill()
	feedback_tween = null
	_reset_input_feedback_visuals()


func _start_input_feedback_release() -> void:
	feedback_tween = create_tween()
	feedback_tween.set_parallel(true)
	if drum_pad != null:
		feedback_tween.tween_property(drum_pad, "scale", drum_rest_scale, FEEDBACK_RELEASE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		feedback_tween.tween_property(drum_ink, "shader_parameter/flash", 0.0, FEEDBACK_RELEASE_SEC)
	if hit_target_glow != null:
		feedback_tween.tween_property(hit_target_glow, "modulate:a", 0.0, FEEDBACK_RELEASE_SEC)
		feedback_tween.tween_property(hit_target_glow, "scale", Vector2.ONE, FEEDBACK_RELEASE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if hit_target_ring != null:
		feedback_tween.tween_property(hit_target_ring, "scale", Vector2.ONE, FEEDBACK_RELEASE_SEC).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	feedback_tween.chain().tween_callback(_finish_input_feedback_release)


func _finish_input_feedback_release() -> void:
	feedback_tween = null
	_reset_input_feedback_visuals()


func _reset_input_feedback_visuals() -> void:
	if drum_pad != null:
		drum_pad.scale = drum_rest_scale
		drum_ink.set_shader_parameter("flash", 0.0)
	if hit_target_glow != null:
		hit_target_glow.visible = false
		hit_target_glow.scale = Vector2.ONE
		hit_target_glow.modulate = Color(hit_target_base_color, 0.45)
	if hit_target_ring != null:
		hit_target_ring.scale = Vector2.ONE
		hit_target_ring.modulate = hit_target_base_color


func configure(don: Texture2D, ka: Texture2D) -> void:
	don_texture = don
	ka_texture = ka

func spawn_notes(notes: Array[Dictionary]) -> void:
	clear_notes()
	for note in notes:
		var sprite := _acquire_sprite()
		var is_roll := String(note.get("lane", "")) == "roll"
		if is_roll:
			if roll_clip == null:
				roll_clip = _make_clip("RollClip", Rect2(ROLL_CLIP_X, NOTE_Y - LANE_HEIGHT * 0.5, FEED_X - ROLL_CLIP_X, LANE_HEIGHT))
				roll_clip.z_index = -12
		elif note_clip == null:
			note_clip = _make_clip("NoteClip", Rect2(0.0, 0.0, FEED_X, NOTE_Y * 2.0))
		var parent := roll_clip if is_roll else note_clip
		sprite.roll_length = 0.0 if is_roll else -1.0
		if is_roll:
			sprite.roll_radius = NOTE_INK_RADIUS * (BIG_NOTE_SCALE if note.get("kind", "") == "roll_big_start" else NOTE_SCALE)
		sprite.texture = null if is_roll else _texture_for_note(note)
		var note_scale := _scale_for_note(note)
		sprite.scale = Vector2(note_scale, note_scale)
		sprite.z_index = 0 if is_roll else 2
		sprite.position = Vector2(SPAWN_X, NOTE_Y)
		sprite.visible = false
		sprite.queue_redraw()
		if sprite.get_parent() == null:
			parent.add_child(sprite)
		elif sprite.get_parent() != parent:
			sprite.reparent(parent, false)
		active_sprites[String(note["id"])] = sprite


func _make_clip(label: String, bounds: Rect2) -> Control:
	var clip := Control.new()
	clip.name = label
	clip.position = bounds.position
	clip.size = bounds.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	return clip

func hide_note(id: String) -> void:
	var sprite := active_sprites.get(id) as Sprite2D
	if sprite != null:
		sprite.hide()

func clear_notes() -> void:
	for sprite in active_sprites.values():
		if is_instance_valid(sprite):
			(sprite as Sprite2D).visible = false
			pooled_sprites.append(sprite)
	active_sprites.clear()

func update_notes(notes: Array[Dictionary], song_time_sec: float, timing_map: Variant = null) -> void:
	for note in notes:
		var id: String = String(note["id"])
		if not active_sprites.has(id):
			continue
		var sprite: LaneNote = active_sprites[id]
		var scheduled: float = float(note.get("time_sec", 0.0))
		var note_scale := _scale_for_note(note)
		sprite.scale = Vector2(note_scale, note_scale)
		var scroll := 1.0
		if timing_map != null:
			scroll = float(timing_map.scroll_at(scheduled))
		var approach_time := APPROACH_TIME_SEC / maxf(0.1, scroll)
		if sprite.roll_length >= 0.0:
			var speed := (SPAWN_X - HIT_X) / approach_time
			sprite.roll_length = maxf(0.0, float(note.get("duration_sec", 0.0)) * speed)
			sprite.position = Vector2(HIT_X + (scheduled - song_time_sec) * speed, NOTE_Y) - roll_clip.position
			var head_visible := sprite.position.x - sprite.roll_radius < roll_clip.size.x
			var tail_visible := sprite.position.x + sprite.roll_length + sprite.roll_radius > 0.0
			sprite.visible = head_visible and tail_visible and note.get("state", "pending") == "pending"
			if sprite.visible:
				sprite.queue_redraw()
			continue
		if _is_active_balloon(note, song_time_sec):
			sprite.position = Vector2(HIT_X, NOTE_Y)
		else:
			# Follow the same approach line behind the feeder, so even a large custom
			# note first appears as a sliver instead of switching on fully inside the lane.
			var progress := minf(1.0 - (scheduled - song_time_sec) / approach_time, 1.25)
			sprite.position = Vector2(lerpf(SPAWN_X, HIT_X, progress), NOTE_Y)
		var leading_edge := sprite.position.x + sprite.get_rect().position.x * note_scale
		sprite.visible = leading_edge < FEED_X and note.get("state", "pending") == "pending"


func _acquire_sprite() -> LaneNote:
	if pooled_sprites.is_empty():
		return LaneNote.new()
	var sprite: LaneNote = pooled_sprites.pop_back()
	if is_instance_valid(sprite):
		return sprite
	return LaneNote.new()


func _scale_for_note(note: Dictionary) -> float:
	var kind := String(note.get("kind", ""))
	if note.get("lane", "") == "roll":
		return 1.0
	if _is_balloon_note(note):
		return BALLOON_NOTE_SCALE + _balloon_inflation_scale(note)
	if kind == "big_don" or kind == "big_ka":
		return BIG_NOTE_SCALE
	return NOTE_SCALE


func _balloon_inflation_scale(note: Dictionary) -> float:
	var required_hits: int = max(1, int(note.get("required_hits", 1)))
	var current_hits: int = clampi(int(note.get("balloon_hits", 0)), 0, required_hits)
	return 0.28 * (float(current_hits) / float(required_hits))


func _texture_for_note(note: Dictionary) -> Texture2D:
	if _is_balloon_note(note):
		if balloon_texture == null:
			balloon_texture = _make_balloon_texture()
		return balloon_texture
	return don_texture if String(note.get("lane", "don")) == "don" else ka_texture


func _is_balloon_note(note: Dictionary) -> bool:
	var kind := String(note.get("kind", ""))
	return kind == "balloon_start" or kind == "special_balloon_start"


func _is_active_balloon(note: Dictionary, song_time_sec: float) -> bool:
	if not _is_balloon_note(note):
		return false
	var start := float(note.get("time_sec", 0.0))
	var end := start + float(note.get("duration_sec", 0.0))
	return song_time_sec >= start and song_time_sec <= end

func _make_glow_texture() -> GradientTexture2D:
	var glow := GradientTexture2D.new()
	glow.width = TARGET_GLOW_SIZE
	glow.height = TARGET_GLOW_SIZE
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0.0, 0.62, 1.0])
	glow.gradient.colors = PackedColorArray([Color.TRANSPARENT, Color.WHITE, Color.TRANSPARENT])
	return glow


func _make_balloon_texture() -> Texture2D:
	var size := 128
	var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var center := Vector2(size * 0.5, size * 0.48)
	var radius := 48.0
	var border := Color.html("#b83220")
	var fill := Color.html("#ffb52e")
	var highlight := Color.html("#fff0a0")
	for x in range(size):
		for y in range(size):
			var point := Vector2(x, y)
			var distance := center.distance_to(point)
			if distance <= radius:
				if distance >= radius - 5.0:
					image.set_pixel(x, y, border)
				elif point.distance_to(center + Vector2(-14.0, -16.0)) <= 12.0:
					image.set_pixel(x, y, highlight)
				else:
					image.set_pixel(x, y, fill)
			elif y >= 98 and y <= 112 and x >= 54 and x <= 74:
				image.set_pixel(x, y, border)
	return ImageTexture.create_from_image(image)
