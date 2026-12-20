extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const SNOW := Color("#dcebe7")

func _ready() -> void:
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var bed: PackedVector2Array = $"../FloorLake/Col".polygon.slice(0,-2)
	var trestle := $"../SurveyTrestle"
	Span.span(self, Span.TRESTLE, trestle.transform * trestle.profile, bed, -2)
	for bank in [$"../ShelfWest", $"../ShelfEast"]:
		var rim: PackedVector2Array = bank.get_node("Col").polygon.slice(0,5)
		Span.span(self, Span.GRANITE, rim, bed, -2, bank == $"../ShelfEast")
	for lip in [$"../WindLip", $"../KiteRock"]:
		Span.span(self, Span.GRANITE, lip.transform * lip.profile, bed, -2, lip == $"../KiteRock")
	$"../EastDraft".mark_launch(Vector2(9668,927))
	# Anchor the far end in the bank, leaving the updraft open between piers.
	Art.place(self, "WindBrace", Art.TIMBER_PIER, Vector2(9862, 933), Vector2(116, 480), Color("#9fadba"))
	Art.place(self, "WindBreak", Art.CRAG, Vector2(10028,934), Vector2(252,615), Color("#9eb3ce"))

func _draw() -> void:
	# The same survey scale recurs on the shore, on the trestle and at the hoist.
	for rod in [[5060,948,84],[5630,985,134],[6460,935,95],[7120,879,78],[4890,559,72],[8260,745,70],[8660,806,94]]:
		_gauge(Vector2(rod[0],rod[1]), rod[2])

	# Low rescue shelter and high cable station have deliberately different silhouettes.
	Art.stamp(self,Art.WEIGH,Vector2(5440,992),Vector2(157,126),Color("#abbcd1"))
	Art.stamp(self,Art.HUT,Vector2(7690,826),Vector2(171,199),Color("#bbc8da"))

func _gauge(base: Vector2, height: float) -> void:
	draw_texture_rect_region(Art.SHEET,Rect2(base.x-height*0.25,base.y-height,height*0.74,height+5),Art.PENNANT)
	for i in range(1,int(height/14)):
		var at := base+Vector2.UP*i*14
		draw_line(at-Vector2(4,0),at+Vector2(8 if i%2==0 else 3,0),SNOW,3)
