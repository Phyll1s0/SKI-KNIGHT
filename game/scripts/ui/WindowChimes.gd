extends Button

const Hardware := preload("res://scripts/systems/TrailHardware.gd")
const Song := preload("res://scripts/systems/RimSong.gd")
const PLATE := preload("res://assets/generated/backgrounds/warm_window.webp")
const REST := Color("#c3aa8c")
var lamps: Array[Hardware] = []
var _notes: Tween
var _swings: Array[Tween] = []


func _ready() -> void:
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_POINTING_HAND
	position = Vector2(128, 359)
	size = Vector2(519, 227)
	scale = Vector2.ONE * 0.80
	var photo := TextureRect.new()
	photo.texture = PLATE
	photo.mouse_filter = MOUSE_FILTER_IGNORE
	photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	photo.size = size
	photo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	photo.material = wash
	add_child(photo)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var wire := Line2D.new()
	wire.width = 1.7
	wire.antialiased = true
	wire.default_color = Color("#b28a59")
	wire.gradient = Gradient.new()
	wire.gradient.offsets = PackedFloat32Array([0.0, 0.17, 0.83, 1.0])
	wire.gradient.colors = PackedColorArray([Color("#c4986500"), Color("#cb9760"), Color("#cb9760"), Color("#c4986500")])
	add_child(wire)
	wire.add_point(Vector2(19, 3))
	for i in Song.NOTES.size():
		var lamp := Hardware.new()
		lamp.part = Hardware.Part.PENDANT
		add_child(lamp)
		lamp.position = Vector2(83 + i * 88, 20 - 2 * (i - 2) * (i - 2))
		wire.add_point(lamp.position + Vector2.DOWN)
		lamp.offset.y = lamp.region_rect.size.y * 0.5
		lamp.scale *= 0.70
		lamp.modulate = REST
		lamps.append(lamp)
		_swings.append(null)
	wire.add_point(Vector2(500, 3))
	KeybindManager.prompt_changed.connect(_caption)
	visibility_changed.connect(_silence)
	pressed.connect(listen)
	_caption()
	hide()


func offer(volume: int) -> void:
	_reset_lamps()
	visible = volume == 5 and GameManager.has_story_flag(Song.ANSWER) \
		and not StoryLogManager.moon_song.intervals.is_empty()


func _caption() -> void:
	tooltip_text = "[%s] 重听回铃" % KeybindManager.get_prompt_text("skill")


func listen() -> void:
	if not is_visible_in_tree() or (_notes and _notes.is_running()):
		return
	_notes = create_tween()
	StoryLogManager.moon_song.reply(_notes, _chime)


func _chime(index: int) -> void:
	var lamp := lamps[index]
	if _swings[index]:
		_swings[index].kill()
	lamp.modulate = Color(2.4, 2.1, 1.65)
	var sway := create_tween()
	_swings[index] = sway
	sway.tween_property(lamp, "rotation", -0.23, 0.11)
	sway.tween_property(lamp, "rotation", 0.0, 0.84).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	sway.parallel().tween_property(lamp, "modulate", REST, 0.69)


func _silence() -> void:
	if not is_visible_in_tree():
		_reset_lamps()


func _reset_lamps() -> void:
	if _notes:
		_notes.kill()
	for i in lamps.size():
		if _swings[i]:
			_swings[i].kill()
		lamps[i].modulate = REST
		lamps[i].rotation = 0.0
