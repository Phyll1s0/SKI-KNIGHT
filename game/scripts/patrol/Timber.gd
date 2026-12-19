extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/post_timber.webp")
const POST := preload("res://assets/generated/foregrounds/mail_sled.webp")
const ON_BLOCKS := Rect2(18, 52, 1064, 568)
const RUNNING := Rect2(18, 855, 1064, 479)
enum Arch { MILL, LARCH, SHOP, PULLEY, HORN, HERB, WIND, CLOCK, POST, FROST }

const Land := preload("res://scripts/patrol/Relief.gd")
const DEPOT := preload("res://assets/generated/foregrounds/post_yard_fittings.webp")
const COUNTER := Rect2(22, 6, 712, 477)
const BENCH := Rect2(746, 6, 790, 478)
const LOGS := Rect2(5, 641, 730, 363)
const BASKET := Rect2(752, 493, 784, 515)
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


static func pine_cut(host: Node2D, route: Dictionary) -> void:
	# Stagger the logging clearings; keep the face of each takeoff bare.
	var snow: PackedVector2Array = route.ground
	for x: int in [1070, 2860, 3670, 4780, 6870, 7920, 9170, 10510, 12920, 14340, 15520, 16740, 18100, 19980]:
		var trees := plant(host, COPSE, Land.foot(snow, x) + Vector2.DOWN * 58, 315 + x % 157, -9)
		trees.modulate = Color("#819db6")
		trees.flip_h = x % 7 < 4
		var foot := Land.foot(snow, x + 185)
		var fir := plant(host, PINE, foot + Vector2.DOWN * 40, 181 + x % 109, -8)
		fir.modulate = Color("#aabfd2")
	yard(host, snow, 1970, LOGS, 117)
	yard(host, snow, 9370, BASKET, 163)
	yard(host, snow, 14830, LOGS, 118)
	yard(host, snow, 20400, COUNTER, 156)


static func yard(host: Node2D, deck: PackedVector2Array, x: float, cut: Rect2, height: float) -> void:
	var stand := Polygon2D.new()
	stand.name = "Yard"
	stand.texture = DEPOT
	stand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stand.position = Land.foot(deck, x)
	stand.z_index = -6
	stand.self_modulate = Color("#a9bdcf") if cut == LOGS else Color("#c4cdda")
	Land.fit_stonework(stand, stand.position, deck, cut, height)
	host.add_child(stand)


static func mail_sled(host: Node2D, at: Vector2, broken: bool) -> Sprite2D:
	var cart := Sprite2D.new()
	cart.texture = POST
	cart.region_enabled = true
	cart.region_rect = ON_BLOCKS if broken else RUNNING
	cart.region_filter_clip_enabled = true
	cart.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cart.position = at
	cart.offset.y = -cart.region_rect.size.y * 0.5
	cart.scale = Vector2.ONE * 211.0 / ON_BLOCKS.size.x
	cart.z_index = 0 if broken else -2
	host.add_child(cart)
	return cart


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
