extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Ice := preload("res://scripts/patrol/ThinIce.gd")
const Knot := preload("res://scripts/patrol/FrozenFerryKnot.gd")
const Art := preload("res://scripts/patrol/FrozenFerryArt.gd")
const Structures := preload("res://scripts/systems/AlpineStructures.gd")
const PLANK_FLAG := "narrows_return_plank"

var knot: Knot
var gangway: StaticBody2D
var _timber: Sprite2D
var _west: Ice
var _cord := PackedVector2Array()
var _tackle := PackedVector2Array()
var _ground: PackedVector2Array
var _west_bank: PackedVector2Array
var _east_bank: PackedVector2Array
var _island: PackedVector2Array


# An unloaded room retains its joined profile. On the live crossing,
# only the separate banks and the island get permanent collision.
static func survey(room: Dictionary, index: int, island: bool) -> void:
	var section: Dictionary = room.sections[index]
	var original: PackedVector2Array = section.bridge
	var center: float = section.mid
	var level := Land.foot(room.ground, center).y - 132.0
	var left := Vector2(center - (390 if island else 104), level)
	var right := Vector2(center + (430 if island else 104), level)
	var west := _bank(original[0], left, not island)
	var east := _bank(original[-1], right, not island)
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


static func _bank(toe: Vector2, lip: Vector2, over_weir: bool) -> PackedVector2Array:
	# The short level run at either seam keeps a slow ski from snagging.
	var flat := lip + Vector2(signf(toe.x - lip.x) * 84, 0)
	if over_weir:
		# Both banks of Moor Line crest well inside the bridge. Keep the
		# shoulder high past those crests without raising the ice itself.
		toe.y -= 16 # 68 px above the approach instead of 52.
		var rise := Vector2(lerpf(toe.x, flat.x, 0.25), toe.y - 18)
		var shoulder := Vector2(lerpf(toe.x, flat.x, 0.71), rise.y)
		return PackedVector2Array([toe, rise, shoulder, flat, lip])
	return PackedVector2Array([toe, toe.lerp(flat, 0.32) + Vector2.UP * 15, flat, lip])


static func install(host: Node2D, rider: CharacterBody2D, deck: Dictionary, room_title: String) -> Node2D:
	var landing := new()
	landing.name = "FrozenFerry"
	landing.z_index = -1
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
	if not full or not GameManager.has_story_flag(PLANK_FLAG):
		_west = _sheet(rider, a, _island[0] if full else b, room_title)
	var left := _post(_west_bank, a.x - 68, 88, -0.13)
	var right := _post(_east_bank, b.x + 69, 82, 0.15)
	_cord.append(left)
	if full:
		_sheet(rider, _island[-1], b, room_title)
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
	_approach(_west_bank[0].x, 1)
	_approach(_east_bank[-1].x, -1)


func survey_crossing(paper, id: String) -> void:
	for child in get_children():
		if child is Ice and not child.is_queued_for_deletion():
			paper.add_ice(id, child.collision)
	if _west == null and not _island.is_empty():
		paper.runs[id].append([to_global(_west_bank[-1]), to_global(_island[0]), false])


func _sheet(rider: CharacterBody2D, a: Vector2, b: Vector2, room_title: String) -> Ice:
	var pane: Ice = Ice.place(self, rider, a, b, room_title)
	# The same trapped air and dark facets as the shore sample, below the
	# runner grooves. Fade them on the skin's redraw clock, before it splits.
	var glass := Art.piece(pane._skin, Art.FLOE, Vector2(pane.span * 0.5, 31), 25, 0)
	glass.name = "Facets"
	glass.scale.x = pane.span / Art.FLOE.size.x
	glass.flip_h = b == _east_bank[0]
	glass.self_modulate = Color("#84b8b497")
	pane._skin.draw.connect(func() -> void:
		glass.self_modulate.a = 0.59 * (1.0 - smoothstep(0.0, Ice.SPLIT, pane.pressure))
	)
	if not _island.is_empty():
		# Repeat the ground sample on the high shoulder before it scrolls
		# away. The west shard leaves with its pane when the plank lands.
		var west := a == _west_bank[-1]
		var bank := _west_bank if west else _east_bank
		var x := bank[0].x + 223 if west else bank[-1].x - 208
		var foot := Land.foot(bank, x)
		var shard := Art.piece(pane, Art.FLOE, foot - a + Vector2.DOWN * 7, 39 if west else 42, -3)
		shard.name = "BankShard"
		shard.rotation = (Land.foot(bank, x + 46) - Land.foot(bank, x - 46)).angle()
		shard.flip_h = west
	return pane


func _approach(toe: float, way: int) -> void:
	# Show the broken sample on the ground before the skier chooses a level.
	# Old runners end at the takeoff, while boot prints go under the bridge.
	_post(_ground, toe - way * 534, 91 if way > 0 else 84, -0.19 * way)
	var at := Land.foot(_ground, toe - way * 464)
	var floe := Art.piece(self, Art.FLOE, at + Vector2.DOWN * 10, 54, -3)
	floe.name = "WestSample" if way > 0 else "EastSample"
	floe.rotation = (Land.foot(_ground, at.x + 58) - Land.foot(_ground, at.x - 58)).angle()
	floe.flip_h = way < 0
	for offset in [-46, 71]:
		preload("res://scripts/patrol/QuarryRig.gd").trail(self, _ground, toe + way * offset)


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
	var keel := Land.foot(_ground, center)
	# Keep the weathered name below the bow lamp clear of the ice support.
	Art.piece(self, Art.HULL, keel + Vector2.DOWN * 3, 117, -3)
	gangway = StaticBody2D.new()
	gangway.name = "ReturnPlank"
	gangway.position = pivot
	gangway.z_index = -4
	add_child(gangway)
	_timber = Sprite2D.new()
	gangway.add_child(_timber)
	if _west == null:
		_land_plank()
		return
	gangway.rotation = -1.23
	Art.timber(_timber, _west.span, false)
	knot = Knot.tie(self, rider, tie + Vector2(11, 12))
	knot.severed.connect(_release)
	_tackle = PackedVector2Array([gangway.transform * Vector2(_west.span - 5, 13),
			tie + Vector2.UP * 18, knot.position])


func _release() -> void:
	# The cut, not the end of the animation, survives the next room change.
	GameManager.set_story_flag(PLANK_FLAG)
	SaveSystem.save()
	_tackle.clear()
	queue_redraw()
	var drop := gangway.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	drop.tween_property(gangway, "rotation", 0.0, 0.21).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	drop.tween_callback(_land_plank)


func _land_plank() -> void:
	gangway.z_index = -2
	var edge := PackedVector2Array([Vector2.ZERO, _island[0] - gangway.position])
	Art.timber(_timber, edge[-1].x, true)
	preload("res://scripts/systems/SnowCrossing.gd").install_deck(gangway, edge)
	if _west != null:
		_west.queue_free()
		_west = null
		Art.splinters(gangway, edge[-1], 41)


func _draw() -> void:
	for i in range(1, _cord.size()):
		_line(_cord[i - 1], _cord[i], 19)
	for i in range(1, _tackle.size()):
		_line(_tackle[i - 1], _tackle[i], 3)
	if not _island.is_empty():
		_boardwalk(_west_bank[-1].x - 31, _east_bank[0].x + 31)
		Art.tracks(self, _island, _island[2].x - 32, 105, true)
		Art.tracks(self, _island, _island[3].x + 23, -73, true)
	Art.tracks(self, _ground, _west_bank[0].x - 386, 274)
	Art.tracks(self, _ground, _east_bank[-1].x + 386, -274)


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
