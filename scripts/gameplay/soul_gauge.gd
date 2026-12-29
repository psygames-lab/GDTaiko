extends RefCounted
class_name SoulGauge

const Scoring := preload("res://scripts/gameplay/scoring.gd")
const ROLL_TAPS_PER_SECOND := 4.0
const CLEAR_THRESHOLD := 60.0
const GRADE_CREDIT := {"perfect": 1.0, "good": 0.90, "bad": 0.10}

var value := 0.0
var _target_points := 0
var _earned_points := 0
var _normal_budgets: Dictionary[String, int] = {}
var _long_targets: Dictionary[String, int] = {}
var _long_hits: Dictionary[String, int] = {}


func configure(notes: Array) -> void:
	_normal_budgets.clear()
	_long_targets.clear()
	_target_points = 0
	reset()
	var normal_index := 0
	for note: Dictionary in notes:
		var id := String(note["id"])
		var kind := String(note.get("kind", note.get("lane", "")))
		var target_hits := 0
		match kind:
			"roll_start", "roll_big_start":
				target_hits = maxi(1, ceili(float(note.get("duration_sec", 0.0)) * ROLL_TAPS_PER_SECOND))
			"balloon_start", "special_balloon_start":
				target_hits = maxi(1, int(note.get("required_hits", 1)))
		if target_hits > 0:
			_long_targets[id] = target_hits
			_target_points += Scoring.base_points("perfect")
		else:
			var budget := _perfect_budget(kind, normal_index)
			_normal_budgets[id] = budget
			_target_points += budget
			normal_index += 1


func reset() -> void:
	value = 0.0
	_earned_points = 0
	_long_hits.clear()


func apply_judgment(judgment: String, note_kind: String, prior_combo: int, note_id: String) -> void:
	var quality: float = GRADE_CREDIT.get(judgment, 0.0)
	if quality == 0.0 or not _normal_budgets.has(note_id):
		return
	# Yellow-roll taps can raise the scoring multiplier ahead of the perfect
	# normal-note streak. Each note can still only fill its own slice of the meter.
	var available := _perfect_budget(note_kind, 0 if judgment == "bad" else prior_combo)
	_add_points(roundi(quality * mini(available, _normal_budgets[note_id])))


static func _perfect_budget(kind: String, prior_combo: int) -> int:
	# The meter gives most of the credit for the hit itself. Its streak bonus tops out at 15%.
	var multiplier := lerpf(1.0, Scoring.combo_multiplier(prior_combo), 0.30)
	return roundi(Scoring.base_points("perfect") * Scoring.note_weight(kind) * multiplier)


func apply_long_hit(note_id: String) -> void:
	var target: int = _long_targets.get(note_id, 0)
	var hits: int = _long_hits.get(note_id, 0)
	if hits >= target:
		return
	_long_hits[note_id] = hits + 1
	# Difference of cumulative rounded shares awards the exact budget on the final tap.
	var budget := float(Scoring.base_points("perfect"))
	_add_points(roundi(budget * (hits + 1) / target) - roundi(budget * hits / target))


func _add_points(points: int) -> void:
	_earned_points = mini(_earned_points + points, _target_points)
	value = 100.0 * _earned_points / _target_points


func is_clear() -> bool:
	return value >= CLEAR_THRESHOLD
