extends SceneTree

const Jackets := preload("res://scripts/ui/song_jackets.gd")
const Entry := preload("res://scripts/song/song_entry.gd")


func _init() -> void:
	var song := Entry.new()
	var regions := {}
	for title: String in Jackets.SLEEVES:
		song.title = title
		var jacket := Jackets.texture_for(song) as AtlasTexture
		if jacket == null or not Rect2(Vector2.ZERO, jacket.atlas.get_size()).encloses(jacket.region):
			push_error("Missing sleeve for " + title)
			quit(1)
			return
		regions[jacket.region.position] = true
		song.title += " · 新经验谱"
		if jacket.region != (Jackets.texture_for(song) as AtlasTexture).region:
			push_error("Chart revision changed the recording's cover")
			quit(1)
			return
	if regions.size() != 9:
		push_error("Expected nine distinct original record sleeves")
		quit(1)
		return
	song.title = "A newly imported song"
	var first := Jackets.texture_for(song) as AtlasTexture
	var second := Jackets.texture_for(song) as AtlasTexture
	if first == null or second == null or first.region != second.region:
		push_error("An unknown song must have a stable jacket")
		quit(1)
		return
	song.cover_path = "res://assets/stages/noir.jpg"
	if Jackets.texture_for(song).resource_path != song.cover_path:
		push_error("Song-folder art must take precedence")
		quit(1)
		return
	print("PASS: Song jackets")
	quit(0)
