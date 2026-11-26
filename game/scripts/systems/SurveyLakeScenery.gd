extends Node2D

const ART := preload("res://scripts/systems/MapVisualHelper.gd")
const BACKDROP := "res://assets/generated/backgrounds/blizzard_highlands_painterly_backdrop.png"
const INK := Color("#344952")
const TIMBER := Color("#77615a")
const SNOW := Color("#dcebe7")
const SIGNAL := Color("#be6349")

func _ready() -> void:
	var ice := Node2D.new()
	ice.name = "ShoreIceLens"
	ice.z_index = 7
	ice.draw.connect(_draw_ice.bind(ice))
	add_child(ice)
	var distance := Node2D.new()
	distance.position.x = 3800
	add_child(distance)
	ART.add_painterly_backdrop(distance, BACKDROP, "GlacialCirque", 4300, 540, 1250, Color(0.85, 0.94, 0.98, 0.70), -32)
	ART.add_mountain_layer(distance, "FarMoraine", 4300, 1220,
		PackedVector2Array([Vector2(-40,800),Vector2(400,632),Vector2(800,718),Vector2(1270,504),Vector2(1410,545),Vector2(1770,380),Vector2(2080,630),Vector2(2410,552),Vector2(2780,775),Vector2(3540,508),Vector2(4360,755)]),
		Color("#536a79"), -12, Color(0.80,0.91,0.94,0.28))
	for sign_data in [[4140,835,"测雪湖  →"],[5430,975,"湖盆  02"],[7710,813,"北岸索道"],[4890,547,"←  溢洪堤"]]:
		ART.add_world_label(self, "Sign%d" % sign_data[0], Vector2(sign_data[0], sign_data[1]-104), sign_data[2], SNOW, 128, 16, 2)

func _draw() -> void:
	# The same survey scale recurs on the shore, on the trestle and at the hoist.
	for rod in [[4140,853,86],[5060,948,84],[5630,985,134],[6460,935,95],[7120,879,78],[4890,559,72]]:
		_gauge(Vector2(rod[0],rod[1]), rod[2])
	for i in 4:
		var x := 5775.0 + i * 144
		var top := lerpf(452,426,(x-5750)/490)
		var foot := lerpf(981,936,(x-5775)/490)
		draw_line(Vector2(x,top+14), Vector2(x+5,foot), INK, 10, true)
		draw_line(Vector2(x+5,foot), Vector2(x+27,foot), TIMBER, 8)
		if i < 3:
			draw_line(Vector2(x,top+28), Vector2(x+144,top+143), TIMBER, 7, true)
			draw_line(Vector2(x,top+143), Vector2(x+144,top+18), TIMBER, 5, true)
		draw_line(Vector2(x,top), Vector2(x,top-38), INK, 5)
	draw_line(Vector2(5750,414), Vector2(6240,388), INK, 4, true)
	# Low rescue shelter and high cable station have deliberately different silhouettes.
	_hut(Vector2(5440,985), 174, 82)
	_hut(Vector2(7690,816), 236, 136)
	for anchor in [Vector2(6950,418),Vector2(7460,816)]:
		draw_line(anchor, anchor+Vector2(0,-112), INK, 9)
		draw_line(anchor+Vector2(-20,-92), anchor+Vector2(20,-105), TIMBER, 6)
		draw_circle(anchor+Vector2(0,-110), 12, INK)
		draw_circle(anchor+Vector2(0,-110), 7, SNOW, false, 2)
	draw_line(Vector2(6950,308),Vector2(7460,706),INK,3,true)
	for i in 14:
		var x := 5170 + 77*i
		var y := 934 - (i%4)*8
		draw_line(Vector2(x,y),Vector2(x+42+(i%3)*9,y-2),Color(0.72,0.87,0.90,0.36),2,true)

func _gauge(base: Vector2, height: float) -> void:
	draw_line(base,base+Vector2.UP*height,TIMBER,9)
	for i in range(1,int(height/14)):
		var at := base+Vector2.UP*i*14
		draw_line(at-Vector2(4,0),at+Vector2(8 if i%2==0 else 3,0),SNOW,3)
	var tip := base+Vector2.UP*height
	draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(30,5),tip+Vector2(0,15)]),SIGNAL)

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

func _hut(base: Vector2, width: float, height: float) -> void:
	var roof := base+Vector2.UP*height
	draw_rect(Rect2(roof-Vector2(width/2,0),Vector2(width,height)), INK)
	for i in range(1,9):
		var x := base.x-width/2+width*i/9
		draw_line(Vector2(x,roof.y+3),Vector2(x,base.y), Color("#53616a"),2)
	var window := Rect2(roof+Vector2(-width*0.30,16),Vector2(width*0.25,height*0.35))
	draw_rect(window.grow(4),TIMBER)
	draw_rect(window, Color("#e8b477"))
	draw_line(Vector2(window.get_center().x,window.position.y),Vector2(window.get_center().x,window.end.y),INK,3)
	draw_line(Vector2(window.position.x,window.get_center().y),Vector2(window.end.x,window.get_center().y),INK,2)
	draw_rect(Rect2(roof+Vector2(width*0.14,12),Vector2(width*0.21,height-12)),TIMBER)
	var cornice := PackedVector2Array([roof+Vector2(-width*0.57,4),roof+Vector2(-width*0.37,-23),roof+Vector2(width*0.52,-12),roof+Vector2(width*0.57,4)])
	draw_colored_polygon(cornice,SNOW)
	draw_line(roof+Vector2(-width*0.51,6),roof+Vector2(width*0.51,6),TIMBER,6)
	draw_line(base+Vector2(width*0.14,-8),roof+Vector2(width*0.35,16),Color("#a78a74"),4,true)
