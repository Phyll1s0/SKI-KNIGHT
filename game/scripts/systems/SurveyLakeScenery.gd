extends Node2D

const Art := preload("res://scripts/systems/AlpineStructures.gd")

const INK := Color("#344952")
const SNOW := Color("#dcebe7")

func _ready() -> void:
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	var bed: PackedVector2Array = $"../FloorLake/Col".polygon.slice(0,-2)
	for lip in [$"../WindLip", $"../KiteRock"]:
		Span.span(self, Span.GRANITE, lip.transform * lip.profile, bed, -2, lip == $"../KiteRock")
	$"../EastDraft".mark_launch(Vector2(9792,929))
	# Anchor the far end in the bank, leaving the updraft open between piers.
	Art.place(self, "WindBrace", Art.TIMBER_PIER, Vector2(9862, 933), Vector2(116, 480), Color("#9fadba"))
	Art.place(self, "WindBreak", Art.CRAG, Vector2(10028,934), Vector2(252,615), Color("#9eb3ce"))
	var ice := Node2D.new()
	ice.name = "ShoreIceLens"
	ice.z_index = 7
	ice.draw.connect(_draw_ice.bind(ice))
	add_child(ice)

func _draw() -> void:
	# The same survey scale recurs on the shore, on the trestle and at the hoist.
	for rod in [[5060,948,84],[5630,985,134],[6460,935,95],[7120,879,78],[4890,559,72],[8260,745,70],[8660,806,94]]:
		_gauge(Vector2(rod[0],rod[1]), rod[2])
	for i in 4:
		var x := 5775.0 + i * 144
		var top := lerpf(452,426,(x-5750)/490)
		var foot := lerpf(981,936,(x-5775)/490)
		draw_texture_rect_region(Art.SHEET,Rect2(x-69,top+4,138,foot-top+4),Art.TRESTLE,Color("#94a8bf"))
		draw_line(Vector2(x,top), Vector2(x,top-38), INK, 5)
	draw_line(Vector2(5750,414), Vector2(6240,388), INK, 4, true)
	# Low rescue shelter and high cable station have deliberately different silhouettes.
	Art.stamp(self,Art.WEIGH,Vector2(5440,992),Vector2(157,126),Color("#abbcd1"))
	Art.stamp(self,Art.HUT,Vector2(7690,826),Vector2(171,199),Color("#bbc8da"))
	for i in 14:
		var x := 5170 + 77*i
		var y := 934 - (i%4)*8
		draw_line(Vector2(x,y),Vector2(x+42+(i%3)*9,y-2),Color(0.72,0.87,0.90,0.36),2,true)

func _gauge(base: Vector2, height: float) -> void:
	draw_texture_rect_region(Art.SHEET,Rect2(base.x-height*0.25,base.y-height,height*0.74,height+5),Art.PENNANT)
	for i in range(1,int(height/14)):
		var at := base+Vector2.UP*i*14
		draw_line(at-Vector2(4,0),at+Vector2(8 if i%2==0 else 3,0),SNOW,3)

func _draw_ice(ice: Node2D) -> void:
	var bed: PackedVector2Array = get_node("../FloorLake/Col").polygon
	var prev := Vector2.ZERO
	var prev_depth := 0.0
	for i in 37:
		var t := i/36.0
		var x := lerpf(5120,6180,t)
		var surface := Vector2(x,985)
		for j in range(1,bed.size()):
			if bed[j-1].x <= x and x <= bed[j].x:
				surface.y = remap(x,bed[j-1].x,bed[j].x,bed[j-1].y,bed[j].y) - 3
				break
		var depth := 2.0 + sin(PI*t)*(96.0 + 9.0*sin(t*13))
		if i > 0:
			var rim := Color("#c1edf0")
			var deep := Color(0.19,0.49,0.58,0.12)
			ice.draw_polygon(PackedVector2Array([prev,surface,surface+Vector2.DOWN*depth,prev+Vector2.DOWN*prev_depth]),PackedColorArray([rim,rim,deep,deep]))
			if i in [3,4,12,17,18,19,29]:
				ice.draw_line(prev+Vector2(1,4),surface+Vector2(-3,3),Color(0.91,0.98,0.97,0.48),1.2,true)
			if i in [4,11,14,23,32]:
				var side := -1.0 if i%2 == 0 else 1.0
				var bend := surface+Vector2(side*(5+i%7),6+i%9)
				var fork := bend+Vector2(-side*(5+i%4),9+i%8)
				ice.draw_polyline(PackedVector2Array([surface,bend,fork,fork+Vector2(side*(3+i%11),depth*(0.12+0.013*i))]),Color(0.89,0.99,1,0.46),1.5,true)
				if i != 14:
					ice.draw_line(bend,bend+Vector2(side*(11+i%13),4+i%8),Color(0.90,0.97,1,0.41),1.1,true)
		prev = surface
		prev_depth = depth
