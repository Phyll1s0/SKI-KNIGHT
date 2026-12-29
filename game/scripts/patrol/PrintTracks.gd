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
var act: int
var flag: String
var fixed := false
var found := false


static func lay(hill) -> void:
	var tracks := new()
	tracks.name = "PrintTracks"
	tracks.z_index = -1
	tracks.act = Art.KEYS.find(hill.route.id)
	tracks.flag = Art.FLAGS[tracks.act]
	tracks._survey(hill.route)
	hill.add_child(tracks)


func _survey(room: Dictionary) -> void:
	var plan: Dictionary = Slopes.PLANS[room.id]
	var site: Dictionary = room.exposure
	if plan.has("bridge"):
		_add(room.ground, site.entry, -1, -1)
		var bridge: PackedVector2Array = site.banks[0]
		_add(bridge, Land.foot(bridge, plan.bridge), plan.ways[0], 0)
	else:
		_add(room.ground, site.entry, plan.ways[0], 0)
	var past_tool := false
	for i in plan.turns.size():
		var turn: Array = plan.turns[i]
		var current: int = turn[0]
		var next: int = plan.turns[i + 1][0] if i + 1 < plan.turns.size() else plan.seat[0]
		var drop: bool = turn.size() > 2 and turn[2]
		var way: int = plan.ways[current if drop else next]
		past_tool = past_tool or current == plan.anchor[0]
		_add(site.runs[current], site.turns[i], way, next, drop, past_tool)


func _add(edge: PackedVector2Array, point: Vector2, way: int, target: int,
		drop := false, past_tool := false) -> void:
	marks.append({"edge":edge, "point":point, "way":way, "target":target,
			"drop":drop, "past_tool":past_tool})


func _ready() -> void:
	GameManager.story_flag_changed.connect(_changed)
	_refresh()


func _changed(key: String, _value: bool) -> void:
	if key == flag or key == flag + "_set" or key == flag + "_found":
		_refresh()


func _refresh() -> void:
	var done := Art.complete(flag)
	fixed = done or GameManager.has_story_flag(flag + "_set")
	found = done or GameManager.has_story_flag(flag + "_found")
	queue_redraw()


# When just one half is done, pick out the stretch leading to its partner.
func highlighted(mark: Dictionary) -> bool:
	return fixed != found and fixed == mark.past_tool


func _draw() -> void:
	for mark in marks:
		var edge: PackedVector2Array = mark.edge
		var way: int = mark.way
		var start: Vector2 = mark.point
		var lip := edge[-1 if way > 0 else 0]
		var bright := highlighted(mark)
		var rim := lip if mark.drop else start
		_cuts(edge, start, rim, way, bright)
		draw_set_transform(start, 0, Vector2(way, 1))
		_pin(bright)
		if mark.drop:
			draw_set_transform(rim, 0, Vector2(way, 1))
			_spill(bright)
		else:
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
	if fixed and found:
		cloth = Color("#6c6477")
		ink = Color("#30384b")
	if bright:
		cloth = Color("#ed792c")
	draw_colored_polygon(edge, cloth)
	draw_polyline(edge + PackedVector2Array([edge[0]]), ink, 1.35, true)
	draw_polyline(seam, Color("#fff0a4") if bright else Color("#f5b284"), 1.55, true)
