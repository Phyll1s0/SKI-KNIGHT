extends "res://scripts/effects/CaveVeil.gd"

const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")

# The same matte as the old mine. Light belongs to the rider and the next
# physical lanterns; it is never derived from map progress.
var tracing: Node2D


func _ready() -> void:
	tracing = get_parent()
	process_priority = 1 # After the camera has smoothed its scroll.
	super._ready()
	shade.set_shader_parameter("lamp_radius", 146.0)


func _process(delta: float) -> void:
	var p: CharacterBody2D = tracing._player
	var bank: Node2D = tracing.active
	if not is_instance_valid(p) or not is_instance_valid(bank):
		return
	var view := get_viewport().get_visible_rect().size
	if view.x <= 0 or view.y <= 0:
		return
	var wavering := smoothstep(0.0, 2.5, tracing.heat)
	var span := Vector2(211, 139) + preload("res://scripts/patrol/LampRun.gd").extra_light()
	if EquipmentManager.has_equipment(EquipmentManager.Slot.GOGGLES):
		span += Vector2(86, 50)
	if GameManager.has_story_flag("prism_throws"):
		span += Vector2(78, 46)
	span += Vector2(92, 48) * wavering
	var lamps := Vector4(-400, -400, -400, -400)
	var nearest := INF
	var second := INF
	for light in bank.lamps:
		if not light.is_visible_in_tree():
			continue
		var at: Vector2 = light.get_global_transform_with_canvas().origin
		if light.name == "PassArch":
			at = light.get_global_transform_with_canvas() * Vector2(-63, -203)
		elif light is Wayside:
			at = light.get_global_transform_with_canvas() * light.wick
		elif light is Sprite2D and light.texture == Lantern.PLATE:
			at = light.get_global_transform_with_canvas() * Lantern.glass(light)
		else:
			at.y -= 84
		if at.x < -90 or at.x > view.x + 90 or at.y < -90 or at.y > view.y + 90:
			continue
		var distance := p.global_position.distance_squared_to(light.global_position)
		if distance < nearest:
			lamps = Vector4(at.x, at.y, lamps.x, lamps.y)
			second = nearest
			nearest = distance
		elif distance < second:
			lamps = Vector4(lamps.x, lamps.y, at.x, at.y)
			second = distance
	for foe in bank.actors.values():
		if (
			is_instance_valid(foe)
			and not foe._is_dead
			and p.global_position.distance_to(foe.global_position) < 630
		):
			span = span.max(Vector2(516, 272))
	# Dip the lamp with the camera at a drop, without opening up the
	# darkness. Keep the skier's head within the original lit window.
	var look := Vector2.ZERO
	if bank.route.has("switchback"):
		var aim := preload("res://scripts/patrol/FoldedPass.gd").overlook(
				bank.route.switchback, bank.to_local(p.global_position))
		look = aim * 0.72
	follow(p, delta, span, 176.0, false, look)
	shade.set_shader_parameter("chime", _sweep(bank, p))
	shade.set_shader_parameter("gates", lamps)
	shade.set_shader_parameter("lamplight", 0.97)


# Show the moving iron from the same track, even at the dark end of
# the shaft. The two real lamp slots remain available to the exits.
func _sweep(bank: Node2D, p: CharacterBody2D) -> Vector4:
	if p.is_traversing_depth() or p._is_dead:
		return Vector4.ZERO
	const RANGE := 530.0
	var shoe := bank.to_local(p.global_position) + Vector2.DOWN * 24
	for check in bank.activities:
		if check.kind != "hammer" or absf(check.pos.x - shoe.x) >= RANGE:
			continue
		var rig = check.obj
		if not rig.swinging() or bank._support(shoe) != bank.route.ground:
			continue
		var strength := 1.0 - smoothstep(335.0, RANGE, shoe.distance_to(check.pos))
		if strength <= 0.0:
			continue
		var view := bank.get_canvas_transform()
		var at: Vector2 = view * rig.head()
		return Vector4(at.x, at.y, 134.0 * view.x.length(), strength * 0.95)
	return Vector4.ZERO
