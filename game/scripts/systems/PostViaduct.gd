extends Node2D

# Decks are drawn and collided from the same survey, local to the west abutment.
const DECKS := [
	Rect2(478, 336, 706, 18), Rect2(1228, 336, 440, 18),
]
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")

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
