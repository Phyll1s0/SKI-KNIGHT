extends Control

# Open on an already paused bench, or while the doorway covers the mountain.
# Only the latter lends us the pause. Neither path changes the saved loadout.
const Ink := preload("res://scripts/ui/SummitUI.gd")
const Folio := preload("res://scripts/ui/FieldFolio.gd")
const MOTES := preload("res://assets/generated/effects/story_chime_motes_effect.png")
const STRIKE := 0.69
const TITLE := 1.34
const HOLD := 1.90
const OUT := 0.38
const END := TITLE + HOLD + OUT
var title: String
var gain: String
var art: Texture2D
var mount := Folio.icon(Folio.MOUNT)
var elapsed := 0.0
var _resume := false
var _focus: Control

static func active(tree: SceneTree) -> bool:
	return tree.has_group("gear_reveal")

# A one-shot connection belongs to this skier, not the save. The death
# animation and the keeper's voice have the court to themselves.
static func on_departure(rider: Node, slot: EquipmentManager.Slot, label: String, effect: String) -> void:
	if is_instance_valid(rider) and rider.has_signal("passage_covered"):
		rider.passage_covered.connect(func(): play(rider, slot, label, effect), CONNECT_ONE_SHOT)

static func play(host: Node, slot: EquipmentManager.Slot, label: String, effect: String) -> void:
	var tree := host.get_tree()
	if active(tree) or SceneManager.is_transitioning():
		return
	var layer := CanvasLayer.new()
	layer.name = "Upgrade"
	layer.layer = 218
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	host.add_child(layer)
	var reveal := new()
	reveal.title = label
	reveal.gain = effect
	reveal.art = EquipmentManager.gear_icon(slot)
	layer.add_child(reveal)

func _ready() -> void:
	add_to_group("gear_reveal")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_focus = get_viewport().gui_get_focus_owner()
	get_viewport().gui_release_focus()
	_resume = not get_tree().paused
	if _resume:
		get_tree().paused = true

func _exit_tree() -> void:
	if _resume:
		get_tree().paused = false

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if not KeybindManager.fresh_press(event) or elapsed < 0.16 or event.is_echo():
		return
	if KeybindManager.panel_back(event):
		elapsed = maxf(elapsed, END - 0.16)
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact") \
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) \
			or (event is InputEventScreenTouch and event.pressed):
		elapsed = TITLE + 0.34 if elapsed < TITLE else maxf(elapsed, END - OUT)

func _process(delta: float) -> void:
	if elapsed < STRIKE and elapsed + delta >= STRIKE:
		SoundManager.play_narrative_chime()
	elapsed += delta
	if elapsed >= END:
		if is_instance_valid(_focus) and _focus.is_visible_in_tree():
			_focus.grab_focus()
		get_parent().queue_free()
		return
	queue_redraw()

func _draw() -> void:
	var veil := smoothstep(0.0, 0.28, elapsed) * (1.0 - smoothstep(END - OUT, END, elapsed))
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, veil))
	var k := minf(size.x / 1280.0, size.y / 720.0)
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * k)
	if elapsed < TITLE:
		_temper(veil * (1.0 - smoothstep(1.04, TITLE, elapsed)), k)
	else:
		var ink := smoothstep(TITLE, TITLE + 0.28, elapsed) * veil
		_center(title, Ink.title_face(title), 76, -36 + 10 * (1 - ink), ink)
		_center(gain, Ink.PRINT_FACE, 32, 58, ink * smoothstep(TITLE + 0.08, TITLE + 0.42, elapsed))

func _temper(alpha: float, k: float) -> void:
	var rise := 1.0 - pow(1.0 - minf(elapsed / STRIKE, 1.0), 3)
	var release := smoothstep(STRIKE, TITLE, elapsed)
	var flash := smoothstep(0.47, STRIKE, elapsed) * (1.0 - smoothstep(STRIKE, 1.04, elapsed))
	var seal := lerpf(284, 470, rise) + 42.0 * release
	draw_set_transform(size * 0.5, -0.35 + 0.35 * rise + 0.08 * release, Vector2.ONE * k)
	_image(mount, seal, Color(0.78, 0.9, 1.0, alpha * (0.72 + 0.28 * flash)))
	draw_set_transform(size * 0.5, 0.0, Vector2.ONE * k)
	# The two arcs close around the item, then carry the glints outwards.
	for side in [0.0, PI]:
		var arc := Vector2.RIGHT.rotated(side + rise * PI)
		var half := 0.15 + 1.37 * rise
		var radius := seal * 0.54
		draw_arc(Vector2.ZERO, radius, arc.angle() - half, arc.angle() + half, 86, Color(Ink.GOLD, alpha * 0.7), 1.8, true)
		for tip in [-1, 1]:
			Folio.lozenge(self, arc.rotated(half * tip) * radius, 6.0, Color(Ink.IVORY, alpha))
	_image(MOTES, 640 + release * 240, Color(1.0, 0.93, 0.77, alpha * (0.58 + 0.42 * flash)))
	for i in 46:
		var axis := Vector2.RIGHT.rotated(i * 2.39996)
		var strength := 0.35 + 0.65 * fmod(0.619 * i, 1.0)
		var start := axis * (172 + strength * (50 + 186 * release))
		draw_line(start, start + axis * (2 + 41 * flash * strength), Color(Ink.GOLD, strength * alpha * flash), 2, true)
	draw_set_transform(size * 0.5 + Vector2.DOWN * (1.0 - rise) * 92 * k,
		-0.25 * (1 - rise), Vector2.ONE * k)
	_image(art, 150 + 164 * rise + 32 * flash, Color(1 + flash, 1 + flash, 1 + flash, alpha))

func _image(image: Texture2D, width: float, tint: Color) -> void:
	var span := image.get_size() * (width / image.get_width())
	draw_texture_rect(image, Rect2(-0.5 * span, span), false, tint)

func _center(words: String, face: Font, px: int, y: float, alpha: float) -> void:
	var width := face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var base := (face.get_ascent(px) - face.get_descent(px)) * 0.5
	draw_string(face, Vector2(-0.5 * width, y + base), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(Color.WHITE, alpha))
