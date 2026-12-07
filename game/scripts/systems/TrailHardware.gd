extends Sprite2D

enum Part { BRAZIER, FLAME, VANE, WINCH, BLUE_LAMP, POST, CACHE, EMPTY_CACHE, SPIKES, LIFT, COIN, PENDANT }
const REGIONS := [
	Rect2(32,113,320,202), Rect2(414,7,315,318), Rect2(780,6,319,331), Rect2(1149,32,380,294),
	Rect2(89,352,209,318), Rect2(441,345,249,330), Rect2(795,409,320,248), Rect2(1190,357,306,311),
	Rect2(6,797,371,122), Rect2(393,823,367,67), Rect2(837,726,246,253), Rect2(1289,694,113,301)
]
const SIZES := [
	Vector2(86,54), Vector2(58,62), Vector2(115,116), Vector2(107,84),
	Vector2(51,78), Vector2(64,86), Vector2(66,51), Vector2(66,67),
	Vector2(120,33), Vector2(202,23), Vector2(25,25), Vector2(24,60)
]

@export var part: Part
@export var grounded := false

func _ready() -> void:
	# GoldPickup is preloaded by an autoload before first-run texture import.
	texture = load("res://assets/generated/foregrounds/trail_hardware.webp")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	region_enabled = true
	region_filter_clip_enabled = true
	display(part)
	set_physics_process(grounded)

func display(piece: Part) -> void:
	part = piece
	region_rect = REGIONS[part]
	scale = SIZES[part] / region_rect.size
	offset = Vector2(0, -region_rect.size.y * 0.5) if part != Part.COIN else Vector2.ZERO

func set_lit(lit: bool) -> void:
	if lit:
		material = null
	else:
		var cold := ShaderMaterial.new()
		cold.shader = preload("res://scripts/effects/ColdGlass.gdshader")
		material = cold

func _physics_process(_delta: float) -> void:
	# Only paint moves. The map owns all collision shapes and interaction radii.
	var ray := PhysicsRayQueryParameters2D.create(global_position + Vector2.UP * 38,
			global_position + Vector2.DOWN * 100, 1)
	var hit := get_world_2d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.normal.y < -0.45:
		global_position.y = hit.position.y + 3.0
		if part in [Part.WINCH, Part.CACHE, Part.EMPTY_CACHE]:
			rotation = hit.normal.angle() + PI * 0.5
	set_physics_process(false)
