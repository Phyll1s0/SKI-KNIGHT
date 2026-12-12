extends Node2D

# Decks are drawn and collided from the same survey, local to the west abutment.
const DECKS := [
	Rect2(478, 336, 706, 18), Rect2(1228, 336, 440, 18),
]
const Art := preload("res://scripts/systems/AlpineStructures.gd")
const Section := preload("res://scripts/systems/RidgeContour.gd")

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
	var approach := $EastApproach
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	for pair in [Vector2(511, 855), Vector2(800, 1150), Vector2(1255, 1621)]:
		var rim := PackedVector2Array([Vector2(pair.x, 339), Vector2(pair.y, 339)])
		var abutment := PackedVector2Array([Vector2(pair.x, 519), Vector2(pair.y, 519)])
		Span.span(self, Span.MASONRY, rim, abutment, -4, pair.x == 800)
	for x in [543, 828, 1122, 1290, 1586, 1760, 1990, 2180]:
		var top := 346.0
		if x >= approach.position.x:
			top = approach.position.y + approach.surface_y(x - approach.position.x) - 7.0
		var foot := Section.height_at(bed.polygon,position.x+x) + 24
		var timber: bool = x in [828,1760,2180]
		var width := clampf((foot-top)*0.32,86,164)
		Art.place(self,"Pier%d"%x,Art.TIMBER_PIER if timber else Art.STONE_PIER,
			Vector2(x,foot),Vector2(width,foot-top),Color("#b2c4d6"),-2)
