extends Control

signal chosen(zone: String)
signal dismissed
signal paper_requested

const Chart := preload("res://scripts/ui/MountainChart.gd")
const Ink := preload("res://scripts/ui/TrailChartInk.gd")
const Passes := preload("res://scripts/systems/KnownPasses.gd")
const BLOCKS := preload("res://assets/generated/foregrounds/peak_prints.webp")
const PLATES := {
	"TestMap": [0, Vector2(100, 362)],
	"GlacierMaze": [1, Vector2(359, 318)],
	"BlizzardHighlands": [2, Vector2(607, 297)],
	"IceCave": [3, Vector2(853, 267)],
	"SnowyPeak": [4, Vector2(1104, 237)],
	"ForestPost": [5, Vector2(175, 132)],
	"RimeWorks": [6, Vector2(411, 108)],
	"WindAbbey": [7, Vector2(628, 91)],
	"ChimeFault": [8, Vector2(840, 79)],
	"MoonTraverse": [9, Vector2(1087, 64)],
	"PackTraverse": [10, Vector2(411, 506)],
	"NorthTraverse": [11, Vector2(929, 465)]
}
var chart := Passes.new()
var selected := ""
var marks := {}
var _scale := 1.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func display() -> void:
	show()
	selected = GameManager.atlas_goal if chart.exits.has(GameManager.atlas_goal) else chart.here
	queue_redraw()


func _layout() -> void:
	marks.clear()
	if not PLATES.has(chart.here):
		return
	var extents := Rect2(PLATES[chart.here][1], Vector2.ZERO)
	for zone in chart.zones:
		extents = extents.expand(PLATES[zone][1])
	var available := (size - Vector2(48, 32)) / (extents.size + Vector2(184, 175))
	_scale = minf(1.42, minf(available.x, available.y))
	var offset := size * 0.5 - (extents.get_center() + Vector2.DOWN * 12) * _scale
	for zone in chart.zones:
		marks[zone] = offset + PLATES[zone][1] * _scale


func _draw() -> void:
	_layout()
	if marks.is_empty():
		return
	var path: Array = chart.paths.get(selected, [])
	var drawn := {}
	var threads: Array[Dictionary] = []
	for node in chart.network:
		for edge in node.exits:
			var a: String = node.id
			var b: String = edge.target_room
			if drawn.has(b + a):
				continue
			drawn[a + b] = true
			var cord := _thread(a, b)
			var lit: bool = path.has(a) and path.has(b) and absi(path.find(a) - path.find(b)) == 1
			threads.append({"cord": cord, "lit": lit})
	for item in threads:
		var line := Ink.PROFILE.curved(item.cord, 31)
		Ink.PROFILE.stroke(self, line, Ink.PROFILE.SHADE, 9)
		Ink.PROFILE.stroke(self, line, Chart.GOLD if item.lit else Color("#88aab9"), 4.0 if item.lit else 2.4)
	for zone in marks:
		_draw_station(zone, marks[zone], path)


# Leave the lower inscription clear. Near-vertical routes start at the
# shoulder of the engraving, not through its label or a transparent arch.
func _thread(a: String, b: String) -> PackedVector2Array:
	if marks[a].y > marks[b].y:
		return _thread(b, a)
	var top: Vector2 = marks[a]
	var base: Vector2 = marks[b]
	var radius := _scale * (72 if PLATES[a][0] < 5 else 58)
	var delta := base - top
	var side := -1 if delta.x < 0 else 1
	var slant := top.direction_to(base).orthogonal() * _scale * 17
	var start := top + top.direction_to(base) * radius * 0.52
	var end := base + base.direction_to(top) * _scale * (14.0 if b in ["PackTraverse", "NorthTraverse"] else 30.0)
	if delta.y > absf(delta.x) * 0.88:
		var reach := maxf(72, radius * 1.16)
		var tip := top + Vector2(side * radius * 0.56, radius * 0.37)
		var elbow := top + Vector2(side * reach, radius * 0.95)
		return PackedVector2Array(
			[tip, tip + Vector2(side * reach * 0.5, 9), elbow, Vector2(elbow.x, top.y + radius + 29), end]
		)
	return PackedVector2Array([start, start.lerp(end, 0.35) + slant, start.lerp(end, 0.74) - slant * 0.4, end])


func _draw_station(zone: String, center: Vector2, path: Array) -> void:
	var cell: int = PLATES[zone][0]
	var strong := zone == selected or zone == chart.here
	var tint := Color.WHITE if strong or path.has(zone) else Color("#b1c6d4")
	if zone != chart.here and not chart.exits.has(zone):
		tint = Color("#7a8794")
	var radius := _scale * (72 if cell < 5 else 58)
	var target := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	var region := Rect2(Vector2(cell % 4, floori(cell / 4.0)) * 362 + Vector2(2, 3), Vector2(356, 355))
	draw_texture_rect_region(BLOCKS, target, region, tint)
	var px := 21 if cell < 5 or strong else 18
	var font := SceneManager.get_ui_font()
	var title: String = GameManager.AREA_NAMES[zone]
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var at := Vector2(center.x - width * 0.5, center.y + radius + 14)
	draw_string_outline(font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 9, Ink.PROFILE.SHADE)
	draw_string(
		font, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Chart.GOLD if zone == selected else Ink.PROFILE.SNOW
	)
	if zone == selected:
		draw_line(at + Vector2(2, 7), at + Vector2(width - 2, 7), Chart.GOLD, 1.5, true)
	if zone == GameManager.atlas_goal:
		preload("res://scripts/ui/BookPin.gd").paint(self, center + Vector2(radius * 0.74, -radius * 0.36), 45)
	if zone == chart.here:
		Ink.rider(self, center + Vector2(-radius * 0.77, radius * 0.53), 1.0, 1.31)


func navigate(d: Vector2) -> void:
	if marks.is_empty():
		return
	var next := selected
	var best := INF
	for zone in marks:
		var rel: Vector2 = marks[zone] - marks[selected]
		if rel.dot(d) < rel.length() * 0.28 or rel.is_zero_approx():
			continue
		var cost := Chart.cursor_cost(rel, d)
		if cost < best:
			best = cost
			next = zone
	selected = next
	queue_redraw()


func _under(point: Vector2) -> String:
	for zone in marks:
		var size_ := _scale * (75.0 if PLATES[zone][0] < 5 else 62.0)
		if Rect2(marks[zone] - Vector2.ONE * size_, Vector2(size_ * 2, size_ * 2 + 24)).has_point(point):
			return zone
	return ""


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion:
		var found := _under(e.position)
		mouse_default_cursor_shape = (
			CURSOR_POINTING_HAND if found == chart.here or chart.exits.has(found) else CURSOR_ARROW
		)
		if not found.is_empty() and found != selected:
			selected = found
			queue_redraw()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			var found := _under(e.position)
			if not found.is_empty():
				chosen.emit(found)
		elif e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_RIGHT]:
			dismissed.emit()
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			paper_requested.emit()
		accept_event()
