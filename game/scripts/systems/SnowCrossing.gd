extends StaticBody2D

# Surveyed top edge in local coordinates, west to east. Undersides are passable.
@export var profile := PackedVector2Array()
@export var rope_rail := false
@export var externally_skinned := false
const WOOD := Color("#675248")
const STEEL := Color("#425966")
const POWDER := Color("#e4f1f4")

func _ready() -> void:
	for i in range(1, profile.size()):
		var a := profile[i - 1]
		var b := profile[i]
		assert(b.x > a.x)
		var face := CollisionPolygon2D.new()
		face.one_way_collision = true
		face.polygon = PackedVector2Array([a, b, b + Vector2.DOWN * 13, a + Vector2.DOWN * 13])
		add_child(face)

func surface_y(x: float) -> float:
	for i in range(1, profile.size()):
		if x <= profile[i].x:
			var a := profile[i - 1]
			var b := profile[i]
			return lerpf(a.y, b.y, clampf((x - a.x) / (b.x - a.x), 0, 1))
	return profile[-1].y

func _draw() -> void:
	if externally_skinned or profile.size() < 2:
		return
	var end := profile[-1].x
	for i in range(1, profile.size()):
		var a := profile[i - 1]
		var b := profile[i]
		draw_colored_polygon(PackedVector2Array([a, b, b + Vector2.DOWN * 13, a + Vector2.DOWN * 13]), WOOD)
		draw_line(a + Vector2.DOWN * 12, b + Vector2.DOWN * 12, STEEL, 3, true)
	for x in range(0, int(end), 18):
		var y := surface_y(x)
		draw_line(Vector2(x, y + 3), Vector2(x - 1, y + 10), STEEL, 1.5)
		draw_line(Vector2(x + 3, y + 3), Vector2(x + 12, surface_y(x + 12) + 3), Color("#b99c7a"), 2, true)
	draw_polyline(profile, POWDER, 4, true)
	if rope_rail:
		var last := Vector2(0, surface_y(0) - 37)
		var spans := ceili(end / 95.0)
		for i in range(spans + 1):
			var x := end * i / spans
			var base := Vector2(x, surface_y(x))
			var top := base - Vector2(0, 37)
			draw_line(top, base + Vector2.DOWN * 7, WOOD, 4, true)
			if i > 0:
				draw_polyline(PackedVector2Array([last, (last + top) * 0.5 + Vector2.DOWN * 6, top]), STEEL, 2, true)
			last = top
