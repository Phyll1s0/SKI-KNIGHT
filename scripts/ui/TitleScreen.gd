extends Control
## Keep the summit free of controls, even when a journey already exists.

const Ink := preload("res://scripts/ui/SummitUI.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")

@onready var start: Button = $StartBtn
@onready var medals: Button = $AchievementsBtn
@onready var options: Button = $SettingsBtn
@onready var repository: Button = $GitHubBtn
@onready var leave: Button = $QuitBtn


func _ready() -> void:
	leave.visible = not OS.has_feature("web")
	_tint_snow()
	Ink.set_title($Title, $Title.text)
	$Subtitle.text = get_window().title
	$Subtitle.add_theme_font_override("font", Ink.menu_face(0.36, 9))
	$Subtitle.draw.connect(_draw_rules)
	$Hint.add_theme_font_override("font", Ink.PRINT_FACE)
	for button in [start, medals, repository, options, leave]:
		_style(button)
	options.draw.connect(_draw_gear)
	options.focus_entered.connect(func(): $Hint.text = "设置")
	options.focus_exited.connect(func(): $Hint.text = "")
	repository.focus_exited.connect(func(): $Hint.text = "")
	_navigation()


func set_enabled(enabled: bool) -> void:
	for button in [start, medals, repository, options, leave]:
		button.disabled = not enabled


func _tint_snow() -> void:
	# Preserve the light on both shoulders of the mountain. Only the middle
	# of the slope needs a dark backing for the lettering.
	var sky := GradientTexture2D.new()
	sky.fill_to = Vector2.DOWN
	sky.gradient = Gradient.new()
	sky.gradient.offsets = PackedFloat32Array([0.0, 0.19, 0.43, 0.79, 1.0])
	sky.gradient.colors = PackedColorArray([Color("#07152cba"), Color("#10203c18"),
		Color("#0b1d3524"), Color("#071b338c"), Color("#05182ac9")])
	var shade := GradientTexture2D.new()
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(0.5, 0.51)
	shade.fill_to = Vector2(0.97, 0.51)
	shade.gradient = Gradient.new()
	shade.gradient.offsets = PackedFloat32Array([0.0, 0.44, 1.0])
	shade.gradient.colors = PackedColorArray([Color("#05152d91"), Color("#071a3582"), Color("#0a1a3300")])
	for wash in [sky, shade]:
		wash.width = 512
		wash.height = 512
		var veil := Book.image($"../BG", wash, Rect2())
		veil.stretch_mode = TextureRect.STRETCH_SCALE
		veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	if is_visible_in_tree() and TrailOptions.values.snow:
		queue_redraw()


func _draw() -> void:
	if not TrailOptions.values.snow:
		return
	var time := Time.get_ticks_msec() * 0.001
	for i in 52:
		var depth := float(i % 7) / 7.0
		var speed := time * (10.0 + 20.0 * depth)
		var x := fposmod(i * 733.0 + sin(i * 5.71) * 129.0 - speed + 11.0 * sin(time + i), size.x)
		var y := fposmod(i * 109.0 + cos(i * 8.6) * 113.0 + speed * 1.3, size.y)
		var weight := smoothstep(0.10, 0.31, absf(x / size.x - 0.5))
		draw_circle(Vector2(x, y), 0.65 + depth * 1.6, Color(0.92, 0.96, 1, weight * 0.55), true, -1, true)


func _navigation() -> void:
	# No diagonal jumps to a corner while moving between the two main choices.
	var order := [start, medals]
	if leave.visible:
		order.append(leave)
	order.append_array([repository, options])
	for i in order.size():
		var button: Button = order[i]
		button.focus_previous = button.get_path_to(order[i - 1])
		button.focus_next = button.get_path_to(order[(i + 1) % order.size()])
		button.focus_neighbor_top = button.focus_previous
		button.focus_neighbor_bottom = button.focus_next
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
	for button: Button in [start, medals]:
		button.focus_neighbor_right = button.get_path_to(options)
		if leave.visible:
			button.focus_neighbor_left = button.get_path_to(leave)
	leave.focus_neighbor_right = leave.get_path_to(medals)
	repository.focus_neighbor_right = repository.get_path_to(options)
	repository.focus_neighbor_bottom = repository.get_path_to(start)
	options.focus_neighbor_left = options.get_path_to(repository)


func _style(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "pressed", "hover", "focus", "disabled"]:
		button.add_theme_stylebox_override(state, empty)
	var primary := button == start or button == medals
	button.add_theme_font_override("font", Ink.menu_face(0.56 if primary else 0.25, 4 if primary else 0))
	button.add_theme_color_override("font_color", Ink.IVORY if primary else Color("#dbe7f2"))
	button.add_theme_color_override("font_outline_color", Color("#0a172862"))
	button.add_theme_constant_override("outline_size", 4)
	for key in ["font_focus_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(key, Ink.GOLD)
	button.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	button.mouse_entered.connect(func():
		if not button.disabled and button.is_visible_in_tree():
			button.grab_focus()
	)
	if primary:
		button.draw.connect(_draw_selection.bind(button))


func _draw_rules() -> void:
	var label: Label = $Subtitle
	var center := label.size * 0.5
	var width := label.get_theme_font("font").get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	for side in [-1, 1]:
		var end := center + Vector2(side * (width * 0.5 + 22), 0)
		label.draw_line(end, end + Vector2(side * 75, 0), Color("#ffdc99a0"), 1.4, true)
		Book.lozenge(label, end, 3.5, Ink.GOLD)


func _draw_selection(button: Button) -> void:
	if not button.has_focus():
		return
	var center := button.size * 0.5
	var span := 118 if button == start else 75
	for side in [-1, 1]:
		var p := center + Vector2(side * span, 0)
		Book.lozenge(button, p, 7, Ink.GOLD)
		button.draw_line(p + Vector2(11 * side, 0), p + Vector2(36 * side, 0), Ink.GOLD, 1.6, true)


func _draw_gear() -> void:
	var center := options.size * 0.5
	var ink := Ink.GOLD if options.has_focus() else Ink.IVORY
	var ring := PackedVector2Array()
	for tooth in 8:
		for step in 4:
			var angle: float = (tooth + [-0.25, -0.15, 0.15, 0.25][step]) * PI / 4.0
			ring.append(center + Vector2.from_angle(angle) * (17 if step in [1, 2] else 13))
	ring.append(ring[0])
	options.draw_polyline(ring, ink, 2.6, true)
	options.draw_arc(center, 5.7, 0, TAU, 32, ink, 2.6, true)
