extends RefCounted

const LETTERING := preload("res://assets/fonts/Bangers-Regular.ttf")
const MENU_INK := preload("res://assets/ui/menu_ink.png")
const BEAT_INK := preload("res://assets/ui/beat_ink.png")
const STAGE_INK := preload("res://assets/ui/stage_ink.png")
const INK_CUT := preload("res://scripts/ui/ink_cut.gdshader")
const LOGO := Rect2(0, 0, 1024, 473)
const PLAY := Rect2(0, 532, 1024, 370)
const OPTIONS := Rect2(18, 937, 991, 327)
const QUIT := Rect2(42, 1278, 948, 258)
const PAINT := Rect2(0, 734, 624, 230)
const TAPE := Rect2(637, 734, 617, 224)
const PAUSE := Rect2(10, 980, 272, 274)
const ARROW := Rect2(283, 1002, 328, 244)
const GRADES := {
	"Perfect": Rect2(0, 0, 635, 365),
	"Good": Rect2(650, 18, 604, 345),
	"Bad": Rect2(12, 380, 610, 337),
	"Miss": Rect2(642, 379, 612, 335),
}
const DON_KEY := Rect2(625, 984, 316, 270)
const KA_KEY := Rect2(942, 984, 312, 270)
const SONG_SELECT := Rect2(0, 12, 1254, 336)
const START := Rect2(0, 350, 599, 303)
const PAUSED := Rect2(600, 375, 654, 292)
const CLEAR := Rect2(12, 689, 583, 308)
const FAILED := Rect2(609, 684, 645, 295)
const INK := Color("#191722")
const PAPER := Color("#fff1ce")
const GOLD := Color("#ffc64c")
const PINK := Color("#f65984")
const BLUE := Color("#54c6dc")


static func display_font() -> Font:
	return LETTERING


static func ink_cut(node: Control, lean: float, stroke: float, paper := false) -> void:
	var cut := ShaderMaterial.new()
	cut.shader = INK_CUT
	cut.set_shader_parameter("extent", node.size)
	cut.set_shader_parameter("lean", lean)
	cut.set_shader_parameter("stroke", stroke)
	cut.set_shader_parameter("paper", paper)
	node.material = cut


static func cutout(sheet: Texture2D, region: Rect2) -> AtlasTexture:
	var art := AtlasTexture.new()
	art.atlas = sheet
	art.region = region
	art.filter_clip = true
	return art


static func sticker(sheet: Texture2D, region: Rect2, bounds: Rect2) -> TextureRect:
	var art := TextureRect.new()
	art.texture = cutout(sheet, region)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.position = bounds.position
	art.size = bounds.size
	return art


static func strip(region: Rect2, sheet: Texture2D = BEAT_INK) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = sheet
	style.region_rect = region
	return style


static func box(fill: Color, edge: Color = INK, width: int = 3) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.content_margin_left = 14
	style.content_margin_right = 14
	return style


static func button(node: Button, primary: bool = false) -> void:
	node.add_theme_font_override("font", LETTERING)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		node.add_theme_color_override(state, INK)
	var normal := strip(PAINT if primary else TAPE)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	var pressed := strip(PAINT)
	pressed.modulate_color = Color("#ff946c")
	_button_states(node, normal, pressed)


static func sticker_button(node: Button, caption: String, sheet: Texture2D, region: Rect2) -> void:
	node.accessibility_name = caption
	node.text = ""
	var normal := strip(region, sheet)
	var pressed := normal.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color("#ffdbba")
	_button_states(node, normal, pressed)


static func _button_states(node: Button, normal: StyleBoxTexture, pressed: StyleBoxTexture) -> void:
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	node.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxTexture
	hover.set_expand_margin_all(3)
	hover.modulate_color = Color(1.12, 1.12, 1.12)
	node.add_theme_stylebox_override("hover", hover)
	pressed.set_expand_margin_all(-2)
	node.add_theme_stylebox_override("pressed", pressed)
	node.add_theme_stylebox_override("hover_pressed", pressed)
	var disabled := normal.duplicate() as StyleBoxTexture
	disabled.modulate_color = Color(0.65, 0.65, 0.65, 0.55)
	node.add_theme_stylebox_override("disabled", disabled)
	node.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if node.focus_mode == Control.FOCUS_NONE:
		return
	var cursor := sticker(BEAT_INK, ARROW, Rect2(-27, -14, 36, 27))
	cursor.name = "FocusArrow"
	node.add_child(cursor)
	cursor.anchor_top = 0.5
	cursor.anchor_bottom = 0.5
	cursor.offset_top = -14
	cursor.offset_bottom = 13
	cursor.hide()
	node.focus_entered.connect(cursor.show)
	node.focus_exited.connect(cursor.hide)
