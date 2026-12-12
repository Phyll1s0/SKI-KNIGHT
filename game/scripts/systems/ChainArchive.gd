extends StaticBody2D

const ART := preload("res://scripts/systems/AlpineStructures.gd")
const ICE := preload("res://assets/generated/terrain/cave_blue_wall_surface.png")
# One outline for the overhanging ice and its solid inner wall.
const VAULT := [
	Vector2(2380, 180), Vector2(2380, 56), Vector2(3290, 56),
	Vector2(3240, 277), Vector2(3194, 441), Vector2(3160, 488),
	Vector2(3135, 488), Vector2(3135, 349), Vector2(3091, 256),
	Vector2(3031, 208), Vector2(2930, 194), Vector2(2751, 168),
	Vector2(2600, 161), Vector2(2474, 177)
]

func _ready() -> void:
	name = "ChainArchive"
	z_index = -2
	var edge := CollisionPolygon2D.new()
	edge.polygon = PackedVector2Array(VAULT)
	add_child(edge)
	ART.place(self, "Buttress", ART.CRAG, Vector2(3156, 491), Vector2(137, 373), Color("#82b3d3"))
	for i in 3:
		var pendant := ART.place(self, "Pendant%d" % i, ART.SERAC, VAULT[10 + i] + Vector2.UP * 21,
			Vector2(153, [102, 66, 124][i]), Color("#76aec8"))
		pendant.scale.y *= -1
		pendant.flip_h = i == 1

func _draw() -> void:
	var uv := PackedVector2Array()
	for pt in VAULT:
		uv.append((pt - Vector2(2375, 0)) / Vector2(930, 620))
	draw_colored_polygon(PackedVector2Array(VAULT), Color("#80a8bd"), uv, ICE)
