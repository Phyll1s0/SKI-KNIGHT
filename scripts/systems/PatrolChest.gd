extends Sprite2D

const Relics := preload("res://scripts/systems/TrailRelics.gd")
const CLOSED := Rect2(21, 46, 560, 514)
const OPEN := Rect2(649, 46, 560, 514)
const BANNER := Rect2(89, 625, 416, 620)

var clasp := Sprite2D.new()


static func standard(parent: Node2D, foot: Vector2, height: float) -> void:
	var flag := Sprite2D.new()
	flag.texture = load(Relics.PATROL)
	flag.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flag.region_enabled = true
	flag.region_rect = BANNER
	flag.offset = Vector2(96, -305)
	flag.scale = Vector2.ONE * height / BANNER.size.y
	flag.position = foot
	flag.z_index = -3
	parent.add_child(flag)


func _ready() -> void:
	# Keep the original cache as the only pickup. Its matchbook now
	# rises out of the lid instead of lying in the snow before use.
	var matches := $"../Matches/VisualRoot" as Sprite2D
	matches.hide()
	matches.set_physics_process(false)
	matches.position = position - matches.get_parent().position + Vector2(0, -63)
	matches.scale *= 0.66
	texture = load(Relics.PATROL)
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	region_enabled = true
	centered = false
	offset = Vector2(-292, -499)
	scale = Vector2.ONE * 0.18
	z_index = -1
	clasp.texture = texture
	clasp.region_enabled = true
	clasp.region_filter_clip_enabled = true
	clasp.centered = false
	clasp.scale = Vector2.ONE * 0.22
	clasp.position = Vector2(-56, -279)
	add_child(clasp)
	_fit()
	GameManager.story_flag_changed.connect(_changed)


func _fit() -> void:
	var opened := GameManager.has_story_flag(Relics.MATCH_FLAG)
	region_rect = OPEN if opened else CLOSED
	var star := Relics.STAR
	if not opened and not GameManager.has_story_flag(Relics.CLASP_FLAG):
		star.size.x *= 0.5
	clasp.region_rect = star


func _changed(key: String, active: bool) -> void:
	if key != Relics.MATCH_FLAG and key != Relics.CLASP_FLAG: return
	_fit()
	if active and key == Relics.MATCH_FLAG:
		var motion := create_tween()
		motion.tween_property(self, "scale:y", 0.19, 0.09)
		motion.tween_property(self, "scale:y", 0.18, 0.18).set_trans(Tween.TRANS_SINE)
