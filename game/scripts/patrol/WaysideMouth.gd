extends "res://scripts/systems/TrailProp.gd"

const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const VALLEYS := preload("res://assets/generated/foregrounds/wayside_valleys.webp")
const HEIGHTS := preload("res://assets/generated/foregrounds/wayside_heights.webp")
const SKY := preload("res://assets/generated/foregrounds/wayside_sky.webp")
const WORKS := preload("res://assets/generated/foregrounds/wayside_works.webp")
const SKYLIGHTS := preload("res://assets/generated/foregrounds/skylight_returns.webp")
const LIGHT := preload("res://scripts/effects/WaysideLight.gdshader")
const TINT := [Color("#dbd9d9"), Color("#bee1f2"), Color("#ddd9e3"), Color("#a9c3d7"), Color("#e6e2ed")]
const PASS := [
	Rect2(0, 516, 512, 462), Rect2(1, 0, 615, 573), Rect2(512, 516, 512, 462),
	Rect2(1024, 516, 512, 462), Rect2(622, 0, 623, 573)
]
const ROW := [Vector2(0, 486), Vector2(500, 496), Vector2(0, 488), Vector2(494, 486), Vector2(0, 494)]

var plate := ""
var light: ShaderMaterial
var arch: Polygon2D
var _shutter: Tween


func _ready() -> void:
	set_physics_process(false)
	var door := get_parent()
	var side := door.get_parent()
	var chapter: int = side.book.chapter - 1
	plate = door.connection.get("trailhead", door.connection.get("return_line", ""))
	var section: Rect2 = PASS[chapter]
	arch = Polygon2D.new()
	arch.name = "Lintel"
	arch.texture = WORKS if chapter in [1, 4] else SKY
	if door.connection.has("skylight"):
		arch.texture = SKYLIGHTS
		section = Rect2(1 if chapter == 2 else 888, 0, 885, 873)
	elif not plate.is_empty():
		var col: int = Prints.PLATES[plate][1]
		var band: Vector2 = ROW[chapter]
		section = Rect2(col * 512, band.x, 512, band.y)
		arch.texture = [VALLEYS, VALLEYS, HEIGHTS, HEIGHTS, SKY][chapter]
		GameManager.story_flag_changed.connect(_reply)
	arch.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	arch.self_modulate = TINT[chapter]
	add_child(arch)
	const Land := preload("res://scripts/patrol/Relief.gd")
	Land.fit_stonework(arch, door.position, side._support(door.position), section, 219.0 if plate.is_empty() else 202.0)
	light = ShaderMaterial.new()
	light.shader = LIGHT
	light.set_shader_parameter("base_uv", section.position / arch.texture.get_size())
	light.set_shader_parameter("span_uv", section.size / arch.texture.get_size())
	light.set_shader_parameter("main_pass", plate.is_empty())
	light.set_shader_parameter("back", door.connection.returning)
	arch.material = light
	_install_barrier(false)
	barrier.scale = Vector2(0.48, 0.37)
	if chapter == 3:
		side.lamps.append(self)


func _reply(key: String, done: bool) -> void:
	if key == plate:
		light.set_shader_parameter("lit", done)


func set_barred(closed: bool) -> void:
	light.set_shader_parameter("lit", not closed if plate.is_empty() else GameManager.has_story_flag(plate))
	if arch.texture != SKYLIGHTS:
		super.set_barred(closed)
		return
	# A return visit loads the open arch directly; only the pickup moves the shutter.
	if _shutter and _shutter.is_running():
		if not closed:
			return
		_shutter.kill()
	if closed or not barrier.visible:
		barrier.visible = closed
		barrier.position.y = 0
		barrier.modulate.a = 1.0
		light.set_shader_parameter("opening", 0.0 if closed else 1.0)
		return
	_shutter = create_tween().set_parallel()
	_shutter.tween_method(_open_glass, 0.0, 1.0, 0.85)
	_shutter.tween_property(barrier, "position:y", 72.0, 0.46).set_delay(0.21).set_trans(Tween.TRANS_CUBIC)
	_shutter.tween_property(barrier, "modulate:a", 0.0, 0.25).set_delay(0.42)
	_shutter.chain().tween_callback(barrier.hide)


func _open_glass(progress: float) -> void:
	light.set_shader_parameter("opening", progress)
