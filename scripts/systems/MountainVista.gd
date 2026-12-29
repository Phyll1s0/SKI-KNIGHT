extends CanvasLayer

const NEAR := preload("res://assets/generated/backgrounds/near_divides.webp")
const VIEWS := [
	"res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png",
	"res://assets/generated/backgrounds/glacier_gorge.webp",
	"res://assets/generated/backgrounds/blizzard_highlands_painterly_backdrop.png",
	"res://assets/generated/backgrounds/aurora_spire.png",
	"res://assets/generated/backgrounds/ice_cave_painterly_backdrop.png"]
const LIGHT := [Color("#e5ecf4"), Color("#f4f7ff"), Color("#b8c7d9"), Color("#ced0df"), Color("#7390aa")]

var horizon := Sprite2D.new()
var divide := Sprite2D.new()
var distance: float
var glacier := false
var cave := false
var summit := false

func configure(zone: int, length: float) -> void:
	name = "MountainVista"
	layer = -2
	distance = length if length > 0 else 8000.0
	glacier = zone == 1
	summit = zone == 3
	cave = zone == 4
	horizon.name = "Horizon"
	horizon.texture = load(VIEWS[zone])
	horizon.modulate = LIGHT[zone]
	divide.name = "NearDivide"
	divide.texture = NEAR
	divide.region_enabled = true
	divide.region_filter_clip_enabled = true
	divide.region_rect = Rect2(0, 530, 1536, 452) if zone in [1,4] else Rect2(0, 0, 1536, 509)
	divide.modulate = Color("#6484a4", 0.58) if cave else Color(LIGHT[zone], 0.86)
	if summit:
		horizon.modulate = Color("#f3f6ff")
		divide.modulate = Color("#8d99bf")
	if glacier: divide.modulate = Color("#7798b3", 0.58)
	for plane in [horizon, divide]:
		plane.centered = false
		plane.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		add_child(plane)

func _ready() -> void:
	_process(0.0)

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_2d()
	if not camera: return
	var center := camera.get_screen_center_position()
	var screen := get_viewport().get_visible_rect().size
	var progress := clampf(center.x / distance, 0, 1)
	var height := clampf(center.y / (1750.0 if cave else 1060.0), 0, 1)
	# One painting spans the entire chapter. Only the overscan moves, so neither
	# passing a room boundary nor zooming the camera can expose a texture edge.
	var image := horizon.texture.get_size()
	var zoom := maxf(screen.x * (1.20 if glacier or summit else 1.38) / image.x, screen.y * 1.12 / image.y)
	horizon.scale = Vector2.ONE * zoom
	horizon.position = (screen - image * zoom) * Vector2(progress, 0.02 + height * 0.32 if glacier or summit else 0.20 + 0.6 * height)
	var frame := divide.region_rect.size
	var scale_factor := maxf(screen.x * 2.16 / frame.x, screen.y * 0.83 / frame.y)
	if summit:
		# Keep the nearer ridge below the skyline; its peaks must occlude
		# the distant valleys, never double the silhouette of the moon.
		scale_factor = maxf(screen.x * 1.29 / frame.x, screen.y * 0.56 / frame.y)
		divide.scale = Vector2.ONE * scale_factor
		divide.position = Vector2((screen.x - frame.x * scale_factor) * progress,
				screen.y * (1.13 - height * 0.13) - frame.y * scale_factor)
		return
	divide.scale = Vector2.ONE * scale_factor
	# The tall glacier horns belong outdoors. Keep only the low moraine in
	# the cave so the stone bridge and entrance lantern read against open air.
	var drift := lerpf(0.27, 0.73, progress) if cave else progress
	divide.position = Vector2((screen.x - frame.x * scale_factor) * drift,
			screen.y * (1.26 - height * 0.24) - frame.y * scale_factor)
