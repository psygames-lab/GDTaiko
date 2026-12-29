extends RefCounted
class_name SongStage

const CONFIG_PATH := "user://song_stages.cfg"
const OPTIONS := ["auto", "rooftop", "parade", "noir"]


static func auto_for_chart(tja_path: String, genre: String) -> String:
	var tag := genre.strip_edges().to_lower().replace("-", " ").replace("_", " ")
	# A marching jazz band belongs on the parade route.
	for keyword in ["parade", "marching", "brass band", "fanfare", "carnival", "festival", "祭典", "庆典", "慶典", "巡游", "巡遊", "进行曲", "進行曲", "军乐", "軍樂", "铜管乐队", "銅管樂隊", "嘉年华", "嘉年華"]:
		if tag.contains(keyword):
			return "parade"
	if tag == "march":
		return "parade"
	for keyword in ["jazz", "blues", "swing", "bebop", "noir", "爵士", "蓝调", "藍調", "布鲁斯", "布魯斯", "摇摆乐", "搖擺樂"]:
		if tag.contains(keyword):
			return "noir"
	if tag == "rooftop" or tja_path.is_empty():
		return "rooftop"
	# All charts in a song folder share a stage, even if the library moves.
	var folder := tja_path.replace("\\", "/").simplify_path().get_base_dir().get_file().to_lower()
	return OPTIONS[1 + folder.hash() % (OPTIONS.size() - 1)]


static func resolve(genre: String) -> String:
	return auto_for_chart("", genre)


static func get_override(tja_path: String, config_path: String = CONFIG_PATH) -> String:
	var config := ConfigFile.new()
	if tja_path.is_empty() or not FileAccess.file_exists(config_path) or config.load(config_path) != OK:
		return "auto"
	var value := str(config.get_value("songs", _song_key(tja_path), "auto"))
	return value if value in OPTIONS else "auto"


static func set_override(tja_path: String, stage_id: String, config_path: String = CONFIG_PATH) -> Error:
	if tja_path.is_empty() or stage_id not in OPTIONS:
		return ERR_INVALID_PARAMETER
	var config := ConfigFile.new()
	if FileAccess.file_exists(config_path):
		var error := config.load(config_path)
		if error != OK:
			return error
	var key := _song_key(tja_path)
	if stage_id == "auto":
		if not config.has_section_key("songs", key):
			return OK
		config.erase_section_key("songs", key)
	else:
		config.set_value("songs", key, stage_id)
	return config.save(config_path)


static func _song_key(tja_path: String) -> String:
	return ProjectSettings.localize_path(tja_path.replace("\\", "/").simplify_path()).get_base_dir().sha256_text()


static func resolve_for_chart(tja_path: String, genre: String, config_path: String = CONFIG_PATH) -> String:
	var choice := get_override(tja_path, config_path)
	return auto_for_chart(tja_path, genre) if choice == "auto" else choice


static func load_texture(stage_id: String) -> Texture2D:
	var path := "res://assets/stages/%s.jpg" % stage_id
	if ResourceLoader.exists(path):
		var imported := ResourceLoader.load(path) as Texture2D
		if imported != null:
			return imported
	if not FileAccess.file_exists(path):
		return null
	var image := Image.load_from_file(path)
	if image == null or image.is_empty():
		return null
	var texture := ImageTexture.create_from_image(image)
	texture.resource_path = path
	return texture
