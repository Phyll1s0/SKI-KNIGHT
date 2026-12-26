extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Ice := preload("res://scripts/patrol/ThinIce.gd")
const Knot := preload("res://scripts/patrol/FrozenFerryKnot.gd")
const Art := preload("res://scripts/patrol/FrozenFerryArt.gd")
const Structures := preload("res://scripts/systems/AlpineStructures.gd")
const Hardware := preload("res://scripts/systems/TrailHardware.gd")

var knot: Knot
var gangway: StaticBody2D
var _west: Ice
var _cord := PackedVector2Array()
var _tackle := PackedVector2Array()
var _ground: PackedVector2Array
var _west_bank: PackedVector2Array
var _east_bank: PackedVector2Array
var _island: PackedVector2Array


# Keep both original takeoffs and the snowline below. The chart uses the
# joined profile, but only the separate banks get permanent collision.
static func survey(room: Dictionary, index: int, island: bool) -> void:
	var section: Dictionary = room.sections[index]
	var original: PackedVector2Array = section.bridge
	var center: float = section.mid
	var level := Land.foot(room.ground, center).y - 132.0
	var left := Vector2(center - (390 if island else 104), level)
	var right := Vector2(center + (430 if island else 104), level)
	var west := _bank(original[0], left)
	var east := _bank(original[-1], right)
	east.reverse()
	var stop := PackedVector2Array()
	if island:
		# The two little ramps point away from a level braking shoulder.
		stop = PackedVector2Array([left + Vector2.RIGHT * 200, left + Vector2.RIGHT * 224,
				Vector2(center - 85, level - 14), Vector2(center + 85, level - 14),
				right - Vector2.RIGHT * 264, right - Vector2.RIGHT * 240])
	var outline := west.duplicate()
	outline.append_array(stop)
	outline.append_array(east)
	section.bridge = outline
	section.landing = Land.foot(outline, center)
	var deck: Dictionary = room.decks[-1]
	deck.surface = outline
	deck.ferry = {"west": west, "east": east, "island": stop}


static func _bank(toe: Vector2, lip: Vector2) -> PackedVector2Array:
	# The short level run at either seam keeps a slow ski from snagging.
	var flat := lip + Vector2(signf(toe.x - lip.x) * 84, 0)
	return PackedVector2Array([toe, toe.lerp(flat, 0.32) + Vector2.UP * 15, flat, lip])


static func install(host: Node2D, rider: CharacterBody2D, deck: Dictionary, room_title: String) -> Node2D:
	var landing := new()
	landing.name = "FrozenFerry"
	landing._ground = host.ground
	landing._west_bank = deck.ferry.west
	landing._east_bank = deck.ferry.east
	landing._island = deck.ferry.island
	host.add_child(landing)
	for surface: PackedVector2Array in [landing._west_bank, landing._island, landing._east_bank]:
		if not surface.is_empty():
			host._build_sill({"surface": surface, "tile": deck.tile})
	landing._berth(rider, room_title)
	return landing


func _berth(rider: CharacterBody2D, room_title: String) -> void:
	var a := _west_bank[-1]
	var b := _east_bank[0]
	var full := not _island.is_empty()
	_west = Ice.place(self, rider, a, _island[0] if full else b, room_title)
	var left := _post(_west_bank, a.x - 68, 88, -0.13)
	var right := _post(_east_bank, b.x + 69, 82, 0.15)
	_cord.append(left)
	if full:
		Ice.place(self, rider, _island[-1], b, room_title)
		Patch.place(self, rider, _west_bank, a.x - 325, 560, Patch.TRACK, true)
		# Leave the drift on the flat where it can stop a coast. The
		# approach rollers run all the way up the steeper part of the lip.
		var shoulder := _east_bank[-2].x
		Patch.place(self, rider, _east_bank, (shoulder + _east_bank[-1].x) * 0.5,
				_east_bank[-1].x - shoulder, Patch.POWDER)
		Patch.place(self, rider, _east_bank, (b.x + shoulder) * 0.5, shoulder - b.x, Patch.TRACK, true)
		# Snow collects under the two overhangs, not on the boardwalk.
		# Leave the central timbers and both approach jumps clear.
		_shore(rider, _west_bank[0].x - 78, a.x - 24)
		_shore(rider, b.x + 24, _east_bank[-1].x + 78)
		_fit_island(rider, a)
	_cord.append(right)
	Art.piece(self, Art.FLOE, Land.foot(_west_bank, a.x - 372) + Vector2.DOWN * 3, 29)
	Art.piece(self, Art.FLOE, Land.foot(_east_bank, b.x + 402) + Vector2.DOWN * 4, 24).flip_h = true


func _shore(rider: CharacterBody2D, left: float, right: float) -> void:
	Patch.place(self, rider, _ground, (left + right) * 0.5, right - left, Patch.POWDER)


func _post(bank: PackedVector2Array, x: float, height: float, tilt: float) -> Vector2:
	var foot := Land.foot(bank, x) + Vector2.DOWN * 4
	var timber := Art.piece(self, Art.POST, foot, height)
	timber.rotation = tilt
	return foot + (Vector2.UP * height * 0.64).rotated(tilt)


func _fit_island(rider: CharacterBody2D, pivot: Vector2) -> void:
	var center := (_island[0].x + _island[-1].x) * 0.5
	Patch.place(self, rider, _island, center, _island[-1].x - _island[0].x, Patch.ICE, true)
	var tie := _post(_island, center - 8, 78, 0.045)
	_cord.append(tie)
	knot = Knot.tie(self, rider, tie + Vector2(11, 12))
	knot.severed.connect(_release)
	var keel := Land.foot(_ground, center)
	var hull := Art.piece(self, Art.HULL, keel + Vector2.DOWN * 3, 117)
	hull.modulate = Color("#aac0ca")
	# The hanging board is scenery until its snow edge is level.
	gangway = StaticBody2D.new()
	gangway.name = "ReturnPlank"
	gangway.position = pivot
	gangway.rotation = -0.54
	gangway.z_index = -4
	add_child(gangway)
	var board := Hardware.new()
	board.part = Hardware.Part.LIFT
	gangway.add_child(board)
	board.scale.x = (_west.span + 9) / board.region_rect.size.x
	board.position = Vector2(_west.span * 0.5, 20)
	_tackle = PackedVector2Array([pivot + Vector2(_west.span - 9, 2).rotated(gangway.rotation),
			tie + Vector2.UP * 18, knot.position])


func _release() -> void:
	_tackle.clear()
	queue_redraw()
	var drop := gangway.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	drop.tween_property(gangway, "rotation", 0.0, 0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_callback(_land_plank)


func _land_plank() -> void:
	gangway.z_index = -2
	var edge := PackedVector2Array([Vector2.ZERO, Vector2(_west.span, 0)])
	preload("res://scripts/systems/SnowCrossing.gd").install_deck(gangway, edge)
	_west.queue_free()
	Art.splinters(gangway, edge[-1], 41)


func _draw() -> void:
	for i in range(1, _cord.size()):
		_line(_cord[i - 1], _cord[i], 19)
	for i in range(1, _tackle.size()):
		_line(_tackle[i - 1], _tackle[i], 3)
	if not _island.is_empty():
		_boardwalk(_west_bank[-1].x - 31, _east_bank[0].x + 31)
		_stops(_island[2] + Vector2(3, 4))
		_stops(_island[3] + Vector2(-79, 4))
	_prints(_ground, _west_bank[0].x - 96, 1)
	_prints(_ground, _east_bank[-1].x + 96, -1)


func _line(a: Vector2, b: Vector2, sag: float) -> void:
	var cable := PackedVector2Array()
	var length := ceili(a.distance_to(b) / 7.0)
	for i in length + 1:
		var t := float(i) / length
		cable.append(a.lerp(b, t) + Vector2.DOWN * (4.0 * t * (1.0 - t) * sag))
	draw_polyline(cable, Color("#493c36"), 4.2, true)
	draw_polyline(Transform2D(0, Vector2.UP * 0.65) * cable, Color("#ba9568"), 1.8, true)
	for i in range(1, cable.size(), 2):
		var point := cable[i]
		draw_line(point + Vector2(-2, -1.5), point + Vector2(1, 1.6), Color("#eddebdcf"), 1.4, true)


func _boardwalk(left: float, right: float) -> void:
	var count := ceili((right - left) / 142.0)
	var grain := Structures.PLANK
	var uv := PackedVector2Array([grain.position, Vector2(grain.end.x, grain.position.y),
			grain.end, Vector2(grain.position.x, grain.end.y)])
	for i in uv.size():
		uv[i] /= Structures.SHEET.get_size()
	for i in count:
		var a := Land.foot(_ground, lerpf(left, right, float(i) / count)) - Vector2(0.5, 4)
		var b := Land.foot(_ground, lerpf(left, right, float(i + 1) / count)) + Vector2(0.5, -4)
		var face := PackedVector2Array([a, b, b + Vector2.DOWN * 20, a + Vector2.DOWN * 20])
		draw_colored_polygon(face, Color("#f3edda"), uv, Structures.SHEET)


func _prints(path: PackedVector2Array, start: float, direction: float) -> void:
	for i in 14:
		var offset := direction * (i * 21 + 2 * sin(6.0 * i))
		var point := Land.foot(path, start + offset) + Vector2.DOWN * (4 + i % 2 * 5)
		draw_set_transform(point, direction * 0.28 * sin(2.7 * i), Vector2(1.8, 0.74))
		draw_circle(Vector2.DOWN, 2.6, Color("#e9fdffce"), true, -1, true)
		draw_circle(Vector2.ZERO, 2.2, Color("#3d5c76aa"), true, -1, true)
	draw_set_transform(Vector2.ZERO)


func _stops(start: Vector2) -> void:
	for i in 2:
		var path := PackedVector2Array()
		for j in 15:
			var t := j / 14.0
			path.append(start + Vector2(74 * t, i * 6 + 6 * sin(t * PI)))
		draw_polyline(path, Color("#345575b8"), 2.0, true)
		draw_polyline(Transform2D(0, Vector2.DOWN * 1.5) * path, Color("#eefeffde"), 1.6, true)
