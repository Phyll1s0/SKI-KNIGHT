extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/alpine_structures.webp")
const ARCH := Rect2(1, 5, 510, 468)
const CAIRN := Rect2(556, 71, 435, 391)
const SERAC := Rect2(1056, 6, 444, 473)
const TRESTLE := Rect2(79, 519, 350, 484)
const PLANK := Rect2(481, 728, 575, 83)
const PENNANT := Rect2(1128, 515, 378, 487)

static func place(parent: Node, id: String, piece: Rect2, foot: Vector2, size: Vector2,
		tint := Color.WHITE, layer := 0) -> Sprite2D:
	var art := Sprite2D.new()
	art.name = id
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = piece
	art.scale = size / piece.size
	art.offset = Vector2(0, -piece.size.y * 0.5)
	art.position = foot
	art.self_modulate = tint
	art.z_index = layer
	parent.add_child(art)
	return art
