extends Node2D

# The two places from the last journal spread frame the original letter.
const BOWL := preload("res://assets/generated/foregrounds/home_bowl.webp")
const BRONZE := preload("res://assets/generated/foregrounds/training_bell_foreground.png")
const PLACES := [256.0, 380.0]
var _steam := 0.0

func _ready() -> void:
	name = "Supper"
	z_index = -3
	texture_filter = TEXTURE_FILTER_LINEAR
	for x in PLACES:
		var bowl := Sprite2D.new()
		bowl.texture = BOWL
		bowl.scale = Vector2.ONE * 0.18
		bowl.position = Vector2(x, 702)
		add_child(bowl)
	_hang_bell(264, 512, Color("#603828"))
	_hang_bell(483, 482, Color("#b32b1d"))

func _hang_bell(x: float, y: float, color: Color) -> void:
	var rope := Line2D.new()
	rope.points = PackedVector2Array([Vector2(x, 405), Vector2(x, y)])
	rope.width = 2.5
	rope.default_color = color
	rope.antialiased = true
	add_child(rope)
	var bell := Sprite2D.new()
	bell.texture = BRONZE
	bell.region_enabled = true
	bell.region_rect = Rect2(256, 105, 62, 111)
	bell.region_filter_clip_enabled = true
	bell.scale = Vector2.ONE * 0.39
	bell.position = Vector2(x, y + 13)
	add_child(bell)

func _process(delta: float) -> void:
	_steam += delta
	queue_redraw()

func _draw() -> void:
	for x in PLACES:
		for offset in [-5, 5]:
			var prev := Vector2(x + offset, 695)
			for i in range(1, 13):
				var t := i / 12.0
				var curl := sin(t * 7 - _steam * 1.6 + x + offset)
				var point := Vector2(x + offset + curl * (1 + 4 * t), 695 - t * 41)
				draw_line(prev, point, Color(1.0, 0.96, 0.83, 0.22 * (1 - t)), 1.6 + t, true)
				prev = point
