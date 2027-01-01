extends RefCounted

# The bandage matches the white roll under the red flap of the piste kit.
const SHEET := "res://assets/generated/foregrounds/station_signals.png"
const ROLL := Rect2(34, 113, 450, 295)
const FLASK := Rect2(593, 23, 365, 452)
const WHEEL := Rect2(1055, 28, 445, 443)
const BELL := Rect2(47, 512, 423, 490)
const MAST := Rect2(607, 511, 322, 500)
const WICK := Rect2(1155, 543, 254, 444)


static func fit(art: Sprite2D, cell: Rect2, height: float) -> void:
	art.texture = load(SHEET)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = cell
	art.scale = Vector2.ONE * height / cell.size.y


static func piece(host: Node, cell: Rect2, height: float, center: Vector2) -> Sprite2D:
	var art := Sprite2D.new()
	fit(art, cell, height)
	art.position = center
	host.add_child(art)
	return art
