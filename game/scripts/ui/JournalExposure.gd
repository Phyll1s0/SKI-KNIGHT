extends TextureRect

const Plates := preload("res://scripts/systems/GlassPlate.gd")
const OUT := preload("res://assets/generated/backgrounds/outbound_pairs.webp")
const BACK := preload("res://assets/generated/backgrounds/homeward_pairs.webp")
# The left print belongs to the letter. The matching right print belongs to
# something the skier actually did, even if it happened before finding the page.
const PAIRS := {
	"mentor_route_annotation": [OUT, 0, "viaduct_mail_delivered"],
	"cirque_pilot_log": [OUT, 1, "cirque_haul_pin"],
	"mentor_highland_watch_action": [OUT, 2, "abbey_veered"],
	"lockkeeper_third_chain_map": [BACK, 0, "fault_reversed"],
	"mentor_summit_retreat_action": [BACK, 1, "lunar_drive"],
	"mentor_departure_warning": [BACK, 2, "firelight_home"],
}

var _reveal: Tween
var _wash := ShaderMaterial.new()


func _init() -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	size = Vector2(519, 227)
	_wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	material = _wash
	visibility_changed.connect(_on_visibility)


func _on_visibility() -> void:
	if not is_visible_in_tree() and _reveal:
		_reveal.kill()
		_reveal = null
		_wash.set_shader_parameter("develop", 1.0)


static func developed(id: String) -> bool:
	if not PAIRS.has(id):
		return false
	var flag: String = PAIRS[id][2]
	match id:
		"mentor_departure_warning":
			return StoryLogManager.is_read(flag)
		"cirque_pilot_log":
			if GameManager.is_room_discovered("res://scenes/maps/GlacierMaze.tscn", "cirque_cloud"):
				return true
		"mentor_route_annotation":
			if StoryLogManager.is_read("viaduct_last_delivery"):
				return true
	return GameManager.has_story_flag(flag)


static func first_print(id: String) -> AtlasTexture:
	var plate := AtlasTexture.new()
	plate.atlas = PAIRS[id][0]
	var cell := plate.atlas.get_size() / Vector2(2, 3)
	plate.region = Rect2(Vector2(0, roundf(cell.y * PAIRS[id][1])), cell.floor()).grow(-4)
	plate.filter_clip = true
	return plate


func bind(id: String) -> void:
	if _reveal:
		_reveal.kill()
		_reveal = null
	_wash.set_shader_parameter("develop", 0.0)
	fit(1.0)
	if PAIRS.has(id):
		texture = first_print(id)
		if developed(id):
			_reveal = create_tween()
			_reveal.tween_interval(0.85)
			_reveal.tween_property(_wash, "shader_parameter/develop", 1.0, 1.12)
	else:
		texture = Plates.view_for(id)
	visible = texture != null


func fit(fraction: float) -> void:
	scale = Vector2.ONE * fraction
	position = Vector2(40.0 + 0.5*size.x*(1.0-fraction), 210)
