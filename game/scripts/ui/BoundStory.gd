extends Control

signal return_to_notes
signal turn(step: int)

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Story := preload("res://scripts/systems/BellChronicle.gd")
const Ink := Book.INK
const Index := preload("res://scripts/ui/ChronicleIndex.gd")
const COLOPHON := 6
const Print := preload("res://scripts/ui/Letterpress.gd")

var _act: Label
var _title: Label
var _painting: TextureRect
var _left: Print
var _right: Print
var _previous: Button
var _next: Button
var _close: Button
var _seal: Label
var _episode := -1


func _ready() -> void:
	size = Book.SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	_painting = Book.image(self, null, Rect2(80, 85, 519, 227))
	_painting.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	_painting.material = wash
	_act = Book.label(self, "", Rect2(86, 322, 503, 40), 21, Ink.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_left = Print.new()
	add_child(_left)
	_title = Index.heading(self, "", Rect2(707, 99, 478, 78), 44)
	Book.band(self, 196, 787, 1098)
	_right = Print.new()
	add_child(_right)
	_seal = Book.label(self, "", Rect2(800, 552, 354, 36), 19, Book.TEAL, HORIZONTAL_ALIGNMENT_RIGHT)
	_previous = Book.button(self, "〈", Rect2(78, 589, 84, 54), turn.emit.bind(-1))
	_previous.tooltip_text = "上一章"
	_next = Book.button(self, "〉", Rect2(1118, 589, 84, 54), turn.emit.bind(1))
	_next.tooltip_text = "下一章"
	_close = Book.button(self, "手记", Rect2(878, 589, 130, 54), return_to_notes.emit)
	for button in [_previous, _next, _close]:
		button.focus_mode = FOCUS_NONE


func present(volume: int) -> void:
	var last := volume == COLOPHON
	if last and not Story.complete() or not last and not Story.ready(volume):
		return
	_episode = volume
	var chapter: Dictionary = Story.VOLUMES[mini(volume, 5)]
	var story: Array = Story.COLOPHON if last else chapter.letters
	_act.text = "卷底    ·    旧练习册" if last else "回铃    /    " + Story.NUMERALS[volume]
	Ink.set_title(_title, "折角里的回执" if last else chapter.title)
	_painting.texture = (
		load("res://assets/generated/backgrounds/foothill_reunion.webp")
		if last
		else Story.illustration(volume)
	)
	# Leave more of the leaf to long letters without shrinking their type.
	_painting.size.y = 227
	_act.position.y = 322
	_column(_left, story[0], Rect2(106, 366, 469, 220))
	_column(_right, story[1], Rect2(722, 223, 445, 324))
	if _left.pages.size() > 1:
		_painting.size.y = 181
		_act.position.y = 276
		_column(_left, story[0], Rect2(85, 320, 510, 266))
	if _right.pages.size() > 1:
		_right.typeset(story[1], Rect2(722, 223, 445, 324), 20)
	_previous.disabled = not available(volume - 1)
	_next.disabled = not available(volume + 1)
	_seal.text = "回铃手记    ·    完" if last else chapter.area
	show()


func _column(column: Print, text: String, area: Rect2) -> void:
	for px in [24, 23, 22]:
		column.typeset(text, area, px)
		if column.pages.size() == 1:
			return


func available(volume: int) -> bool:
	return Story.complete() if volume == COLOPHON else Story.ready(volume)
