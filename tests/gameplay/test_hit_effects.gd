extends SceneTree

const HitEffectsScript := preload("res://scripts/gameplay/hit_effects.gd")
var failed_count := 0

func _init() -> void:
	_run.call_deferred()

func _run() -> void:
	var fx := HitEffectsScript.new()
	get_root().add_child(fx)
	var target := Vector2(260, 292)
	fx.stage_id = "noir"
	fx.spawn_hit(target, "perfect", "don")
	var don := fx.effects.back() as HitEffectsScript.Impact
	_assert(don.position == target and don.modulate.a == 1.0, "Start at full strength on the target")
	_assert(don.stage_id == "noir" and not don.rim, "Center stamp uses the active stage")
	_assert(fx.z_index < 2 and fx.z_index > 0, "Bursts stay between the target and approaching notes")
	_assert(don.center_radius(0.19) < don.center_radius(0.0) and don.center_radius(0.60) > don.center_radius(0.0), "Center punch compresses and rebounds")
	fx.stage_id = "parade"
	fx.spawn_hit(target, "good", "big_ka")
	var ka := fx.effects.back() as HitEffectsScript.Impact
	_assert(ka.stage_id == "parade" and ka.rim and ka.scale.x > don.scale.x, "Big rim hits use a larger rim burst")
	_assert(don.modulate.a < 0.25 and ka.modulate.a == 1.0, "The latest rapid hit owns the contact point")
	fx.spawn_hit(target, "bad", "ka")
	fx.spawn_miss(target)
	for i in 20:
		fx.spawn_roll(target, "ka")
	_assert(fx.get_child_count() == fx.MAX_VISIBLE, "Dense rolls have a bounded number of drawing nodes")
	var tick := fx.effects.back() as HitEffectsScript.Impact
	_assert(tick.judgment == "roll" and tick.rim, "Roll tick follows the drum input")
	fx.spawn_roll(target, "don", true)
	var pop := fx.effects.back() as HitEffectsScript.Impact
	_assert(pop.judgment == "pop" and pop.duration > tick.duration, "Balloon pop outlasts a roll tick")
	fx._process(0.012)
	_assert(pop.age == 0.0 and pop.modulate.a == 1.0, "The impact has one full-strength draw")
	fx._process(0.08)
	_assert(pop.modulate.a < 1.0 and pop.modulate.a > 0.0, "Afterglow decays")
	fx._process(0.25)
	_assert(fx.effects.is_empty() and not fx.is_processing(), "Expired effects release idle processing")
	fx.spawn_miss(target)
	fx.clear_effects()
	_assert(fx.effects.is_empty() and not fx.is_processing(), "Restart clears feedback immediately")
	fx.free()
	if failed_count == 0:
		print("PASS: HitEffects")
	quit(1 if failed_count else 0)

func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
