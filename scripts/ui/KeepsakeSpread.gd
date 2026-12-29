extends Control

signal closed

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Finds := preload("res://scripts/systems/TrailFinds.gd")
const Marks := preload("res://scripts/systems/HiddenCache.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")
const COLS := 3
const COUNT := 9

# In the pack these are closed boxes and bags. On paper, show what was inside.
const STUDIES := preload("res://assets/generated/foregrounds/keepsake_studies.png")
const CUTS := {
	"hidden_cache_entry_valley_upper": Rect2(8, 40, 300, 266),
	"hidden_cache_entry_observatory": Rect2(326, 12, 294, 299),
	"hidden_cache_glacier_lock": Rect2(633, 40, 295, 264),
	"glacier_high_route_patrol_cache": Rect2(948, 40, 299, 273),
	"hidden_cache_glacier_archive": Rect2(4, 337, 307, 279),
	"cirque_blue_core": Rect2(327, 325, 284, 290),
	"cirque_cloud_spurs": Rect2(636, 336, 285, 282),
	"hidden_cache_watchtower": Rect2(944, 321, 307, 302),
	"highland_survey_fieldbook": Rect2(17, 636, 287, 294),
	"highland_wind_trace": Rect2(326, 638, 273, 286),
	"well_vane_part": Rect2(658, 643, 259, 275),
	"hidden_cache_chain_memory": Rect2(937, 648, 313, 268),
	"underice_inspection_box": Rect2(21, 934, 271, 309),
	"foundry_third_impression": Rect2(328, 947, 280, 290),
	"foundry_return_chime": Rect2(633, 935, 286, 305),
	"well_lune_part": Rect2(942, 943, 302, 298),
}

var heading: Label
var leave: Button
var page: Control
var stamp: TextureRect
var title: Label
var letter: Label
var effects: Label
var counter: Label
var previous: Button
var next: Button
var marks: Array[Button] = []
var entries: Array[String] = []
var selected := 0


func _ready() -> void:
	name = "Keepsakes"
	_build()


func _build() -> void:
	page = Control.new()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(page)
	Book.bind(self, page)
	heading = Book.title(page, "山路拾遗", Rect2(95, 57, 490, 64), 42)
	Book.band(page, 131, 138, 542)
	for i in COUNT:
		var mark := Book.button(page, "", Rect2(0, 0, 144, 128), _choose.bind(i))
		mark.focus_entered.connect(_choose.bind(i))
		mark.mouse_entered.connect(mark.grab_focus)
		mark.draw.connect(_draw_mark.bind(mark, i))
		Book.image(mark, null, Rect2(29, 21, 86, 86))
		marks.append(mark)
	previous = _turn_button(204, -1)
	next = _turn_button(390, 1)
	counter = Book.label(page, "", Rect2(286, 568, 108, 53), 20, Book.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	title = Book.title(page, "", Rect2(690, 59, 499, 65), 40)
	stamp = Book.image(page, null, Rect2(800, 152, 280, 196))
	effects = Book.label(page, "", Rect2(685, 337, 510, 38), 19, Ink.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Book.band(page, 380, 775, 1105)
	letter = Book.paragraph(page, Rect2(715, 394, 450, 156), 22, Ink.IVORY, 4)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	leave = Book.button(page, "返回", Rect2(866, 567, 150, 55), closed.emit)


func _turn_button(x: float, direction: int) -> Button:
	var button := Book.button(page, "", Rect2(x, 567, 86, 55), _turn.bind(direction))
	var arrow := Book.image(button, Book.emblem(Book.ARROW), Rect2(25, 17, 36, 21))
	arrow.flip_h = direction < 0
	return button


func _draw_mark(button: Button, i: int) -> void:
	if selected % COUNT == i:
		var center := button.size / 2
		button.draw_arc(center, 57, 0, TAU, 64, Book.STITCH, 1.6, true)
		Book.lozenge(button, center + Vector2.DOWN * 57, 4, Ink.GOLD)


func open(found: Array[String]) -> void:
	if found.is_empty():
		return
	var old := entries[selected] if selected < entries.size() else ""
	entries = found
	selected = maxi(0, entries.find(old))
	show()
	_fill()


func _turn(direction: int) -> void:
	var target := selected - selected % COUNT + direction * COUNT
	if target >= 0 and target < entries.size():
		selected = target
		_fill()


func _fill() -> void:
	var top := selected - selected % COUNT
	var count := mini(entries.size() - top, COUNT)
	var rows := ceili(float(count) / COLS)
	for i in COUNT:
		var mark := marks[i]
		mark.visible = i < count
		if not mark.visible:
			continue
		@warning_ignore("integer_division")
		var row := i / COLS
		var columns := mini(COLS, count - row * COLS)
		var x := 340.0 + (i % COLS - (columns - 1) * 0.5) * 155
		var y := 348.0 + (row - (rows - 1) * 0.5) * 135
		mark.position = Vector2(x, y) - mark.size / 2
		_illustrate(mark.get_child(0), entries[top + i])
	previous.visible = top > 0
	next.visible = top + COUNT < entries.size()
	counter.visible = previous.visible or next.visible
	counter.text = "%d  /  %d" % [1 + floori(float(top) / COUNT), ceili(float(entries.size()) / COUNT)]
	_choose(selected % COUNT)
	marks[selected % COUNT].grab_focus()


func _choose(i: int) -> void:
	var index := selected - selected % COUNT + i
	if index < 0 or index >= entries.size() or not marks[i].visible:
		return
	selected = index
	var id := entries[selected]
	_describe(id)
	_illustrate(stamp, id)
	for mark in marks:
		mark.queue_redraw()


func _describe(id: String) -> void:
	var entry: Array = Finds.ITEMS[id]
	Ink.set_title(title, entry[1])
	letter.text = entry[2]
	var notes := PackedStringArray()
	var part := EquipmentManager.part_for_cache(id)
	if not part.is_empty():
		notes.append(part)
	if id in Marks._TRAIL_CACHE_IDS:
		var count := Marks.trail_count()
		notes.append(Marks.trail_label(count))
		if count >= Marks.EDGE_AT:
			notes.append(Marks.edge_effect())
		if GameManager.has_story_flag(Marks._BLONDE_SKIN_UNLOCK_FLAG):
			notes.append(Marks.HAIR)
	effects.text = "  ·  ".join(notes)
	effects.visible = not notes.is_empty()
	stamp.position.y = 130 if effects.visible else 152


func _illustrate(image: TextureRect, id: String) -> void:
	illustrate(image, id)


static func iron_icon() -> AtlasTexture:
	const Goods := preload("res://scripts/patrol/SideGoods.gd")
	var iron := AtlasTexture.new()
	iron.atlas = Goods.WIND
	iron.region = Goods.DETAIL[Goods.GEAR]
	iron.filter_clip = true
	return iron


static func study_icon(id: String) -> AtlasTexture:
	if id == "frost_iron":
		return iron_icon()
	if Finds.Relics.GOODS.has(id):
		return Finds.Relics.icon(Finds.Relics.GOODS[id][0])
	if not CUTS.has(id):
		return null
	var study := AtlasTexture.new()
	study.atlas = STUDIES
	study.region = CUTS[id]
	study.filter_clip = true
	return study


static func illustrate(image: TextureRect, id: String) -> void:
	image.material = null
	image.texture = study_icon(id)
	if image.texture:
		return
	# Use the exact region and cutout of the world prop, including the two compasses.
	var art: int = Finds.ITEMS[id][0]
	var prop := Finds.Hardware.new()
	prop.display(art)
	var region := AtlasTexture.new()
	region.atlas = prop.texture
	region.region = prop.region_rect
	region.filter_clip = true
	image.texture = region
	image.material = prop.material
	prop.free()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var step := KeybindManager.page_step(event)
	if step != 0:
		_turn(step)
	elif KeybindManager.panel_back(event):
		closed.emit()
	else:
		return
	get_viewport().set_input_as_handled()
