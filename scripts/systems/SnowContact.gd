extends Node2D

const CONTACT := preload("res://scripts/effects/SnowContact.gdshader")

# Fit once, after the map has installed its generated collision polygons.
static func seat(art: Sprite2D, width: float, align: bool, sink := 2.0, powder := true) -> void:
	var point := art.global_position
	var space := art.get_world_2d().direct_space_state
	var best := {}
	for rise in [8, 52]:
		var query := PhysicsRayQueryParameters2D.create(point + Vector2.UP * rise, point + Vector2.DOWN * 100, 1)
		var hit := space.intersect_ray(query)
		if hit.is_empty() or hit.normal.y > -0.45: continue
		if best.is_empty() or absf(hit.position.y-point.y) < absf(best.position.y-point.y):
			best = hit
	if best.is_empty(): return
	var angle := Vector2.UP.angle_to(best.normal)
	art.global_position = best.position + Vector2.DOWN * sink
	if align: art.global_rotation = angle
	if powder: drift(art, Transform2D(angle, best.position), width)

# A beam may have several feet on the same surveyed bank. Only a loose
# object needs the raycast above; fixed buildings already know their sill.
static func drift(art: Node2D, foot: Transform2D, width: float) -> Node2D:
	var bank := new()
	bank.name = "SnowContact"
	art.add_child(bank)
	bank.global_transform = foot
	bank.span = width * 0.57
	var snow := ShaderMaterial.new()
	snow.shader = CONTACT
	snow.set_shader_parameter("span",bank.span)
	bank.material = snow
	return bank

var span: float

func _draw() -> void:
	draw_rect(Rect2(-span,-5,span*2,14), Color.WHITE)
