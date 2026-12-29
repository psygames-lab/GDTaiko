extends SceneTree

const Hud := preload("res://scripts/ui/hud.gd")
const TaikoTheme := preload("res://scripts/theme/taiko_theme.gd")
var failed_count := 0

func _init() -> void:
	var hud := Hud.new()
	var don := GradientTexture2D.new()
	var ka := GradientTexture2D.new()
	var rebound := InputEventKey.new()
	rebound.physical_keycode = KEY_Z
	InputMap.action_add_event("taiko_don", rebound)
	hud.build(don, ka)
	InputMap.action_erase_event("taiko_don", rebound)
	var theme := TaikoTheme.new()
	var accents := []
	for stage: String in ["rooftop", "parade", "noir"]:
		hud.apply_theme(theme, stage)
		_assert(not accents.has(hud.meter.accent), "Each stage should have its own gauge color")
		_assert(hud.score_caption.get_theme_color("font_color") == hud.meter.accent and hud.gauge_underline.self_modulate == hud.meter.accent, "The score panel should carry the stage color even with an empty meter")
		accents.append(hud.meter.accent)
	var hints := hud.controls_legend
	_assert(hints.visible and hud.start_button.get_node("taiko_start").text.contains("Space"), "The Start sticker and key share one hit area")
	_assert(hud._don_hint.texture == don and hints.get_node("taiko_don").text.contains("Z"), "Don uses the active sprite beside its bound keys")
	_assert(hud._ka_hint.texture == ka and hints.get_node("taiko_ka").text.contains("J"), "Ka uses the active sprite beside its bound keys")
	hud.set_status("Playing")
	_assert(not hints.visible and not hud.bottom_band.visible, "Playing exposes the stage")
	hud.set_status("Paused")
	_assert(not hints.visible, "Pause controls keep their own overlay")
	_assert(not hud.combo_plate.visible and not hud.judgment_label.visible, "Idle target has no popups")

	hud.update_score(1000, 1)
	hud.show_judgment("perfect", -13)
	_assert(hud.score_label.text == "1000" and not hud.combo_plate.visible, "First hit shows only the score and grade")
	_assert(hud.judgment_label.text == "Perfect" and hud.judgment_label.modulate.a == 1.0, "First frame shows the grade")
	_assert(hud.judgment_label.art.visible and hud.judgment_label.art.texture.region == Hud.ComicStyle.GRADES.Perfect, "Perfect uses its own lettering")
	var contact := hud.judgment_label.position
	hud._process(0.10)
	_assert(hud.judgment_label.position.y < contact.y, "Judgment lifts from its anchor")
	for count in range(2, 5):
		hud.update_score(count * 1000, count)
		_assert(not hud.combo_plate.visible, "First four hits keep the combo hidden")
	hud.update_score(5000, 5)
	var plate := hud.combo_plate
	_assert(plate.visible and plate.count == 5 and plate.milestone == 5, "Fifth hit introduces the anchored plate")
	var anchor := plate.position
	hud._process(1.0)
	_assert(plate.visible and not plate.animating() and not hud.is_processing(), "A held combo stays readable and stops redrawing")
	hud.update_score(5100, 5)
	_assert(plate.kick == 0.0, "A score-only update should not pulse the combo")
	hud.show_roll_count(3)
	_assert(not hud.judgment_label.art.visible and hud.judgment_label.self_modulate.a == 1.0, "Dynamic rolls restore live text")
	_assert(hud.judgment_label.text == "ROLL ×3" and hud.score_caption.text.contains("1.05"), "The roll count and current combo bonus should be readable separately")
	hud.update_score(5700, 6)
	hud.show_judgment("good", 60)
	_assert(plate.position == anchor and plate.kick == 1.0 and plate.count == 6, "The number pulses without moving its plate")
	_assert(hud.judgment_label.text == "Good" and not hud.judgment_label.flare, "Good replaces the perfect burst")
	_assert(hud.timing_label.visible and hud.timing_label.text == "LATE", "Positive errors indicate a late strike")
	hud.show_judgment("bad", -120)
	_assert(hud.timing_label.visible and hud.timing_label.text == "EARLY", "An early Bad replaces the previous direction")
	hud.show_roll_count(4)
	_assert(not hud.timing_label.visible, "A roll never inherits the last strike direction")
	hud.show_judgment("good", -60)
	hud.show_judgment("perfect", 20)
	_assert(not hud.timing_label.visible, "Perfect hits need no timing correction")
	for milestone in [10, 20, 40]:
		hud.update_score(1000 * milestone, milestone)
		_assert(plate.milestone == milestone and plate.stamp_left > 0.0, "Each tier gets its own celebration")
		hud._process(0.12)
		var remaining := plate.stamp_left
		hud.update_score(1000 * (milestone + 1), milestone + 1)
		_assert(plate.stamp_left == remaining and plate.milestone == milestone, "Dense hits keep counting while the milestone finishes")
	hud.update_score(41000, 0)
	_assert(hud.score_caption.text == "SCORE", "Breaking a streak clears the bonus displayed for the next hit")
	hud.show_judgment("miss")
	_assert(not hud.timing_label.visible, "A miss has no timing direction")
	_assert(plate.visible and plate.count == 41 and plate.break_left > 0.0 and plate.stamp_left == 0.0, "Breaking the streak briefly retains the last value")
	hud._process(0.5)
	_assert(not plate.visible and not hud.judgment_label.visible and not hud.is_processing(), "Broken streak and grade settle between phrases")
	hud.show_timing = true
	hud.show_judgment("good", 58)
	_assert(not hud.judgment_label.art.visible, "Artwork must not obscure diagnostic timing")
	_assert(hud.judgment_label.text.contains("+58 ms") and not hud.timing_label.visible, "Diagnostic mode shows milliseconds instead of a second hint")

	hud.update_gauge(59.9999)
	_assert(hud.gauge_label.text == "59%" and hud.clear_label.text == "CLEAR 60%", "The gauge must not round up to a premature clear")
	hud.update_gauge(60.0)
	_assert(hud.gauge_label.text == "60%" and hud.clear_label.text == "CLEARED!", "The clear marker changes at the threshold")
	hud.update_gauge(30.0)
	hud.update_gauge(24.0)
	_assert(hud.meter.value == 24.0 and hud.meter.trail_value > 24.0, "Gauge loss immediately exposes a trailing segment")
	for count in range(1, 5):
		hud.update_score(10000 + count * 1000, count)
		_assert(not hud.combo_plate.visible, "A broken streak must earn the popup again")
	hud.update_score(15000, 5)
	_assert(hud.combo_plate.visible and hud.combo_plate.count == 5, "The fifth new hit restores the popup")
	hud.reset_feedback()
	_assert(hud.gauge_label.text == "0%" and hud.clear_label.text == "CLEAR 60%", "Restart resets the clear marker")
	_assert(not hud.judgment_label.visible and not hud.combo_plate.visible and hud.meter.value == 0.0 and hud.meter.trail_value == 0.0 and hud.score_label.text == "0", "Restart clears popup, meter and score together")
	hud.set_gogo(true)
	_assert(hud.gogo_label.text == "GOGO", "Gogo can still be shown")
	hud.free()
	if failed_count == 0:
		print("PASS: Hud")
	quit(1 if failed_count else 0)

func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
