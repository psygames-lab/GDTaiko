extends SceneTree

const Stage := preload("res://scripts/theme/song_stage.gd")
const Parser := preload("res://scripts/chart/tja_parser.gd")


func _init() -> void:
	var cases := {
		"": "rooftop", "Generated": "rooftop", "华语流行": "rooftop",
		"  BIG BAND JAZZ ": "noir", "现代藍調": "noir", "中国爵士": "noir",
		"Marching-band jazz": "parade", "行进铜管乐队": "parade", "嘉年華": "parade", "Festival": "parade", "庆典": "parade",
	}
	var courses := Parser.parse_courses_text("TITLE:Stage test\nGENRE:Blues\nCOURSE:Easy\n#START\n1,\n#END\nCOURSE:Oni\nGENRE:巡游\n#START\n2,\n#END")
	for genre: String in cases:
		if Stage.resolve(genre) != cases[genre]:
			push_error("Unexpected stage for GENRE '%s'" % genre)
			quit(1)
			return
	if courses.size() != 2 or Stage.resolve(courses[0].metadata.get("GENRE", "")) != "noir" or Stage.resolve(courses[1].metadata.get("GENRE", "")) != "parade":
		push_error("Stage must follow the selected course's genre")
		quit(1)
		return
	var seen := {}
	for folder in ["luna", "ember", "copper", "echo", "bass", "tempo", "orbit", "keys"]:
		var path := "res://local_songs/%s/hard.tja" % folder
		var assigned := Stage.auto_for_chart(path, "Generated")
		if assigned != Stage.auto_for_chart("user://songs/%s/other.tja" % folder, ""):
			push_error("Stage changed across courses or library roots for " + folder)
			quit(1)
			return
		seen[assigned] = true
	if seen.size() != 3 or seen.has("auto"):
		push_error("Untagged songs must reach all three playable stages")
		quit(1)
		return
	var config := "user://stage_test_%d.cfg" % Time.get_ticks_usec()
	var path := "res://songs/example/normal.tja"
	var auto := Stage.auto_for_chart(path, "Generated")
	var override_stage := "noir" if auto != "noir" else "parade"
	Stage.set_override(path, override_stage, config)
	var manual := Stage.resolve_for_chart("res://songs/example/easy.tja", "Generated", config)
	Stage.set_override(path, "auto", config)
	var restored := Stage.resolve_for_chart(path, "Generated", config)
	DirAccess.remove_absolute(config)
	if manual != override_stage or restored != auto:
		push_error("Per-song manual preference must override and restore Auto")
		quit(1)
		return
	print("PASS: SongStage (genre tags, deterministic stage variety and overrides)")
	quit(0)
