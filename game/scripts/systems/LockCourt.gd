extends Node2D

const PLATES := preload("res://assets/generated/backgrounds/keeper_courts.webp")
const ROCK := preload("res://assets/generated/terrain/cave_blue_wall_surface.png")
const FIRN := preload("res://scripts/systems/Firn.gd")
const ART := preload("res://scripts/systems/AlpineStructures.gd")
const CROSSING := preload("res://scripts/systems/SnowCrossing.gd")
var deep := false
var span := 0.0

static func install(arena: Node, floor_body: StaticBody2D, gate: StaticBody2D, underground: bool) -> void:
	var hall := new()
	hall.deep = underground
	hall.name = "PaintedCourt"
	var floor_size: Vector2 = floor_body.get_node("Col").shape.size
	hall.span = floor_size.x
	hall.position = floor_body.position-floor_size*0.5
	hall.texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	hall.z_index = -2
	arena.add_child(hall)
	floor_body.get_node("Visual").hide()
	var gate_art := gate.get_node("Visual") as Polygon2D
	gate_art.color = Color(1,1,1,0)
	ART.place(gate_art,"Portcullis",ART.GRILLE,Vector2(0,150),Vector2(64,300))
	# A single, pass-through shoulder near each end; the middle remains a clear ski lane.
	for side in 2:
		var perch := CROSSING.new()
		perch.name = ["WestGallery","EastGallery"][side]
		var w := 78.0 if underground else 106.0
		var h := 62.0 if underground else 80.0
		perch.position = hall.position + Vector2(92 if side==0 else hall.span-w-37,-h)
		perch.profile = PackedVector2Array([Vector2.ZERO,Vector2(w,0)])
		arena.add_child(perch)
		ART.place(perch,"Pier",ART.STONE_PIER,Vector2(w*0.5,h+2),Vector2(39,h+2),Color("#b7c7d0"),-1)

func _draw() -> void:
	var height := 520.0 if deep else 430.0
	var left := -165.0
	var width := span+330
	var cols := [0.0,0.14,0.86,1.0]
	var rows := [0.0,0.17,0.81,1.0]
	for i in 3:
		for j in 3:
			var face := PackedVector2Array()
			var uv := PackedVector2Array()
			var inks := PackedColorArray()
			for ij: Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
				var u: float = cols[ij.x]
				var v: float = rows[ij.y]
				face.append(Vector2(left+width*u,80-height+height*v))
				uv.append(Vector2(u,(0.006+0.988*v+float(deep))*0.5))
				var ink := Color("#aebac4") if deep else Color("#c5cdd1")
				ink.a = 0.0 if ij.x in [0,3] or ij.y in [0,3] else 1.0
				inks.append(ink)
			draw_polygon(face,inks,uv,PLATES)
	var slab := PackedVector2Array([Vector2.ZERO,Vector2(span,0),Vector2(span,37)])
	for i in range(12,-1,-1):
		slab.append(Vector2(span*i/12.0,56+14*cos(i*1.7)))
	var uv := PackedVector2Array()
	for pt in slab: uv.append((pt+global_position)/Vector2(750,570))
	draw_colored_polygon(slab,Color("#a4b9c6"),uv,ROCK)
	FIRN.crest(self,PackedVector2Array([Vector2.ZERO,Vector2(span,0)]),42)
