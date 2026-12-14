extends Sprite2D

const SHEET := preload("res://assets/generated/foregrounds/wayside_works.webp")
const NOTES := ["bronze_one", "bronze_two", "bronze_three", "bronze_four", "organ_air"]
const LIGHT := preload("res://scripts/effects/WindChest.gdshader")
const BEAT := 0.235
var valves := PackedFloat32Array()
var brass: ShaderMaterial
var sequence: Tween


func _ready() -> void:
	texture = SHEET
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	region_enabled = true
	region_filter_clip_enabled = true
	region_rect = Rect2(683, 575, 543, 648)
	offset = Vector2(-7, -294)
	scale = Vector2.ONE * 0.31
	brass = ShaderMaterial.new()
	brass.shader = LIGHT
	material = brass
	GameManager.story_flag_changed.connect(_on_stroke)
	refresh()


func _on_stroke(flag: String, _active: bool) -> void:
	if flag.trim_suffix("_0").trim_suffix("_1") in NOTES:
		refresh()


func refresh() -> void:
	valves.clear()
	for id: String in NOTES:
		# A single bell survives a missed second stroke and a reload.
		var partial := GameManager.has_story_flag(id + "_0") or GameManager.has_story_flag(id + "_1")
		var strength := 1.0 if GameManager.has_story_flag(id) else (0.44 if partial else 0.0)
		valves.append(strength)
	brass.set_shader_parameter("pipes", valves)
	brass.set_shader_parameter("reed", 1.0 if GameManager.has_story_flag("whistle_free") else 0.0)


func listen() -> void:
	if sequence and sequence.is_running():
		return
	refresh()
	sequence = create_tween()
	for i in NOTES.size():
		sequence.tween_callback(_open_valve.bind(i))
		sequence.tween_method(_pump, 0.0, PI, BEAT)
	sequence.tween_callback(brass.set_shader_parameter.bind("key", -1))
	if GameManager.has_story_flag("organ_stop"):
		# The missing half-beat is for the last skier down in the well.
		sequence.tween_interval(BEAT * 0.65)
		sequence.tween_callback(SoundManager.play_home_bell.bind(true))


func _open_valve(index: int) -> void:
	brass.set_shader_parameter("key", index)
	if valves[index] >= 1.0:
		SoundManager.play_pipe(index)


func _pump(phase: float) -> void:
	brass.set_shader_parameter("pressure", sin(phase))
