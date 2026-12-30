extends Node2D

# A pair of ski cuts starts at each turn. A loose end lifts toward a jump
# or spills over the actual lip of a descent. These are painted details:
# no new solid edge, focus, discovery, process loop or save flag.
const Slopes := preload("res://scripts/patrol/PrintSlopes.gd")
const Art := preload("res://scripts/patrol/AfterlightArt.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const INK := Color("#202839")
const GILT := Color("#ffcf7e")
const PINS := [Color("#935737"), Color("#3693ae"), Color("#697586"),
		Color("#ae6339"), Color("#9080b6")]
const FACETS := [Color("#ffc989"), Color("#bff6ff"), Color("#cee5fb"),
		Color("#ffd078"), Color("#faeaff")]

var marks: Array[Dictionary] = []
var _return: Array[Dictionary] = []
var act: int
var flag: String
var service := ""
var drum := false
var fixed := false
var found := false


static func lay(hill) -> void:
	var tracks := new()
	tracks.z_index = -1
	var room: Dictionary = hill.route
	if room.has("parcel"):
		tracks.name = "ParcelTracks"
		tracks.act = room.chapter - 1
		tracks.flag = room.parcel.post.part
		tracks.service = room.parcel.post.service
		tracks.drum = room.parcel.has("brake")
		tracks._parcel(room)
	else:
		tracks.name = "PrintTracks"
		tracks.act = Art.KEYS.find(room.id)
		tracks.flag = Art.FLAGS[tracks.act]
		tracks._survey(room)
	hill.add_child(tracks)


# Use the same sighted legs as the survey. On the drum the next
# bank turns back as soon as the skis touch down, so the trailing
# knot belongs to the shelf above, just shy of its open end.
func _parcel(room: Dictionary) -> void:
	var site: Dictionary = room.parcel
	var post: Dictionary = site.post
	var order: Array = post.get("order", range(site.runs.size()))
	var source: PackedVector2Array = room.ground
	var at: float = post.entry
	for i in order.size():
		var target: int = order[i]
		var drop := drum and i > 0
		var way: int = site.ways[order[i - 1] if drop else target]
		var start := Land.foot(source, at - (way * 62 if drop else 0))
		marks.append(_mark(source, start, way, target, drop))
		if post.get("short", -1) == target:
			marks.back().short = true
		source = site.runs[target]
		at = post.legs[target][1]


func _survey(room: Dictionary) -> void:
	var plan: Dictionary = Slopes.PLANS[room.id]
	var site: Dictionary = room.exposure
	if plan.has("bridge"):
		marks.append(_mark(room.ground, site.entry, -1, -1))
		var bridge: PackedVector2Array = site.banks[0]
		marks.append(_mark(bridge, Land.foot(bridge, plan.bridge), plan.ways[0], 0))
	else:
		marks.append(_mark(room.ground, site.entry, plan.ways[0], 0))
	var past_tool := false
	for i in plan.turns.size():
		var turn: Array = plan.turns[i]
		var current: int = turn[0]
		var next: int = plan.turns[i + 1][0] if i + 1 < plan.turns.size() else plan.seat[0]
		var drop: bool = turn.size() > 2 and turn[2]
		var way: int = plan.ways[current if drop else next]
		past_tool = past_tool or current == plan.anchor[0]
		marks.append(_mark(site.runs[current], site.turns[i], way, next, drop, past_tool))
	# After a find-first visit the next turn is on the find's own
	# shelf. Keep the approach from below for skiers who fell off.
	_return = marks.filter(func(m): return not m.past_tool)
	var edge: PackedVector2Array = site.runs[plan.seat[0]]
	for leg: Array in plan.back:
		var way: int = leg[1]
		var drop := leg.size() == 2
		var x: float = edge[-1 if way > 0 else 0].x - way * 62 if drop else leg[2]
		_return.append(_mark(edge, Land.foot(edge, x), way, leg[0], drop))
		edge = site.runs[leg[0]]


func _mark(edge: PackedVector2Array, point: Vector2, way: int, target: int,
		drop := false, past_tool := false) -> Dictionary:
	return {"edge":edge, "point":point, "way":way, "target":target,
			"drop":drop, "past_tool":past_tool}


func visible_marks() -> Array[Dictionary]:
	return _return if found and not fixed and service.is_empty() else marks


func _ready() -> void:
	GameManager.story_flag_changed.connect(_changed)
	_refresh()


func _changed(key: String, _value: bool) -> void:
	if key == flag or key == flag + "_set" or key == flag + "_found" \
			or key == service or (drum and key == "sled_drum_free"):
		_refresh()


func _refresh() -> void:
	if not service.is_empty():
		found = GameManager.has_story_flag(flag)
		fixed = GameManager.has_story_flag(service)
		queue_redraw()
		return
	var done := Art.complete(flag)
	fixed = done or GameManager.has_story_flag(flag + "_set")
	found = done or GameManager.has_story_flag(flag + "_found")
	queue_redraw()


# When just one half is done, pick out the stretch leading to its partner.
func highlighted(mark: Dictionary) -> bool:
	if not service.is_empty():
		if found:
			return false
		if drum and mark.drop:
			return GameManager.has_story_flag("sled_drum_free")
		return fixed
	return fixed != found and fixed == mark.past_tool


func _draw() -> void:
	for mark in visible_marks():
		var edge: PackedVector2Array = mark.edge
		var way: int = mark.way
		var start: Vector2 = mark.point
		var lip := edge[-1 if way > 0 else 0]
		var bright := highlighted(mark)
		var rim := lip if mark.drop else start
		_cuts(edge, start, rim, way, bright)
		# Leave the scratches in the snow, without guiding a return
		# trip up to an empty rack.
		if found and (fixed or not service.is_empty()):
			continue
		draw_set_transform(start, 0, Vector2(way, 1))
		_pin(bright)
		if mark.drop:
			draw_set_transform(rim, 0, Vector2(way, 1))
			_spill(bright)
		else:
			if mark.get("short", false):
				draw_set_transform(start, 0, Vector2(way, 0.68))
			_lift(bright)
		draw_set_transform(Vector2.ZERO)


func _cuts(edge: PackedVector2Array, start: Vector2, rim: Vector2, way: int, bright: bool) -> void:
	var stain := Color("#914133") if bright else Color("#384f6e")
	var glint := Color("#ffdf94") if bright else Color("#e9fcff")
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var frost := PackedColorArray()
	for i in 17:
		var t := i / 16.0
		var x := lerpf(start.x - way * 86.0, rim.x, t)
		if x < edge[0].x or x > edge[-1].x:
			continue
		var p := Land.foot(edge, x)
		var drag := (1.0 - t) * (1.0 - t)
		points.append(p + Vector2.DOWN * (1.4 + 4.0 * drag))
		colors.append(Color(stain, 0.78 * smoothstep(0.0, 0.6, t)))
		frost.append(Color(glint, 0.93 * smoothstep(0.1, 0.7, t)))
	if points.size() > 1:
		draw_polyline_colors(points, colors, 2.3, true)
		draw_polyline_colors(Transform2D(0, Vector2(0, 2.2)) * points, frost, 1.25, true)
		draw_polyline_colors(Transform2D(0, Vector2(0, 4.1)) * points, colors, 1.15, true)


func _pin(bright: bool) -> void:
	var stone: Color = PINS[act]
	var glint: Color = FACETS[act]
	draw_line(Vector2(-14, 2), Vector2(11, 2), Color("#2e425684"), 4.5, true)
	var shape := PackedVector2Array([Vector2(-10, 1), Vector2(-8, -10), Vector2(-3, -16),
			Vector2(4, -14), Vector2(6, -6), Vector2(9, 1)])
	draw_colored_polygon(shape, INK)
	draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(-6, -10),
			Vector2(-2, -14), Vector2(2, -12), Vector2(7, 0)]), stone)
	draw_polyline(PackedVector2Array([Vector2(-7, -8), Vector2(-3, -14),
			Vector2(2, -13), Vector2(1, -8)]), glint, 1.7, true)
	draw_line(Vector2(-10, 0), Vector2(-2, 1), Color("#edf7ff"), 2.6, true)
	# The thin binding wraps a split peg, ice or quartz chip, slate or a rivet.
	match act:
		0:
			draw_line(Vector2(-5, -10), Vector2(-3, -2), INK, 1.4, true)
			draw_line(Vector2(-3, -12), Vector2(-8, -18), stone, 2.4, true)
		1, 4:
			draw_colored_polygon(PackedVector2Array([Vector2(-8, 1), Vector2(-16, -11),
					Vector2(-11, -10), Vector2(-4, -1)]), stone)
			draw_line(Vector2(-15, -10), Vector2(-8, -1), glint, 1.4, true)
			draw_line(Vector2(-1, -12), Vector2(-4, -3), glint, 1.4, true)
		2:
			for i in 3:
				draw_line(Vector2(-6, -4 - i * 3), Vector2(3, -7 - i * 3), glint, 1.0, true)
		3:
			draw_circle(Vector2(0, -7), 7.5, INK, true, -1, true)
			draw_circle(Vector2(0, -7), 5.8, stone, true, -1, true)
			draw_arc(Vector2(0, -7), 5.7, PI, 1.9 * PI, 10, glint, 1.6, true)
	_knot(Vector2(0, -7), bright)


func _knot(at: Vector2, bright: bool) -> void:
	draw_circle(at, 4.3, INK, true, -1, true)
	draw_circle(at, 2.8, GILT if bright else Color("#bf8355"), true, -1, true)
	draw_circle(at + Vector2(-0.7, -1.1), 1.2, Color("#fff2c1"), true, -1, true)


func _lift(bright: bool) -> void:
	var edge := PackedVector2Array([Vector2(2, -9), Vector2(10, -14), Vector2(14, -22),
			Vector2(21, -26), Vector2(32, -27), Vector2(41, -33), Vector2(36, -25),
			Vector2(40, -23), Vector2(28, -19), Vector2(22, -20), Vector2(17, -17),
			Vector2(12, -10), Vector2(3, -6)])
	var seam := PackedVector2Array([Vector2(5, -9), Vector2(12, -14), Vector2(16, -22),
			Vector2(22, -24), Vector2(32, -25), Vector2(38, -29)])
	_ribbon(edge, seam, bright)
	draw_polyline(PackedVector2Array([Vector2(3, -9), Vector2(10, -17),
			Vector2(11, -25), Vector2(16, -29)]), Color("#812f31"), 1.7, true)
	draw_line(Vector2(14, -17), Vector2(17, -14), GILT, 1.6, true)


func _spill(bright: bool) -> void:
	var edge := PackedVector2Array([Vector2(-13, -4), Vector2(-1, -5), Vector2(5, -1),
			Vector2(8, 5), Vector2(7, 15), Vector2(11, 25), Vector2(6, 22), Vector2(4, 30),
			Vector2(0, 18), Vector2(1, 9), Vector2(-2, 3), Vector2(-13, 2)])
	var seam := PackedVector2Array([Vector2(-10, -2), Vector2(-2, -3), Vector2(5, 2),
			Vector2(6, 7), Vector2(5, 16), Vector2(8, 22)])
	_ribbon(edge, seam, bright)
	draw_line(Vector2(1, 14), Vector2(7, 13), GILT, 1.7, true)
	_knot(Vector2(-11, -2), bright)


func _ribbon(edge: PackedVector2Array, seam: PackedVector2Array, bright: bool) -> void:
	var ink := Color("#532336")
	var cloth := Color("#be4336")
	if bright:
		cloth = Color("#ed792c")
	draw_colored_polygon(edge, cloth)
	draw_polyline(edge + PackedVector2Array([edge[0]]), ink, 1.35, true)
	draw_polyline(seam, Color("#fff0a4") if bright else Color("#f5b284"), 1.55, true)
