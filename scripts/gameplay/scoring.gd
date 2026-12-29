extends RefCounted
class_name Scoring

var score := 0
var combo := 0
var max_combo := 0
var perfects := 0
var goods := 0
var bads := 0
var misses := 0
var roll_hits := 0
var balloons_cleared := 0
var gogo_active := false


func reset() -> void:
	score = 0
	combo = 0
	max_combo = 0
	perfects = 0
	goods = 0
	bads = 0
	misses = 0
	roll_hits = 0
	balloons_cleared = 0
	gogo_active = false


func apply_judgment(judgment: String, note_kind: String = "") -> void:
	match judgment:
		"perfect":
			perfects += 1
		"good":
			goods += 1
		"bad":
			bads += 1
			combo = 0
		"miss":
			misses += 1
			combo = 0
			return
		_:
			return
	var bonus := combo_multiplier(combo) * (1.2 if gogo_active else 1.0)
	score += roundi(base_points(judgment) * note_weight(note_kind) * bonus)
	if judgment != "bad":
		combo += 1
		max_combo = maxi(max_combo, combo)


func apply_roll_hit() -> void:
	roll_hits += 1
	score += roundi(100 * combo_multiplier(combo))
	if combo > 0:
		combo += 1
		max_combo = maxi(max_combo, combo)


func apply_balloon_hit() -> void:
	roll_hits += 1
	score += 100


func apply_balloon_clear() -> void:
	balloons_cleared += 1
	score += 5000


func set_gogo(active: bool) -> void:
	gogo_active = active


static func combo_multiplier(prior_combo: int) -> float:
	return 1.0 + clampi(prior_combo, 0, 50) * 0.01


static func base_points(judgment: String) -> int:
	match judgment:
		"perfect":
			return 1000
		"good":
			return 600
		"bad":
			return 100
	return 0


static func note_weight(note_kind: String) -> int:
	if note_kind == "big_don" or note_kind == "big_ka":
		return 2
	return 1
