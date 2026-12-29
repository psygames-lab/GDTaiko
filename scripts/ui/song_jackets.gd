extends RefCounted

const Entry := preload("res://scripts/song/song_entry.gd")
const SHEET_PATH := "res://assets/jackets/comic_sleeves.webp"
# Chart revisions in the current library append " · ..." to the recording title.
const SLEEVES := {
	"紅色高跟鞋 - 蔡健雅": 0,
	"若月亮沒來": 1,
	"夜空中最亮的星 - 逃跑計劃": 2,
	"那天下雨了": 3,
	"eminem - stan (long version) ft. dido": 4,
	"stan (long version) - eminem ft. dido": 4,
	"愛要坦蕩蕩": 5,
	"cityscape": 6,
	"gdtaiko sample": 7,
	"隔壁老樊 - 紅色高跟鞋": 8,
	"紅色高跟鞋 - 隔壁老樊": 8,
}


static func texture_for(song: Entry) -> Texture2D:
	if song == null:
		return null
	if not song.cover_path.is_empty():
		if ResourceLoader.exists(song.cover_path):
			var imported := ResourceLoader.load(song.cover_path) as Texture2D
			if imported != null:
				return imported
		if FileAccess.file_exists(song.cover_path):
			var image := Image.load_from_file(song.cover_path)
			if image != null and not image.is_empty():
				return ImageTexture.create_from_image(image)

	var sheet := load(SHEET_PATH) as Texture2D
	var title := song.title.get_slice(" · ", 0).strip_edges().to_lower()
	var cell: int = SLEEVES.get(title, title.hash() % 9)
	var cell_size := sheet.get_size() / 3.0
	var jacket := AtlasTexture.new()
	jacket.atlas = sheet
	@warning_ignore("integer_division")
	jacket.region = Rect2(Vector2(cell % 3, cell / 3) * cell_size, cell_size)
	jacket.filter_clip = true
	return jacket
