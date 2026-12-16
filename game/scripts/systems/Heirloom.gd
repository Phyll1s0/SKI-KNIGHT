extends "res://scripts/systems/InteractionTarget.gd"

const SHEET := preload("res://assets/generated/foregrounds/crown_heirlooms.webp")
const CROWN := Rect2(7,202,608,286)
const MENTOR := Rect2(635,13,610,526)
const DUTY := Rect2(86,606,495,625)
const SCARF := Rect2(690,610,500,617)
var _act: Callable
var reach := 82.0


static func place(parent: Node2D, key: String, point: Vector2, verb: String, action: Callable):
	var target := new()
	target.name = key
	target.position = point
	target.collision_layer = 0
	target.collision_mask = 0
	target.monitoring = false
	target.monitorable = false
	var hint := Label.new()
	hint.name = "PromptLabel"
	hint.text = verb
	target.add_child(hint)
	target._act = action
	parent.add_child(target)
	return target


static func prop(parent: Node2D, region: Rect2, base: Vector2, height: float) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.region_enabled = true
	art.region_rect = region
	art.region_filter_clip_enabled = true
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.scale = Vector2.ONE * height / region.size.y
	art.position = base
	art.offset = Vector2.UP * region.size.y * 0.5
	parent.add_child(art)
	return art


func can_focus() -> bool:
	var rider := SceneManager.current_rider()
	return is_visible_in_tree() and rider != null and _act.is_valid() and within_reach(rider, reach)


func use_focused() -> void:
	if can_focus():
		_act.call()
