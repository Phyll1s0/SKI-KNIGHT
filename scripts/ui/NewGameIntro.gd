extends Control

const INK := preload("res://scripts/ui/SummitUI.gd")
const GAME_SCENE_PATH := "res://scenes/maps/IntroCabin.tscn"
const SLEIGH := preload("res://assets/generated/backgrounds/mail_sleigh.webp")
const LAST_LINE := "师父的铃，整夜没响。"
const DURATION := 5.1
var _time := 0.0
var _shade := GradientTexture2D.new()
var _leaving := false
var _arrival: Array[Resource] = []

@onready var intro_label: Label = $IntroLabel

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_shade.fill_to = Vector2.DOWN
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0.0, 0.42, 0.78, 1.0])
	_shade.gradient.colors = PackedColorArray([Color("#12223540"), Color("#12223500"),
		Color("#060e1ed6"), Color("#050d19f5")])
	# Keep both lines in the same face even if only one fits the brush subset.
	intro_label.add_theme_font_override("font", INK.title_face(intro_label.text + LAST_LINE))
	intro_label.add_theme_font_size_override("font_size", 39)
	intro_label.modulate.a = 0
	_prepare_cabin()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()
	if _leaving: return
	if _time < 2.65:
		intro_label.modulate.a = smoothstep(0.38, 0.94, _time) * (1.0 - smoothstep(2.23, 2.65, _time))
	else:
		intro_label.text = LAST_LINE
		intro_label.modulate.a = smoothstep(2.65, 3.12, _time) * (1.0 - smoothstep(4.65, DURATION, _time))
	if _time >= DURATION:
		_enter_cabin()

func _draw() -> void:
	# First of six painted mail stops. Follow the tracks back to the empty sleigh.
	var frame := Rect2(Vector2.ZERO, SLEIGH.get_size() / Vector2(2, 3)).grow(-4)
	var progress := smoothstep(0, DURATION + 0.5, _time)
	var scale_to_fill := maxf(size.x / frame.size.x, size.y / frame.size.y)
	var span := size / (scale_to_fill * lerpf(1.01, 1.135, progress))
	var offset := (frame.size - span) * Vector2(0.3 - progress * 0.2, 0.45)
	draw_texture_rect_region(SLEIGH, Rect2(Vector2.ZERO, size), Rect2(frame.position + offset, span),
		Color("#adbddb").lerp(Color.WHITE, progress))
	if TrailOptions.values.snow:
		for i in 72:
			var speed := 18.0 + (i % 6) * 9
			var at := Vector2(fposmod(i * 537.3 - _time * speed * 0.48, size.x),
				fposmod(i * 113.7 + _time * speed, size.y))
			draw_circle(at, speed * 0.034, Color(1, 0.97, 0.91, 0.66), true, -1, true)
	draw_texture_rect(_shade, Rect2(Vector2.ZERO, size), false)

# A threaded request still blocks on single-threaded Web. Warm the large
# dependencies one frame at a time while the opening line is already visible.
func _prepare_cabin() -> void:
	for path in ["res://scenes/player/Player.tscn", "res://scenes/ui/Minimap.tscn",
			"res://scenes/ui/StoryLog.tscn", "res://scenes/ui/HUD.tscn", GAME_SCENE_PATH]:
		await get_tree().process_frame
		if _leaving:
			return
		_arrival.append(load(path))

func _input(event: InputEvent) -> void:
	if SceneManager.is_transitioning() or _leaving:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("jump") \
			or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed):
		get_viewport().set_input_as_handled()
		_enter_cabin()

func _enter_cabin() -> void:
	if not _leaving:
		_leaving = true
		SceneManager.go_to(GAME_SCENE_PATH)
