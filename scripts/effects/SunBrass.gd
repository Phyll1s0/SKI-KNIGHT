extends RefCounted

# The pivot on the wheel and the striker on each bell are in world art
# coordinates, so their hit points stay on the metal as the parts turn.
const SHEET := preload("res://assets/generated/foregrounds/sun_carriage.png")
enum { GONG, RUNNER, BELL, PENDANT, STUD, LOOP }
const CELLS := [
	Rect2(36, 10, 552, 551), Rect2(625, 200, 611, 216),
	Rect2(91, 568, 449, 678), Rect2(787, 558, 271, 648),
	Rect2(885, 318, 94, 94), Rect2(879, 559, 80, 80)]
const PINS := [Vector2(312, 285), Vector2(931, 226), Vector2(315, 603),
		Vector2(922, 591), Vector2(932, 365), Vector2(919, 598)]


static func piece(on: Node2D, id: int, at: Vector2, width: float, layer := 0) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_rect = CELLS[id]
	art.region_filter_clip_enabled = true
	art.centered = false
	art.offset = art.region_rect.position - PINS[id]
	art.position = at
	art.scale = Vector2.ONE * width / art.region_rect.size.x
	art.z_index = layer
	on.add_child(art)
	return art


static func chain(on: Node2D, end: Vector2, drop: float) -> void:
	var top := end + Vector2.UP * drop
	on.draw_line(top, end, Color("#251925"), 5.4, true)
	on.draw_line(top + Vector2.LEFT, end + Vector2.LEFT, Color("#a1784c"), 1.7, true)
	for i in int(drop / 21):
		var yoke := end + Vector2.UP * (12 + i * 21)
		on.draw_line(yoke - Vector2(3, -2), yoke + Vector2(2, -1), Color("#d5a057"), 2.2, true)
