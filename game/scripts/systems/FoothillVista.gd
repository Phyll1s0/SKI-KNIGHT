extends Node2D

const HOMES := preload("res://assets/generated/backgrounds/foothill_homes.webp")
const NIGHT := preload("res://assets/generated/backgrounds/foothill_reunion.webp")
const FIRN := preload("res://scripts/systems/Firn.gd")
var village := false
var reunion := false

static func aurora_visible() -> bool:
	return GameManager.has_story_flag("descent_homecoming_complete") and preload("res://scripts/systems/GlassPlate.gd").can_develop()

func _draw() -> void:
	if village:
		var home := NIGHT if reunion else HOMES
		draw_texture_rect(home,Rect2(-350,-22,1980,828),false)
		var top := PackedVector2Array([Vector2(-350,676),Vector2(1340,676)])
		var rock := PackedVector2Array([top[0],top[1],Vector2(1340,928),Vector2(-350,928)])
		draw_colored_polygon(rock,Color("#aebdce"),PackedVector2Array([Vector2(0,0.18),Vector2(1,0.18),Vector2(1,1),Vector2(0,1)]),FIRN.SECTION)
		FIRN.crest(self,top,68)
	else:
		# The distant village appears gradually as the summit trail descends.
		var columns := [0.0,0.31,0.85,1.0]
		var rows := [0.0,0.20,0.78,1.0]
		for i in 3:
			for j in 3:
				var face := PackedVector2Array()
				var uv := PackedVector2Array()
				var inks := PackedColorArray()
				for ij: Vector2i in [Vector2i(i,j),Vector2i(i+1,j),Vector2i(i+1,j+1),Vector2i(i,j+1)]:
					var p := Vector2(columns[ij.x],rows[ij.y])
					uv.append(p)
					face.append(Vector2(6320,340)+p*Vector2(2020,730))
					var tint := Color("#c8ced7")
					tint.a = 0 if ij.x in [0,3] or ij.y in [0,3] else 1
					inks.append(tint)
				draw_polygon(face,inks,uv,HOMES)
