extends RefCounted

# Catch one usable object at the edge of the main lantern. Never open a
# second window onto another floor, a spent kit or an already read page.
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Target := preload("res://scripts/systems/InteractionTarget.gd")
const Kit := preload("res://scripts/systems/SupplyPoint.gd")
const Cache := preload("res://scripts/systems/HiddenCache.gd")
var _sources: Array[Target] = []


func find_stations(cave: Node) -> void:
	for group in [&"supply_point", &"story_point", &"hidden_cache", &"world_interaction"]:
		for stop in cave.get_tree().get_nodes_in_group(group):
			if stop is Target and cave.is_ancestor_of(stop):
				_sources.append(stop)


func _face(target: Target, rider: CharacterBody2D) -> Vector2:
	if target is Kit:
		if not target.signals_to(rider):
			return Vector2.INF
		return target.prop.to_global(target.prop.get_rect().get_center())
	if target is Cache:
		if target.approach_radius() <= 0:
			return Vector2.INF
		return target.visual_root.to_global(target.visual_root.get_rect().get_center())
	var pane: Sprite2D
	if target is WorldInteraction:
		if target.is_completed():
			return Vector2.INF
		pane = target._visual_root as Sprite2D
	else:
		if not target.has_method("is_unread") or not target.is_unread():
			return Vector2.INF
		pane = target.get_node_or_null("TrailProp") as Sprite2D
	if pane and pane.is_visible_in_tree():
		return pane.to_global(pane.get_rect().get_center())
	return target.global_position + Vector2.UP * 24


func reflection(rider: CharacterBody2D) -> Vector4:
	var best := Vector4.ZERO
	if rider._is_dead or rider.is_traversing_depth():
		return best
	var searching: bool = rider.is_on_floor() and rider._brake_held and Gifts.active(Gifts.LAMP)
	var reach := 518.0 if searching else 387.0
	var lens := rider.get_canvas_transform()
	for stop in _sources:
		if not is_instance_valid(stop) or not stop.is_visible_in_tree():
			continue
		var gap := (stop.global_position - rider.global_position).abs()
		if gap.x >= reach or gap.y > 116.0:
			continue
		var power := (0.94 if searching else 0.74) * (1.0 - smoothstep(reach * 0.62, reach, gap.x))
		if power <= best.w or not stop.within_reach(rider, reach):
			continue
		var glint := _face(stop, rider)
		if not glint.is_finite():
			continue
		var center := lens * glint
		best = Vector4(center.x, center.y, (119 if searching else 96) * lens.x.length(), power)
	return best
