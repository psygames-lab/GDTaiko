extends SceneTree

const NoteModelScript: GDScript = preload("res://scripts/gameplay/note_model.gd")
const NoteLaneScript: GDScript = preload("res://scripts/gameplay/note_lane.gd")
const TimingMap := preload("res://scripts/chart/timing_map.gd")
const TaikoTheme := preload("res://scripts/theme/taiko_theme.gd")

var failed_count := 0


func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	_test_model_constants()
	_test_spawn_notes()
	_test_big_notes_spawn_larger_than_small_notes()
	_test_balloon_notes_use_distinct_texture_and_scale()
	_test_balloon_inflates_as_hits_increase()
	_test_update_notes_position()
	_test_notes_slide_out_of_feeder()
	_test_active_balloon_stays_on_hit_target()
	_test_roll_travels_through_target()
	_test_update_notes_uses_scroll()
	_test_update_notes_visibility()
	_test_unknown_id_ignored()
	_test_clear_notes()
	_test_build_skin_elements()
	_test_gogo_overlay_visibility()
	_test_theme_applies_to_lane_skin()
	_test_input_feedback_updates_skin_state()
	_test_input_feedback_returns_to_base_state()

	if failed_count == 0:
		print("PASS: NoteLane")
		quit(0)
	else:
		push_error("FAIL: NoteLane tests failed with %d assertion(s)." % failed_count)
		quit(1)


func _new_lane() -> Node2D:
	var lane: Node2D = NoteLaneScript.new()
	lane.configure(_make_texture(Color.RED), _make_texture(Color.BLUE))
	return lane


func _make_texture(color: Color) -> Texture2D:
	var image: Image = Image.create(128, 128, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


func _new_notes() -> Array[Dictionary]:
	return [
		{"id": "don_a", "lane": NoteModelScript.DON, "time_sec": 2.5, "state": NoteModelScript.PENDING},
		{"id": "ka_a", "lane": NoteModelScript.KA, "time_sec": 3.0, "state": NoteModelScript.PENDING},
	]


func _test_model_constants() -> void:
	_assert(NoteModelScript.DON == "don", "NoteModel.DON should be \"don\"")
	_assert(NoteModelScript.KA == "ka", "NoteModel.KA should be \"ka\"")
	_assert(NoteModelScript.BIG_DON == "big_don", "NoteModel.BIG_DON should be \"big_don\"")
	_assert(NoteModelScript.BIG_KA == "big_ka", "NoteModel.BIG_KA should be \"big_ka\"")
	_assert(NoteModelScript.PENDING == "pending", "NoteModel.PENDING should be \"pending\"")
	_assert(NoteModelScript.HIT == "hit", "NoteModel.HIT should be \"hit\"")
	_assert(NoteModelScript.MISSED == "missed", "NoteModel.MISSED should be \"missed\"")


func _test_spawn_notes() -> void:
	var lane: Node2D = _new_lane()
	var notes: Array[Dictionary] = _new_notes()
	var don_texture: Texture2D = _make_texture(Color.RED)
	var ka_texture: Texture2D = _make_texture(Color.BLUE)
	lane.configure(don_texture, ka_texture)
	lane.spawn_notes(notes)

	_assert(lane.note_clip.get_child_count() == 2, "spawn_notes should add one sprite per note")
	_assert(lane.note_nodes.has("don_a"), "note_nodes should include don note id")
	_assert(lane.note_nodes.has("ka_a"), "note_nodes should include ka note id")
	_assert(
		(lane.note_nodes["don_a"] as Sprite2D).texture == don_texture,
		"don lane note should use don texture"
	)
	_assert(
		(lane.note_nodes["ka_a"] as Sprite2D).texture == ka_texture,
		"ka lane note should use ka texture"
	)
	_assert(not lane.note_nodes["don_a"].visible and not lane.note_nodes["ka_a"].visible, "A new batch must stay hidden until the chart clock positions it")
	_assert(
		is_equal_approx((lane.note_nodes["don_a"] as Sprite2D).scale.x, NoteLaneScript.NOTE_SCALE),
		"spawned note should use the lane note scale"
	)
	lane.queue_free()


func _test_big_notes_spawn_larger_than_small_notes() -> void:
	var lane: Node2D = _new_lane()
	var notes: Array[Dictionary] = [
		{"id": "don_a", "lane": NoteModelScript.DON, "kind": NoteModelScript.DON, "time_sec": 2.5, "state": NoteModelScript.PENDING},
		{"id": "big_don_a", "lane": NoteModelScript.DON, "kind": NoteModelScript.BIG_DON, "time_sec": 3.0, "state": NoteModelScript.PENDING},
		{"id": "big_ka_a", "lane": NoteModelScript.KA, "kind": NoteModelScript.BIG_KA, "time_sec": 3.5, "state": NoteModelScript.PENDING},
	]
	lane.spawn_notes(notes)

	var small_scale := (lane.note_nodes["don_a"] as Sprite2D).scale.x
	_assert((lane.note_nodes["big_don_a"] as Sprite2D).scale.x > small_scale, "Big Don sprite should be larger than small Don")
	_assert((lane.note_nodes["big_ka_a"] as Sprite2D).scale.x > small_scale, "Big Ka sprite should be larger than small Don")
	lane.queue_free()


func _test_balloon_notes_use_distinct_texture_and_scale() -> void:
	var lane: Node2D = _new_lane()
	var notes: Array[Dictionary] = [
		{"id": "ka_a", "lane": NoteModelScript.KA, "kind": NoteModelScript.KA, "time_sec": 2.5, "state": NoteModelScript.PENDING},
		{"id": "balloon_a", "lane": "balloon", "kind": "balloon_start", "time_sec": 3.0, "duration_sec": 1.5, "state": NoteModelScript.PENDING},
	]
	lane.spawn_notes(notes)

	var ka_sprite := lane.note_nodes["ka_a"] as Sprite2D
	var balloon_sprite := lane.note_nodes["balloon_a"] as Sprite2D
	_assert(balloon_sprite.texture != ka_sprite.texture, "Balloon note should use a distinct texture instead of the Ka texture")
	_assert(balloon_sprite.scale.x > ka_sprite.scale.x, "Balloon note should be visually larger than a normal Ka")
	lane.queue_free()


func _test_balloon_inflates_as_hits_increase() -> void:
	var lane: Node2D = _new_lane()
	var notes: Array[Dictionary] = [
		{"id": "balloon_a", "lane": "balloon", "kind": "balloon_start", "time_sec": 1.0, "duration_sec": 2.0, "required_hits": 4, "balloon_hits": 0, "state": NoteModelScript.PENDING},
	]
	lane.spawn_notes(notes)
	lane.update_notes(notes, 1.0)
	var base_scale := (lane.note_nodes["balloon_a"] as Sprite2D).scale.x

	notes[0]["balloon_hits"] = 2
	lane.update_notes(notes, 1.0)
	var inflated_scale := (lane.note_nodes["balloon_a"] as Sprite2D).scale.x

	notes[0]["balloon_hits"] = 4
	lane.update_notes(notes, 1.0)
	var full_scale := (lane.note_nodes["balloon_a"] as Sprite2D).scale.x

	_assert(inflated_scale > base_scale, "Balloon should inflate as hit count increases")
	_assert(full_scale > inflated_scale, "Balloon should keep inflating toward required hit count")
	lane.queue_free()


func _test_update_notes_position() -> void:
	var lane: Node2D = _new_lane()
	lane.spawn_notes(_new_notes())

	var notes: Array[Dictionary] = _new_notes()
	lane.update_notes(notes, 0.5)
	_assert(
		is_equal_approx((lane.note_nodes["don_a"] as Sprite2D).position.x, NoteLaneScript.SPAWN_X),
		"note at 2.0s away should remain at spawn x"
	)
	_assert(not (lane.note_nodes["ka_a"] as Sprite2D).visible, "A future Ka must not sit on the roll entrance before its approach window")
	lane.update_notes(notes, 1.0)
	_assert((lane.note_nodes["ka_a"] as Sprite2D).visible, "A Ka should become visible at the start of its approach")

	notes[0]["time_sec"] = 0.5
	notes[1]["time_sec"] = 0.5
	lane.update_notes(notes, 0.5)
	_assert(
		is_equal_approx((lane.note_nodes["don_a"] as Sprite2D).position.x, NoteLaneScript.HIT_X),
		"note at matching time should be at hit x"
	)

	notes[0]["time_sec"] = 0.5
	notes[0]["state"] = NoteModelScript.PENDING
	lane.update_notes(notes, 1.0)
	var after_x: float = NoteLaneScript.SPAWN_X + (NoteLaneScript.HIT_X - NoteLaneScript.SPAWN_X) * 1.25
	_assert(
		is_equal_approx((lane.note_nodes["don_a"] as Sprite2D).position.x, after_x),
		"late note should pass beyond hit x"
	)
	_assert(
		is_equal_approx((lane.note_nodes["don_a"] as Sprite2D).position.y, NoteLaneScript.NOTE_Y),
		"note y should stay fixed"
	)
	lane.queue_free()


func _test_active_balloon_stays_on_hit_target() -> void:
	var lane: Node2D = _new_lane()
	var notes: Array[Dictionary] = [
		{"id": "balloon_a", "lane": "balloon", "kind": "balloon_start", "time_sec": 1.0, "duration_sec": 1.5, "state": NoteModelScript.PENDING},
	]
	lane.spawn_notes(notes)
	lane.update_notes(notes, 1.75)

	var sprite := lane.note_nodes["balloon_a"] as Sprite2D
	_assert(is_equal_approx(sprite.position.x, NoteLaneScript.HIT_X), "Active balloon should stay on the hit target during its duration")
	_assert(sprite.visible, "Active balloon should remain visible while pending")
	lane.queue_free()


func _test_notes_slide_out_of_feeder() -> void:
	var lane := _new_lane()
	var notes: Array[Dictionary] = [
		{"id": "tap", "lane": "ka", "kind": "big_ka", "time_sec": 4.0},
		{"id": "balloon", "lane": "balloon", "kind": "balloon_start", "time_sec": 4.0},
	]
	lane.spawn_notes(notes)
	var mouth := NoteLaneScript.FEED_X
	var speed := (NoteLaneScript.SPAWN_X - NoteLaneScript.HIT_X) / NoteLaneScript.APPROACH_TIME_SEC
	var center_time := 4.0 - (mouth - NoteLaneScript.HIT_X) / speed
	_assert(lane.note_clip.clip_contents and lane.note_clip.get_rect().end.x == mouth, "Taps should be masked behind the mouth at every viewport width")
	for note in notes:
		var sprite := lane.note_nodes[note.id] as Sprite2D
		var half_width := sprite.get_rect().size.x * sprite.scale.x * 0.5
		lane.update_notes(notes, center_time - (half_width + 5.0) / speed)
		_assert(not sprite.visible, "Upcoming note must stay hidden behind the mouth")
		lane.update_notes(notes, center_time - (half_width - 5.0) / speed)
		_assert(sprite.visible and is_equal_approx(sprite.position.x - half_width, mouth - 5.0), "First five pixels must enter while the rest is still masked")
		lane.update_notes(notes, center_time)
		_assert(is_equal_approx(sprite.position.x, mouth), "Half-revealed sprite should cross the mouth at the original scroll speed")
		lane.update_notes(notes, center_time + half_width / speed)
		_assert(is_equal_approx(sprite.position.x + half_width, mouth), "Trailing edge should clear the same mouth")
	lane.queue_free()


func _test_roll_travels_through_target() -> void:
	var lane := _new_lane()
	var map := TimingMap.new()
	map.add_event(0.0, "scroll", 1.5)
	for kind in ["roll_start", "roll_big_start"]:
		var notes: Array[Dictionary] = [
			{"id": "roll", "lane": "roll", "kind": kind, "time_sec": 2.0, "duration_sec": 1.0},
		]
		lane.spawn_notes(notes)
		var head := lane.note_nodes["roll"] as Sprite2D
		lane.update_notes(notes, 2.0, map)
		var tap_scale := NoteLaneScript.BIG_NOTE_SCALE if kind == "roll_big_start" else NoteLaneScript.NOTE_SCALE
		var visible_diameter := 118.0 * tap_scale
		_assert(is_equal_approx(head.roll_radius * 2.0, visible_diameter), "The yellow bar must match its corresponding printed tap diameter")
		_assert(lane.roll_clip.size.y >= visible_diameter, "The clip must preserve the entire rounded cap")
		_assert(head.texture != lane.ka_texture, "A roll must be distinguishable from a blue Ka")
		_assert(is_equal_approx(head.global_position.x, lane.HIT_X), "The roll head arrives on beat")
		_assert(lane.roll_clip.clip_contents and lane.roll_clip.position.x > lane.DRUM_X + lane.DRUM_WIDTH * 0.5 and lane.roll_clip.get_rect().end.x == lane.FEED_X, "The roll must be clipped between the illustrated drum and the feeder mouth")
		lane.update_notes(notes, 2.25, map)
		_assert(head.global_position.x < lane.HIT_X, "An active roll head must keep moving past the target")
		var quarter_x := head.global_position.x
		lane.update_notes(notes, 3.0, map)
		_assert(head.global_position.x < quarter_x, "A long roll must continue moving even after its head leaves the screen")
		_assert(is_equal_approx(head.global_position.x + head.roll_length, lane.HIT_X), "The roll tail arrives at the end of the hit window")
	lane.spawn_notes(_new_notes())
	_assert((lane.note_nodes["ka_a"] as Sprite2D).texture == lane.ka_texture, "Reusing a roll sprite must restore the tap art")
	lane.queue_free()


func _test_update_notes_uses_scroll() -> void:
	var lane: Node2D = _new_lane()
	lane.spawn_notes(_new_notes())

	var notes: Array[Dictionary] = _new_notes()
	lane.update_notes(notes, 2.0)
	var default_x := (lane.note_nodes["don_a"] as Sprite2D).position.x

	var map := TimingMap.new()
	map.add_event(0.0, "scroll", 2.0)
	lane.update_notes(notes, 2.0, map)
	_assert(
		(lane.note_nodes["don_a"] as Sprite2D).position.x > default_x,
		"scroll 2.0 should keep a not-yet-due note closer to spawn than default scroll"
	)
	lane.queue_free()


func _test_update_notes_visibility() -> void:
	var lane: Node2D = _new_lane()
	var notes: Array[Dictionary] = [
		{"id": "don_a", "lane": NoteModelScript.DON, "time_sec": 1.0, "state": NoteModelScript.PENDING},
		{"id": "ka_a", "lane": NoteModelScript.KA, "time_sec": 1.0, "state": NoteModelScript.HIT},
	]
	lane.spawn_notes(notes)

	lane.update_notes(notes, 1.0)
	_assert(
		(lane.note_nodes["don_a"] as Sprite2D).visible,
		"pending notes should remain visible"
	)
	_assert(
		not (lane.note_nodes["ka_a"] as Sprite2D).visible,
		"non-pending notes should be hidden"
	)
	lane.queue_free()


func _test_unknown_id_ignored() -> void:
	var lane: Node2D = _new_lane()
	lane.spawn_notes(_new_notes())

	var stale_count: int = lane.note_nodes.size()
	var update_batch: Array[Dictionary] = [
		{"id": "missing", "lane": NoteModelScript.DON, "time_sec": 2.5, "state": NoteModelScript.PENDING},
	]
	var stale_don_x: float = (lane.note_nodes["don_a"] as Sprite2D).position.x
	lane.update_notes(update_batch, 2.5)
	_assert(lane.note_nodes.size() == stale_count, "unknown note ids should be ignored in update_notes")
	_assert(
		is_equal_approx((lane.note_nodes["don_a"] as Sprite2D).position.x, stale_don_x),
		"known notes should keep position when unknown ids are provided"
	)

	lane.queue_free()


func _test_clear_notes() -> void:
	var lane: Node2D = _new_lane()
	lane.spawn_notes(_new_notes())
	_assert(lane.note_nodes.size() == 2, "notes should be tracked before clear_notes")
	_assert(lane.note_clip.get_child_count() == 2, "sprites should exist before clear_notes")

	lane.clear_notes()
	_assert(lane.note_nodes.size() == 0, "note_nodes should be empty after clear_notes")
	for child in lane.note_clip.get_children():
		_assert(not child.visible, "existing note sprites should be hidden after clear_notes")
	lane.queue_free()


func _test_build_skin_elements() -> void:
	var lane: Node2D = _new_lane()
	lane.build_skin()

	_assert(lane.get_node_or_null("LaneBackground") != null, "Lane skin should include a background band")
	_assert(lane.get_node_or_null("LanePanel") != null, "Lane skin should include a themed panel")
	_assert(lane.get_node_or_null("LaneBorder") != null, "Lane skin should include a panel border")
	_assert(lane.get_node_or_null("LaneTextStrip") != null, "Lane skin should include a bottom text strip")
	_assert(lane.get_node_or_null("DrumPad") != null, "Lane skin should include a left drum pad")
	_assert(lane.get_node("InkFeeder").position == Vector2(NoteLaneScript.FEED_X, NoteLaneScript.NOTE_Y), "The illustrated feed mouth must align with the clipping edge")
	_assert(lane.get_node_or_null("HitTarget") != null, "Lane skin should include a hit target")
	_assert(lane.get_node_or_null("HitTargetRing") != null, "Lane skin should include a target ring")
	_assert(lane.get_node_or_null("HitTargetGlow") != null, "Lane skin should include a target glow")
	var timing := lane.get_node("TimingLine") as Node2D
	var strike := Vector2(NoteLaneScript.HIT_X, NoteLaneScript.NOTE_Y)
	_assert(timing != null and timing.position == strike, "Both ink pointers stay centered on the judgment coordinate")
	_assert(lane.hit_target.position == strike and lane.hit_target_ring.position == strike, "The printed target aligns with an on-time note")
	_assert(lane.lane_border.material is ShaderMaterial and lane.lane_background.material is ShaderMaterial, "The lane and its border use ink edges")
	_assert(lane.get_node_or_null("GogoOverlay") != null, "Lane skin should include a GOGO overlay")
	_assert(NoteLaneScript.NOTE_Y >= 260.0 and NoteLaneScript.NOTE_Y <= 320.0, "Note lane should sit in the upper gameplay band")
	var lane_background := lane.get_node("LaneBackground") as ColorRect
	_assert(lane_background.size.y <= 110.0, "Lane background should fit the drum and keep both stage panels visible")
	var drum_pad := lane.get_node("DrumPad") as Sprite2D
	var target_glow := lane.get_node("HitTargetGlow") as Sprite2D
	var drum_right := drum_pad.position.x + (drum_pad.get_rect().size.x * drum_pad.scale.x * 0.5)
	var drum_bounds := drum_pad.transform * drum_pad.get_rect()
	_assert(lane_background.get_rect().has_point(drum_pad.position) and lane_background.get_rect().has_point(Vector2(drum_right, drum_pad.position.y)), "The black lane must extend through the illustrated drum")
	_assert(drum_pad.texture.resource_path == lane.DRUM_ART_PATH and drum_bounds.size.x >= 104 and drum_pad.hframes == 3, "The left drum should use a legible stage illustration")
	for stage_id: String in ["rooftop", "parade", "noir"]:
		lane.set_drum_stage(stage_id)
		_assert(drum_pad.frame == ["rooftop", "parade", "noir"].find(stage_id), "Switching stage selects its drum illustration")
	var target_left := target_glow.position.x - (target_glow.texture.get_width() * target_glow.scale.x * 0.5)
	_assert(drum_right + 18.0 <= target_left, "Drum pad should not overlap the judgment target area")
	_assert(lane.get_child_count() >= 9, "Building skin before notes should add themed skin nodes")
	lane.queue_free()


func _test_gogo_overlay_visibility() -> void:
	var lane: Node2D = _new_lane()
	lane.build_skin()
	var overlay := lane.get_node("GogoOverlay") as CanvasItem

	_assert(not overlay.visible, "GOGO overlay should start hidden")
	lane.set_gogo(true)
	_assert(overlay.visible, "GOGO overlay should show when enabled")
	lane.set_gogo(false)
	_assert(not overlay.visible, "GOGO overlay should hide when disabled")
	lane.queue_free()


func _test_theme_applies_to_lane_skin() -> void:
	var lane: Node2D = _new_lane()
	lane.build_skin()
	var theme = TaikoTheme.new()
	theme.lane_color = Color.html("#111111")
	theme.gogo_color = Color.html("#222222")
	theme.lane_panel_color = Color.html("#010203")
	theme.lane_border_color = Color.html("#040506")
	theme.lane_text_strip_color = Color.html("#070809")
	theme.drum_body_color = Color.html("#101112")
	theme.drum_face_color = Color.html("#131415")
	theme.hit_target_color = Color.html("#161718")
	lane.apply_theme(theme)

	_assert((lane.get_node("LanePanel") as ColorRect).color == Color.html("#010203"), "Theme should apply lane panel color")
	_assert((lane.get_node("LaneBorder") as ColorRect).color == Color.html("#040506"), "Theme should apply lane border color")
	_assert((lane.get_node("LaneTextStrip") as ColorRect).color == Color.html("#070809"), "Theme should apply text strip color")
	_assert(lane.drum_ink.get_shader_parameter("shell_tint") == Color.html("#101112"), "Theme should apply drum body color")
	_assert(lane.drum_ink.get_shader_parameter("head_tint") == Color.html("#131415"), "Theme should apply drum face color")
	_assert((lane.get_node("HitTargetRing") as Sprite2D).modulate == Color.html("#161718"), "Theme should apply hit target color")
	lane.queue_free()


func _test_input_feedback_updates_skin_state() -> void:
	var lane: Node2D = _new_lane()
	lane.build_skin()

	lane.show_input_feedback(NoteModelScript.DON)
	_assert(lane.get_meta("last_feedback_lane", "") == NoteModelScript.DON, "Don feedback should record feedback lane")
	_assert(lane.drum_pad.scale.x < lane.drum_rest_scale.x and is_equal_approx(lane.drum_pad.scale.x, lane.drum_pad.scale.y), "Don should press the round head in evenly")
	_assert(lane.drum_ink.get_shader_parameter("flash") == 1.0 and not lane.drum_ink.get_shader_parameter("rim_hit"), "Don should illuminate the printed skin")
	_assert((lane.get_node("HitTargetRing") as Sprite2D).modulate == Color.html("#b9bec4"), "Don feedback should keep hit target ring gray")
	_assert((lane.get_node("HitTargetGlow") as CanvasItem).visible, "Don feedback should show target glow")
	_assert((lane.get_node("HitTargetGlow") as Sprite2D).modulate == Color(Color.html("#b9bec4"), 0.45), "Don feedback should keep hit target glow gray")

	lane.show_input_feedback(NoteModelScript.KA)
	_assert(lane.drum_ink.get_shader_parameter("flash") == 1.0 and lane.drum_ink.get_shader_parameter("rim_hit"), "Ka should illuminate the printed shell around the head")
	_assert(lane.drum_pad.scale.x > lane.drum_rest_scale.x and is_equal_approx(lane.drum_pad.scale.x, lane.drum_pad.scale.y), "Ka should expand the round hoop evenly")
	_assert((lane.get_node("HitTargetRing") as Sprite2D).modulate == Color.html("#b9bec4"), "Ka feedback should keep hit target ring gray")

	lane.queue_free()


func _test_input_feedback_returns_to_base_state() -> void:
	var lane: Node2D = _new_lane()
	get_root().add_child(lane)
	lane.build_skin()

	lane.show_input_feedback(NoteModelScript.DON)
	lane.feedback_tween.custom_step(0.14)

	_assert(lane.drum_ink.get_shader_parameter("flash") == 0.0 and lane.drum_pad.scale == lane.drum_rest_scale, "Don should return to the unmixed print at rest")
	_assert(not (lane.get_node("HitTargetGlow") as CanvasItem).visible, "Input feedback should hide target glow after the hit pulse")

	lane.show_input_feedback(NoteModelScript.KA)
	lane.feedback_tween.custom_step(0.14)

	_assert(lane.drum_ink.get_shader_parameter("flash") == 0.0 and lane.drum_pad.scale == lane.drum_rest_scale, "Ka should return to the unmixed print at rest")
	lane.queue_free()


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
