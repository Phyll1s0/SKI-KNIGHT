extends Sprite2D

const FUR := preload("res://assets/generated/animation/glacier_otter.png")
const FRAMES := [
	Rect2(5,142,374,94), Rect2(388,136,345,98), Rect2(772,124,332,112), Rect2(1160,104,335,133),
	Rect2(7,411,338,179), Rect2(387,380,346,170), Rect2(768,396,362,147), Rect2(1159,403,355,187),
	Rect2(18,698,293,263), Rect2(396,693,296,268), Rect2(779,683,312,278), Rect2(1166,705,290,256)
]
# Keep the shoulders level on the glide and the hind feet planted on the toss.
const PIVOT := [
	Vector2(240,226), Vector2(605,225), Vector2(984,226), Vector2(1366,226),
	Vector2(222,566), Vector2(603,505), Vector2(984,514), Vector2(1371,566),
	Vector2(219,951), Vector2(595,951), Vector2(975,951), Vector2(1365,951)
]


func _init() -> void:
	texture = FUR
	centered = false
	region_enabled = true
	region_filter_clip_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func pose(at: Vector2, frame_number: int, side: int, angle: float) -> void:
	position = at
	scale = Vector2(side, 1) * 0.246
	rotation = angle
	region_rect = FRAMES[frame_number]
	offset = region_rect.position - PIVOT[frame_number]
