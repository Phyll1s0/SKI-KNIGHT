extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/post_timber.webp")
enum { SLED, MEDICINE, LANTERN, PINE, COPSE, LOG, BRAKE, BUFFER, RACK }
const CUTS := [
	Rect2(6, 89, 456, 275),
	Rect2(469, 3, 344, 393),
	Rect2(935, 1, 228, 400),
	Rect2(53, 414, 314, 409),
	Rect2(434, 412, 376, 412),
	Rect2(835, 517, 411, 217),
	Rect2(27, 829, 334, 408),
	Rect2(415, 886, 420, 301),
	Rect2(866, 818, 370, 425)
]


static func plant(host: Node2D, part: int, foot: Vector2, height: float, layer := -2) -> Sprite2D:
	var cut: Rect2 = CUTS[part]
	var prop := Sprite2D.new()
	prop.texture = SHEET
	prop.region_enabled = true
	prop.region_rect = cut
	prop.region_filter_clip_enabled = true
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.scale = Vector2.ONE * height / cut.size.y
	prop.position = foot
	prop.offset.y = -cut.size.y * 0.5
	prop.z_index = layer
	host.add_child(prop)
	return prop
