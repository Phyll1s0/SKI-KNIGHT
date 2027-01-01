extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/bronze_foundry.png")
enum { LADLE, HEARTH, CART, DRUM }
const CUTS := [Rect2(53, 16, 585, 451), Rect2(800, 40, 707, 401),
		Rect2(54, 515, 651, 490), Rect2(905, 505, 494, 497)]
const PINS := [Vector2(411, 259), Vector2(1154, 428), Vector2(398, 992), Vector2(1151, 752)]
const SPOUT := Vector2(76, 133)
const EYES := [Vector2(230, 59), Vector2(592, 58)]


static func piece(parent: Node2D, kind: int, position: Vector2, size: float, z := 0) -> Sprite2D:
	var prop := Sprite2D.new()
	prop.texture = SHEET
	prop.region_enabled = true
	prop.region_filter_clip_enabled = true
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.region_rect = CUTS[kind]
	prop.centered = false
	prop.offset = CUTS[kind].position - PINS[kind]
	prop.scale = Vector2.ONE * size / CUTS[kind].size.y
	prop.z_index = z
	prop.position = position
	parent.add_child(prop)
	return prop


static func chain(canvas: Node2D, top: Vector2, bottom: Vector2, width := 7.5) -> void:
	var n := maxi(1, roundi(top.distance_to(bottom) / (width * 1.21)))
	for i in n:
		var a := top.lerp(bottom, (i - 0.2) / n)
		var b := top.lerp(bottom, (i + 1.2) / n)
		var w := width if i % 2 else width * 0.56
		canvas.draw_line(a, b, Color("#201e2e"), w + 1.6, true)
		canvas.draw_line(a, b, Color("#855541"), w, true)
		canvas.draw_line(a + Vector2.LEFT * w * 0.22, b + Vector2.LEFT * w * 0.22,
				Color("#e5a856"), 1.1, true)
		if i % 2:
			canvas.draw_line(a.lerp(b, 0.17), b.lerp(a, 0.16), Color("#292236"), w * 0.53, true)
