extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/bronze_choir.webp")
enum { CASTER, STRIKER, WHEEL, CHIME }
const CUT := [Rect2(38,10,568,592),Rect2(806,9,270,609),
	Rect2(24,641,594,579),Rect2(753,693,374,471)]

static func piece(parent: Node2D, part: int, at: Vector2, height: float, pivot := Vector2(0.5,0.5)) -> Sprite2D:
	var sprite := Sprite2D.new()
	var patch: Rect2 = CUT[part]
	sprite.texture = SHEET
	sprite.region_enabled = true
	sprite.region_rect = patch
	sprite.region_filter_clip_enabled = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.position = at
	sprite.offset = (Vector2(0.5,0.5) - pivot) * patch.size
	sprite.scale = Vector2.ONE * height / patch.size.y
	parent.add_child(sprite)
	return sprite

# Check the actual active blade, not the button press or a nearby body.
static func cut_reaches(rider: CharacterBody2D, point: Vector2, padding := Vector2(15,21)) -> bool:
	if not rider.attack_area.monitoring or not rider._is_attacking: return false
	var local: Vector2 = rider.attack_collision.to_local(point).abs()
	var half: Vector2 = rider.attack_collision.shape.size * 0.5
	return local.x <= half.x + padding.x and local.y <= half.y + padding.y
