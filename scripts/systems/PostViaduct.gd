extends Node2D

# Decks are drawn and collided from the same survey, local to the west abutment.
const DECKS := [
	Rect2(478, 336, 706, 18), Rect2(1388, 336, 280, 18),
]
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")

# A ski run from the lookout over the sentry. The low road and both
# working lifts stay clear. All bearings come from these same two decks.
const Deck := preload("res://scripts/systems/SnowCrossing.gd")
const Lantern := preload("res://scripts/systems/PassLantern.gd")
const POST_GEAR := preload("res://assets/generated/foregrounds/post_bridge_fittings.png")
const LAMP := Rect2(85, 1, 567, 1012)
const TIE := Rect2(883, 66, 125, 902)
const LINKS := Rect2(1235, 59, 118, 929)
const TAKEOFF := Vector2(5440, 450)
const CROWN := Vector2(6140, 461)
var walk: Deck
var brace: Deck


# Coordinates here share the west gorge's parent, not the local origin of
# the mail bridge. The seams are real ends of collision strips.
func bridge_gorge(terrain: Node2D, start: Vector2, east: PackedVector2Array, bed: PackedVector2Array) -> void:
	var course := PackedVector2Array([start, Vector2(4820, 372), Vector2(4940, 404),
			Vector2(5060, 426), Vector2(5180, 441), Vector2(5310, 450), TAKEOFF,
			Vector2(5515, 448), Vector2(5555, 464), Vector2(5620, 515), Vector2(5650, 534)])
	walk = _deck(terrain, "LookoutWalk", course, true)
	var footing := east.duplicate()
	var slope: PackedVector2Array = terrain.get_node("PostRoadSnowBed/Collision").polygon
	for path: PackedVector2Array in [bed, slope.slice(0, -2)]:
		for p in path:
			if p.x > footing[-1].x: footing.append(p)
	Span.span(terrain, Span.TIMBER, course.slice(0, 5), footing, -5)
	Span.span(terrain, Span.TIMBER, course.slice(4), footing, -5, true)
	# Missing the bridge lands on a timber bow. The top of the bow
	# is within a standing jump of the deck. Skiing off it also works.
	var beam := PackedVector2Array([Vector2(5821, 627), Vector2(5902, 576), Vector2(5980, 515),
			Vector2(6060, 476), CROWN, Vector2(6220, 468), Vector2(6305, 506),
			Vector2(6390, 552), Vector2(6460, 594), Vector2(6515, 614)])
	brace = _deck(terrain, "ViaductBrace", beam, false)
	_signal(walk, TAKEOFF, 100)
	_signal(brace, CROWN, 72)
	for x: float in [5830, 5910, 5994, 6090, 6210, 6330, 6428, 6506]:
		var local_x := x - brace.position.x
		var foot := Vector2(x, brace.position.y + brace.surface_y(local_x) + 8)
		var hook := Vector2(clampf(x, 5858, 6506), DECKS[0].position.y + 20)
		var long_run := x < 5870 or x > 6480
		var fitting := _piece(brace, LINKS if long_run else TIE, hook.distance_to(foot))
		fitting.position = hook.lerp(foot, 0.5) - brace.position
		fitting.rotation = (foot - hook).angle() - PI * 0.5
		fitting.show_behind_parent = true


func _deck(terrain: Node2D, id: String, path: PackedVector2Array, rope: bool) -> Deck:
	var deck := Deck.new()
	deck.name = id
	deck.position = path[0]
	deck.z_index = -2
	deck.rope_rail = rope
	for p in path:
		deck.profile.append(p - deck.position)
	terrain.add_child(deck)
	return deck


func _piece(parent: Node2D, region: Rect2, height: float) -> Sprite2D:
	var piece := Sprite2D.new()
	piece.texture = POST_GEAR
	piece.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.region_enabled = true
	piece.region_rect = region
	piece.region_filter_clip_enabled = true
	piece.scale = Vector2.ONE * height / region.size.y
	parent.add_child(piece)
	return piece


func _signal(parent: Deck, spot: Vector2, height: float) -> void:
	var lamp := _piece(parent, LAMP, height)
	lamp.name = "MailLight"
	lamp.centered = false
	lamp.offset = Vector2(-419, -982)
	lamp.position = spot - parent.position
	Lantern.spill(lamp, lamp.offset + Vector2(419, 220), Vector2(166, 137), Lantern.AMBER, 0.62)


func on_walk(foot: Vector2) -> bool:
	return _over(walk, foot)


func on_brace(foot: Vector2) -> bool:
	return foot.y > DECKS[0].position.y + 55 and _over(brace, foot)


func _over(deck: Deck, foot: Vector2) -> bool:
	var at := deck.to_local(foot)
	return at.x >= -6 and at.x <= deck.profile[-1].x + 4 and at.y <= deck.surface_y(at.x) + 36


func _ready() -> void:
	for deck: Rect2 in DECKS:
		var body := StaticBody2D.new()
		var col := CollisionShape2D.new()
		var box := RectangleShape2D.new()
		box.size = deck.size
		col.shape = box
		col.one_way_collision = true
		col.position = deck.get_center()
		body.add_child(col)
		add_child(body)
		var n := ceili(deck.size.x/178.0)
		var width := deck.size.x/n
		for i in n:
			Art.place(body,"Timber%d"%i,Art.PLANK,deck.position+Vector2((i+0.5)*width,24),
				Vector2(width+1,25))
	Art.place(self,"PostalStandard",Art.STAR,Vector2(1380,338),Vector2(99,122))
	# The valley floor is constructed by TestMap after its children enter the tree.
	_seat_piers.call_deferred()

func _seat_piers() -> void:
	var bed: CollisionPolygon2D = $"../EntryValleyTerrain/PostRoadSnowBed/Collision"
	# Both arches sit behind the inn. The last brace follows the east descent
	# instead of repeating a full-height tower beside the skier.
	var slope: PackedVector2Array = global_transform.affine_inverse() * bed.global_transform * bed.polygon.slice(0, -2)
	var approach: PackedVector2Array = $EastApproach.transform * $EastApproach.profile
	var west := PackedVector2Array([DECKS[0].position, Vector2(DECKS[0].end.x, DECKS[0].position.y)])
	var east := PackedVector2Array([DECKS[1].position]) + approach.slice(0, 3)
	Span.span(self, Span.POST, west, slope, -3)
	Span.span(self, Span.TRESTLE, east, slope, -3)
	Span.span(self, Span.GRANITE, approach.slice(2, 6), slope, -4, true)
