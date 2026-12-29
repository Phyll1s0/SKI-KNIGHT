extends Control

signal return_to_notes
signal turn(step: int)

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Press := preload("res://scripts/ui/Letterpress.gd")
const Notes := preload("res://scripts/systems/SnowNotes.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const ATLAS := "res://assets/generated/terrain/snowfield_plates.webp"
const ART := {
	"powder": {"cell": Vector2(0, 0), "grade": Land.NARROW},
	"track": {"cell": Vector2(1, 0), "grade": Land.SHELF},
	"ice": {"cell": Vector2(2, 0), "grade": Land.SLIP},
	"thin_ice": {"cell": Vector2(3, 0), "grade": Land.MEADOW},
	"wind": {"cell": Vector2(0, 1), "grade": Land.SWITCH},
	"scree": {"cell": Vector2(1, 1), "grade": Land.KNEE},
	"slush": {"cell": Vector2(2, 1), "grade": Land.TROUGH},
	"cornice": {"cell": Vector2(3, 1), "grade": Land.NEEDLE},
}

var _painting: TextureRect
var _site: Label
var _title: Label
var _opening: Label
var _notes: Array[Label] = []
var _previous: Button
var _next: Button
var _back: Button
var _kind := ""


func _ready() -> void:
	size = Book.SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	# The wash takes 519 x 227 print coordinates. Scale the impression, not
	# its source region, to keep the entire square woodcut on the page.
	_painting = Book.image(self, null, Rect2(123, 83, 519, 227))
	_painting.scale = Vector2(432, 432) / _painting.size
	_painting.stretch_mode = TextureRect.STRETCH_SCALE
	_painting.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	_painting.material = wash
	_site = Book.label(self, "", Rect2(326, 524, 220, 46), 20, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	_site.max_lines_visible = 1
	_site.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title = Book.title(self, "", Rect2(701, 0, 484, 80), 50)
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_opening = Book.paragraph(self, Rect2(710, 0, 466, 108), 25, Book.INK.IVORY, 3)
	_opening.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for i in 2:
		var note := Book.paragraph(self, Rect2(721, 0, 444, 76), 21, Book.TEAL, 2)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_notes.append(note)
	_previous = Book.button(self, "〈", Rect2(78, 589, 84, 54), turn.emit.bind(-1))
	_next = Book.button(self, "〉", Rect2(1118, 589, 84, 54), turn.emit.bind(1))
	_back = Book.button(self, "手记", Rect2(878, 589, 130, 54), return_to_notes.emit)
	_previous.tooltip_text = "上一页"
	_next.tooltip_text = "下一页"
	for button in [_previous, _next, _back]:
		button.focus_mode = FOCUS_NONE
	hide()


func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready() and is_visible_in_tree():
		present()


func _plate() -> AtlasTexture:
	var plate := AtlasTexture.new()
	plate.atlas = load(ATLAS)
	var cell := plate.atlas.get_size() / Vector2(4, 2)
	plate.region = Rect2(ART[_kind].cell * cell, cell).grow(-3)
	plate.filter_clip = true
	return plate


func present(step := 0) -> bool:
	var snow := StoryLogManager.snow_notes
	var order := snow.pages.keys()
	var index := maxi(0, order.find(snow.bookmark)) + step
	if index < 0 or index >= order.size():
		return false
	_kind = order[index]
	snow.bookmark = _kind
	_previous.visible = index > 0
	_next.visible = index + 1 < order.size()
	_painting.texture = _plate()
	_site.text = tr(snow.pages[_kind].site)
	var after := snow.postscripts(_kind)
	var top := 204.0 - 40 * after.size()
	_title.position.y = top
	Book.INK.set_title(_title, tr(Notes.LEAVES[_kind].title))
	_opening.position.y = top + 102
	_opening.text = Press.compose(snow.opening(_kind), SceneManager.get_ui_font(), 25, _opening.size.x)
	for i in _notes.size():
		var note := _notes[i]
		note.visible = i < after.size()
		note.position.y = top + 238 + 78 * i
		note.text = Press.compose(after[i], SceneManager.get_ui_font(), 21, note.size.x) if note.visible else ""
	show()
	queue_redraw()
	return true


func _draw() -> void:
	if _kind.is_empty():
		return
	var y := _title.position.y + 92
	Book.rule(self, Vector2(810, y), Vector2(1076, y))
	if _notes[0].visible:
		Book.lozenge(self, Vector2(943, y + 132), 4, Book.INK.GOLD)
	# Trace the same softened grades as the trail, twice, like two ski edges.
	var ridge := PackedVector2Array([Vector2.ZERO])
	var width := Land.grade(ridge, ART[_kind].grade, false)
	var start := _painting.position.x + 8
	var site_width := SceneManager.get_ui_font().get_string_size(_site.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var span := _site.get_rect().end.x - minf(site_width, _site.size.x) - 26 - start
	var path := PackedVector2Array()
	for p in ridge:
		path.append(Vector2(start + span * p.x / width, _site.get_rect().get_center().y + p.y * 0.072))
	draw_polyline(path, Book.STITCH, 1.4, true)
	draw_set_transform(Vector2(0, 5))
	draw_polyline(path, Book.STITCH, 1.0, true)
	draw_set_transform(Vector2.ZERO)
