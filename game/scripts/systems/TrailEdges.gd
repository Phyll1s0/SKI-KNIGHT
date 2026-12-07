extends RefCounted

const SHEET := preload("res://assets/generated/terrain/track_edges.webp")
const SLATE := Rect2(28, 144, 726, 118)
const ICE := Rect2(784, 141, 724, 139)
const SUNSET := Rect2(25, 387, 732, 125)
const CAVE := Rect2(783, 388, 729, 128)
const PULLEY := Rect2(223, 628, 375, 332)
const POST := Rect2(1006, 562, 353, 424)
const REGIONS := [SLATE, ICE, SLATE, SUNSET, CAVE]
# Never dress invisible walls, shutters or the underside of a room as snow.
const SHELVES := ["HighStep*", "HighExitStep*", "UpperCorridor*", "RightClimbLanding",
	"SortingHatchEast", "SecretRoom", "MidPlat*", "MidBridge*", "DeepPlat*", "UpperExit*",
	"HighRidge*", "HighCorridor", "HighExitPlatform", "HiddenRoomFloor", "ShelfA", "ShelfB"]

static func piece(parent: Node2D, rect: Rect2, size: Vector2) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = rect
	art.scale = size / rect.size
	parent.add_child(art)
	return art

static func install(map: Node2D, zone: int) -> void:
	for body in map.get_children():
		if not body is StaticBody2D or body is AnimatableBody2D: continue
		if not SHELVES.any(func(pattern): return String(body.name).match(pattern)): continue
		var col := body.get_node_or_null("Col") as CollisionShape2D
		if not col or col.disabled or not col.shape is RectangleShape2D: continue
		for skin in body.get_children():
			if skin is Polygon2D or String(skin.name).ends_with("SurfaceSnow"):
				skin.hide()
		var size: Vector2 = col.shape.size
		var depth := clampf(size.x * 0.19, 20.0, size.y + 14.0)
		var shelf := piece(col, REGIONS[zone], Vector2(size.x, depth))
		shelf.name = "SnowShelf"
		shelf.position.y = (depth - size.y) * 0.5 - 0.8
		shelf.z_index = -1
