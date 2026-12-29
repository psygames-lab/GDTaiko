extends SceneTree

const SoulGauge := preload("res://scripts/gameplay/soul_gauge.gd")
const TjaParser := preload("res://scripts/chart/tja_parser.gd")

var failed_count := 0


func _init() -> void:
	_test_full_chart_and_combo()
	_test_clear_balance()
	_test_long_note_budget()
	_test_sample_and_empty_chart()
	if failed_count == 0:
		print("PASS: SoulGauge")
	quit(0 if failed_count == 0 else 1)


func _test_full_chart_and_combo() -> void:
	var notes: Array[Dictionary] = []
	for i in 240:
		notes.append({"id": str(i), "kind": "don"})
	var gauge := SoulGauge.new()
	gauge.configure(notes)
	var first_gain := 0.0
	for i in notes.size():
		var before := gauge.value
		gauge.apply_judgment("perfect", "don", i, str(i))
		if i == 0:
			first_gain = gauge.value
		if i == 49:
			_assert(gauge.value < 25.0 and not gauge.is_clear(), "50 perfects in a 240-note chart should fill less than a quarter")
		if i == 50:
			_assert(is_equal_approx(gauge.value - before, first_gain * 1.15), "A sustained combo should fill faster per note")
		if i == 238:
			_assert(gauge.value < 100.0, "The final note must still matter")
	_assert(gauge.value == 100.0 and gauge.is_clear(), "A full perfect streak reaches exactly 100")
	gauge.configure(notes)
	for i in 60:
		gauge.apply_judgment("perfect", "don", i, str(i))
	var before_miss := gauge.value
	gauge.apply_judgment("miss", "don", 60, "60")
	_assert(gauge.value == before_miss, "A miss retains all prior gauge progress")
	gauge.apply_judgment("perfect", "don", 0, "61")
	_assert(is_equal_approx(gauge.value - before_miss, first_gain), "The first hit after a break earns the base gain")
	gauge.apply_judgment("bad", "don", 50, "62")
	_assert(is_equal_approx(gauge.value - before_miss, first_gain * 1.1), "Bad adds base credit without a streak bonus")


func _test_clear_balance() -> void:
	var gauge := SoulGauge.new()
	var chart := TjaParser.parse_file("res://tests/fixtures/tja/clear_balance.tja")
	for hits_per_five in [4, 2]:
		gauge.configure(chart.notes)
		var combo := 0
		for i in chart.notes.size():
			var hit: bool = i % 5 < hits_per_five
			var note: Dictionary = chart.notes[i]
			gauge.apply_judgment("good" if hit else "miss", note.kind, combo, note.id)
			combo = combo + 1 if hit else 0
		_assert(gauge.is_clear() == (hits_per_five == 4), "Eight Good and two misses should clear; four Good and six misses should fail")
	gauge.value = 59.99
	_assert(not gauge.is_clear(), "The player must reach the pass mark")
	gauge.value = 60.0
	_assert(gauge.is_clear(), "Reaching the displayed 60% gate must clear")


func _test_long_note_budget() -> void:
	var gauge := SoulGauge.new()
	gauge.configure([{"id": "r", "kind": "roll_big_start", "duration_sec": 1.0}, {"id": "b", "kind": "special_balloon_start", "required_hits": 3}])
	gauge.apply_long_hit("r")
	_assert(gauge.value == 12.5, "One second of yellow roll has four gauge steps")
	for i in 200:
		gauge.apply_long_hit("r")
	_assert(gauge.value == 50.0, "A roll cannot spend another note's budget")
	for i in 3:
		gauge.apply_long_hit("b")
	_assert(gauge.value == 100.0, "A chart made of long notes can reach full gauge")
	gauge.reset()
	gauge.apply_long_hit("r")
	_assert(gauge.value == 12.5, "Restart clears per-roll credit")
	gauge.configure([{"id": "big", "kind": "big_ka"}, {"id": "small", "kind": "don"}])
	gauge.apply_judgment("perfect", "big_ka", 50, "big")
	_assert(is_equal_approx(gauge.value, 100.0 * 2000 / 3003), "A roll-boosted combo cannot spend future note budgets")
	gauge.apply_judgment("good", "don", 1, "small")
	_assert(is_equal_approx(gauge.value, 100.0 * 2903 / 3003), "Big notes weigh twice and Good earns partial credit")
	gauge.reset()
	gauge.apply_judgment("good", "big_ka", 50, "big")
	_assert(is_equal_approx(gauge.value, 100.0 * 1800 / 3003), "Even a roll-boosted Good receives at most 90% of the note's budget")


func _test_sample_and_empty_chart() -> void:
	var gauge := SoulGauge.new()
	var sample = TjaParser.parse_file("res://assets/sample/sample.tja")
	gauge.configure(sample.notes)
	for i in sample.notes.size():
		var note: Dictionary = sample.notes[i]
		gauge.apply_judgment("perfect", note.kind, i, note.id)
	_assert(gauge.value == 100.0, "All perfect hits clear even the short bundled sample")
	gauge.configure([])
	gauge.apply_judgment("miss", "don", 0, "")
	gauge.apply_long_hit("missing_roll")
	_assert(gauge.value == 0.0 and not gauge.is_clear(), "Empty charts start at zero and cannot earn gauge")


func _assert(condition: bool, message: String) -> void:
	if not condition:
		failed_count += 1
		push_error("ASSERTION FAILED: " + message)
