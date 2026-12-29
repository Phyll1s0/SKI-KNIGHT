extends Control

# A bought survey is a tracing, not ink. It has no room names, coordinates
# on snow, travel destinations, requirements, or player-owned bookmarks.
const Rolls := preload("res://scripts/systems/SurveyRolls.gd")
const Chart := preload("res://scripts/ui/MountainChart.gd")
const Atlas := preload("res://scripts/ui/MountainAtlas.gd")
const Ink := preload("res://scripts/ui/TrailChartInk.gd")
const Folio := preload("res://scripts/ui/FieldFolio.gd")
const Saddles := Atlas.Passes.Saddles
const Patrol := preload("res://scripts/patrol/PatrolLinks.gd")

# Surveyors follow the public approach to the first patrol gate in each
# district. Do not include a return shortcut just because both ends are here.
const APPROACH := {
	"TestMap": ["training_yard", "training_ridge", "mountain_pass", "cedar_valley", "bell_shelter",
			"bell_hill", "lift_gorge", "glacier_pass", "post_cutting", "east_post"],
	"GlacierMaze": ["melt_camp", "three_ice_tongues", "first_lock_antechamber", "cirque_mouth",
			"cirque_bivouac", "cirque_chimney", "cirque_ascent", "cirque_pass"],
	"BlizzardHighlands": ["buried_watchtower", "crosswind_corridor", "wind_column_rift",
			"guard_antechamber", "lake_inlet", "gauge_basin", "gauge_station", "east_lee", "wind_spur"],
	"IceCave": ["blue_lantern_entrance", "black_square_maze", "broken_bridge_well",
			"white_night_core_antechamber", "giant_lock_room"],
	"SnowyPeak": ["pilgrimage_ridge", "crown_steps", "throne_antechamber", "snow_king_arena"]
}

signal dismissed

var acts: Array[int] = []
var act := 0
var _zone := ""
var _home := ""
var _spur: Array[Dictionary] = []
var _facing := 1.0
var _col: Array[Dictionary] = []
var _ports := {}
var _spread: Array[Dictionary] = []
var _tabs: Array[Rect2] = []


static func _point(id: String, station: Vector2) -> Dictionary:
	return {"id": id, "station": station, "rect": Rect2(), "exits": []}


static func outline(zone: String, rooms: Array) -> Array[Dictionary]:
	var ridge: Array[Dictionary] = []
	if not Rolls.owned(Rolls.chapter(zone)):
		return ridge
	if APPROACH.has(zone):
		for id in APPROACH[zone]:
			if not ridge.is_empty():
				ridge[-1].exits.append({"target_room": id})
			ridge.append(_point(id, Chart.STATIONS[id]))
	elif Rolls.Journey.BOOKS.has(zone):
		var peaks := {}
		for room in rooms:
			if room.get("trunk", room.get("category", -1) == 0):
				peaks[room.id] = _point(room.id, Chart.station(room))
				ridge.append(peaks[room.id])
		for room in rooms:
			if not peaks.has(room.id):
				continue
			for edge in room.exits:
				if not peaks.has(edge.target_room) or edge.has("destination_scene") or edge.get("hidden", false):
					continue
				if edge.get("kind", "") == "main" and not edge.has("concealed_valve"):
					peaks[room.id].exits.append({"target_room": edge.target_room})
	return ridge


# Keep the main ridge legible under the much larger network of inked
# side roads. This annotation belongs to the drawing, not the route finder.
static func emphasize(links: Array[Dictionary], ridge: Array[Dictionary]) -> void:
	var primary := {}
	for span in Chart.paths(ridge):
		primary[span.a + ":" + span.b] = true
	for link in links:
		link.ridge = primary.has(link.a + ":" + link.b)


static func trace(canvas: Control, ridge: Array[Dictionary], view: Transform2D, faint: bool) -> Array[PackedVector2Array]:
	var trails: Array[PackedVector2Array] = []
	var chalk := Color("#879faa") if faint else Color("#d8dfd4")
	var rail := Color("#243946")
	for link in Chart.paths(ridge):
		var line := Ink.PROFILE.curved(view * link.line, 26.0)
		trails.append(line)
		Ink.PROFILE.stroke(canvas, line, Ink.PROFILE.SHADE, 10.0)
		Ink.PROFILE.stroke(canvas, line, chalk, 6.0)
		Ink.PROFILE.stroke(canvas, line, rail, 3.0)
	for room in ridge:
		var p := view * Chart.station(room)
		canvas.draw_circle(p, 6.0, Ink.PROFILE.SHADE, true, -1, true)
		canvas.draw_circle(p, 4.2, chalk, true, -1, true)
		canvas.draw_circle(p, 2.4, rail, true, -1, true)
	return trails


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


# A purchased sheet is not survey data. Trace one way back only through
# inked rooms and actual unlocked exits. Never reverse a one-way drop.
static func rejoin(rooms: Array[Dictionary], home: String, ridge: Array[Dictionary]) -> Array[Dictionary]:
	if home.is_empty() or ridge.is_empty() or ridge.any(func(r): return r.id == home):
		return []
	var known := {}
	for room in rooms:
		known[room.id] = room
	if not known.has(home):
		return []
	var best: Array[String] = []
	for joint in ridge:
		if not known.has(joint.id): continue
		var way := Chart.route(rooms, home, joint.id)
		if not way.is_empty() and (best.is_empty() or way.size() < best.size()):
			best = way
	# Even an isolated landing deserves a true position, not a guessed link.
	var trail: Array[Dictionary] = [_point(home, Chart.station(known[home]))]
	for i in range(1, best.size()):
		for edge in known[best[i-1]].exits:
			if edge.target_room == best[i] and not edge.has("destination_scene") and not Chart.locked(edge):
				trail[-1].exits.append(edge)
				break
		trail.append(_point(best[i], Chart.station(known[best[i]])))
	return trail


func open(chart: Atlas.Passes, home: String, ink: Array[Dictionary], ridge: Array[Dictionary], facing: float) -> void:
	acts = Rolls.library()
	if acts.is_empty():
		return
	_zone = chart.here
	_home = home
	_spur = rejoin(ink, home, ridge)
	_facing = facing
	_col = []
	_ports.clear()
	var chapter := Rolls.chapter(_zone)
	if Saddles.SADDLES.has(_zone) and ink.any(func(room): return room.id == home):
		_col = ink
		chapter = _col_sheet(chart, chapter)
	_turn(chapter if acts.has(chapter) else acts[-1])
	show()


# Both saddles serve more than one act. Use only direct, surveyed
# departures; a trip via the other saddle is not a doorway on this one.
func _col_sheet(chart: Atlas.Passes, page: int) -> int:
	var best := INF
	for chapter in acts:
		var foot: String = Rolls.Journey.SPINE[chapter - 1]
		var stop: Array = Saddles.STOPS[foot]
		var exit: Dictionary = chart.exits.get(foot, {})
		if stop[3] != _zone or exit.get("zone", "") != foot or exit.room != stop[4]:
			continue
		if not GameManager.chart_has_room(Saddles.scene_file(foot), stop[1]):
			continue
		_ports[chapter] = exit.room
		if exit.cost < best:
			page = chapter
			best = exit.cost
	if _ports.is_empty() and page in acts:
		_ports[page] = ""
	return page


func _turn(next: int) -> void:
	if next not in acts:
		return
	act = next
	_spread.clear()
	var foot: String = Rolls.Journey.SPINE[act - 1]
	var height: String = Patrol.STOPS[foot].scene
	# No map scene, body, stop, or inventory gets instantiated to turn a page.
	var book = load("res://scripts/patrol/%sBook.gd" % Rolls.Journey.BOOKS[height]).new()
	_spread.append({"zone": foot, "ridge": outline(foot, [])})
	_spread.append({"zone": height, "ridge": outline(height, book.routes.values())})
	queue_redraw()


func flip(step: int) -> void:
	if acts.size() > 1:
		_turn(acts[posmod(acts.find(act) + step, acts.size())])
		SoundManager.play_page()


# A fold can bring the second half of the climb below its approach when
# the two charts fit different extents. Keep both far margins fixed and
# share just the vertical space needed for the pass (a descent in act IV).
func _spread_views() -> Array[Transform2D]:
	var down := act == 4
	var foot := _fit(_spread[0], Rect2(64, 73 if down else 228, 556, 260))
	var peak := _fit(_spread[1], Rect2(660, 200 if down else 55, 498, 299))
	var a := foot * Chart.station(_spread[0].ridge[-1])
	var b := peak * Chart.station(_spread[1].ridge[0])
	var lower := 48.0 if down else 520.0
	var upper := 520.0 if down else 48.0
	var span := absf(a.y - lower) + absf(b.y - upper)
	var ratio := minf(1.0, (absf(lower - upper) - 68.0) / maxf(span, 1.0))
	foot.y.y *= ratio
	peak.y.y *= ratio
	foot.origin.y = lerpf(lower, foot.origin.y, ratio)
	peak.origin.y = lerpf(upper, peak.origin.y, ratio)
	return [foot, peak]


# A surveyed branch may reach past the pass into the gutter. Turn the
# thread around that ink, rather than implying another interchange.
func _elbow(index: int, view: Transform2D, peg: Vector2) -> float:
	if _zone != _spread[index].zone or _spur.is_empty():
		return peg.y
	var toward := 1 if index == 0 else -1
	var side := -1.0 if act == 4 else 1.0
	var end := peg + Vector2(0, side * 520)
	var points := PackedVector2Array([view * Chart.station(_spur[0])])
	for link in Chart.paths(_spur):
		var line: PackedVector2Array = view * link.line
		points.append_array(line)
		for i in range(1, line.size()):
			var cut = Geometry2D.segment_intersects_segment(peg, end, line[i - 1], line[i])
			if cut != null and peg.distance_to(cut) > 5:
				side = 1.0 if act == 4 else -1.0
	var top := INF
	var bottom := -INF
	for point in points:
		if (point.x - peg.x) * toward > 19:
			top = minf(top, point.y)
			bottom = maxf(bottom, point.y)
	if top >= peg.y + 24 or bottom <= peg.y - 24:
		return peg.y
	return maxf(peg.y + 40, bottom + 30) if side > 0 else minf(peg.y - 40, top - 30)


func _thread(views: Array[Transform2D]) -> PackedVector2Array:
	var a := views[0] * Chart.station(_spread[0].ridge[-1])
	var b := views[1] * Chart.station(_spread[1].ridge[0])
	var left := _elbow(0, views[0], a)
	var right := _elbow(1, views[1], b)
	var line := PackedVector2Array([a])
	if left != a.y: line.append(Vector2(a.x, left))
	line.append(Vector2(640, left))
	line.append(Vector2(640, right))
	if right != b.y: line.append(Vector2(b.x, right))
	line.append(b)
	return Ink.PROFILE.curved(line, 28.0)


func _draw() -> void:
	if _spread.size() != 2:
		return
	var down := act == 4
	var views := _spread_views()
	var line := _thread(views)
	Ink.PROFILE.stroke(self, line, Ink.PROFILE.SHADE, 7.5)
	Ink.PROFILE.stroke(self, line, Chart.GOLD, 2.6)
	_impression(_spread[0], views[0], Vector2(213, 438 if down else 104))
	_impression(_spread[1], views[1], Vector2(927, 104 if down else 438))
	if _ports.has(act):
		_draw_col(down)
	_tabs.clear()
	if acts.size() < 2:
		return
	var step := 202.0
	var x := (size.x - acts.size() * step) * 0.5
	for chapter in acts:
		var box := Rect2(x, size.y - 85, step, 56)
		_tabs.append(box)
		var zone: String = Rolls.Journey.SPINE[chapter - 1]
		_caption(zone, box.get_center(), 23, chapter == act)
		if chapter == act:
			var foot := box.get_center() + Vector2(0, 24)
			Folio.rule(self, foot - Vector2(58, 0), foot + Vector2(58, 0))
			Folio.lozenge(self, foot, 4, Chart.GOLD)
		x += step


# A short fold of the player's own ink beside the chapter emblem.
# The gold thread ends at the caption, never at an invented track.
func _draw_col(down: bool) -> void:
	var box := Rect2(427, 409 if down else 66, 194, 104)
	var view := _fit({"zone":_zone, "ridge":_col}, box)
	var toe := Vector2.INF
	var mouth := Vector2.INF
	for room in _col:
		if room.id == _home: toe = view * Chart.station(room)
		if room.id == _ports[act]: mouth = view * Chart.station(room)
	if mouth.is_finite():
		var above := mouth.y < box.get_center().y
		var y := box.position.y - 20 if above else box.end.y + 20
		var point := Vector2(315, (438 if down else 104) + (-32 if above else 32))
		var bend := PackedVector2Array([point, Vector2(point.x, y), Vector2(mouth.x, y), mouth])
		var stroke := Ink.PROFILE.curved(bend, 18)
		Ink.PROFILE.stroke(self, stroke, Ink.PROFILE.SHADE, 6.5)
		Ink.PROFILE.stroke(self, stroke, Chart.GOLD, 2.25)
		Folio.lozenge(self, point, 4, Chart.GOLD)
	trace(self, _col, view, true)
	if mouth.is_finite(): draw_circle(mouth, 6.0, Chart.GOLD, true, -1, true)
	if toe.is_finite(): Ink.rider(self, toe, _facing, 1.22)


func _fit(plate: Dictionary, box: Rect2) -> Transform2D:
	var rooms: Array[Dictionary] = plate.ridge
	var lines := Chart.paths(rooms)
	if plate.zone == _zone and not _spur.is_empty():
		rooms = rooms + _spur
		lines.append_array(Chart.paths(_spur))
		box = box.grow(-12)
	var view := Chart.frame(rooms, box.size + Vector2(150, 114), 1, "", false, lines)
	view.origin += box.position - Vector2(75, 57)
	return view


func _impression(plate: Dictionary, view: Transform2D, title: Vector2) -> void:
	var zone: String = plate.zone
	var cell: int = Atlas.PLATES[zone][0]
	var cut := Rect2(Vector2(cell % 4, floori(cell / 4.0)) * 362 + Vector2(2, 3), Vector2(356, 355))
	draw_texture_rect_region(Atlas.BLOCKS, Rect2(title - Vector2(131, 73), Vector2(146, 146)), cut)
	_caption(zone, title + Vector2(101, 0), 28, zone == _zone or
			(_ports.has(act) and _ports[act] != "" and zone == _spread[0].zone))
	var off_ridge := zone == _zone and not _spur.is_empty()
	if off_ridge:
		trace(self, _spur, view, true)
	trace(self, plate.ridge, view, false)
	for point in plate.ridge:
		var scene := "res://scenes/maps/%s.tscn" % zone
		var at := view * Chart.station(point)
		if not GameManager.chart_has_room(scene, point.id):
			continue
		if _zone == zone and point.id == _home:
			Ink.rider(self, at, _facing, 1.3)
		else:
			draw_circle(at, 6, Chart.GOLD, true, -1, true)
	if off_ridge:
		Ink.rider(self, view * _spur[0].station, _facing, 1.3)


func _caption(zone: String, at: Vector2, px: int, lit: bool) -> void:
	var title: String = GameManager.AREA_NAMES[zone]
	var font := SceneManager.get_ui_font()
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at + Vector2(-width * 0.5, px * 0.35)
	draw_string_outline(font, p, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 7, Ink.PROFILE.SHADE)
	draw_string(font, p, title, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Chart.GOLD if lit else Ink.PROFILE.SNOW)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if _tabs.any(func(box): return box.has_point(event.position)) else CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP:
				dismissed.emit()
			MOUSE_BUTTON_LEFT:
				for i in _tabs.size():
					if _tabs[i].has_point(event.position) and act != acts[i]:
						_turn(acts[i])
						SoundManager.play_page()
						break
		accept_event()
