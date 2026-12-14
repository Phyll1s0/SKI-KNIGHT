extends "res://scripts/systems/TrailProp.gd"

const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const VALLEYS := preload("res://assets/generated/foregrounds/wayside_valleys.webp")
const HEIGHTS := preload("res://assets/generated/foregrounds/wayside_heights.webp")
const SKY := preload("res://assets/generated/foregrounds/wayside_sky.webp")
const WORKS := preload("res://assets/generated/foregrounds/wayside_works.webp")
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
	if not plate.is_empty():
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
	super.set_barred(closed)
	light.set_shader_parameter("lit", not closed if plate.is_empty() else GameManager.has_story_flag(plate))
