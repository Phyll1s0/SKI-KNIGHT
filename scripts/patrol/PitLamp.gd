extends "res://scripts/effects/CaveVeil.gd"

const Lantern := preload("res://scripts/systems/PassLantern.gd")
const Wayside := preload("res://scripts/patrol/WaysideMouth.gd")

const Work := preload("res://scripts/patrol/MountainWorks.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")

var tracing: Node2D
var _beam := Vector2.ZERO
var _brass := 0.0
var _room_id := ""


func _ready() -> void:
	tracing = get_parent()
	process_priority = 1 # After the camera has smoothed its scroll.
	super._ready()
	shade.set_shader_parameter("lamp_radius", 146.0)
	shade.set_shader_parameter("rounding", 0.84)
	shade.set_shader_parameter("darkness_color", Color("#030916d5"))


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
	# Tilt the lamp into a turn. Keep the takeoff and the skis in the
	# pool of light, even at the bottom of the tallest switchback.
	var lens := p.get_node("Camera2D") as Camera2D
	var look := lens.position * lens.zoom * 0.56
	look.x += clampf(p.velocity.x * 0.19, -85, 85)
	if bank.route.has("switchback"):
		var aim := preload("res://scripts/patrol/FoldedPass.gd").overlook(
				bank.route.switchback, bank.to_local(p.global_position))
		look = aim * 0.72
	look = look.clamp(-span * 0.52, span * 0.52)
	if _room_id != bank.route.id:
		_beam = look
		_room_id = bank.route.id
		_brass = 0.0
	_beam = _beam.lerp(look, 1.0 - exp(-10.0 * delta))
	var searching: bool = p.is_on_floor() and p._brake_held and Gifts.active(Gifts.LAMP)
	_brass = move_toward(_brass, 1.0 if searching else 0.0, 3.8 * delta)
	follow(p, delta, span, 224.0, false, _beam)
	shade.set_shader_parameter("reflected", _reflection(bank, p))
	shade.set_shader_parameter("chime", _sweep(bank, p))
	shade.set_shader_parameter("gates", lamps)
	shade.set_shader_parameter("lamplight", 0.97)


# Only the metal actually present on the shelf can catch a glint. A
# letter, a die or a pipe lights the snow immediately below it. Braking
# in the lantern goggles lets the rider see the bench from farther away.
func _reflection(bank: Node2D, p: CharacterBody2D) -> Vector4:
	if p._is_dead or p.is_traversing_depth():
		return Vector4.ZERO
	var best := Vector4.ZERO
	if bank.route.has("sluice"):
		best = bank.get_node("SpillChain").glint(_brass, false)
	for mark in bank.marks.values():
		if not mark is Work or not mark.main.is_visible_in_tree():
			continue
		var glow := mark as Work
		var height := Work.framing_height(glow.data)
		var separation := (glow.global_position - p.global_position).abs()
		var reach := 580.0 + _brass * 234.0
		var strength := (0.79 + _brass * 0.21) * (1.0 - smoothstep(reach * 0.56, reach, separation.x))
		if strength <= best.w or separation.y > 635.0:
			continue
		var view := glow.get_global_transform_with_canvas()
		var at := view * Vector2(0, -height * 0.52)
		var radius := (145.0 + height * 0.61 + 88.0 * _brass) * view.x.length()
		best = Vector4(at.x, at.y, radius, strength)
	return best


# Show the moving iron from the same track, even at the dark end of
# the shaft. The two real lamp slots remain available to the exits.
func _sweep(bank: Node2D, p: CharacterBody2D) -> Vector4:
	if p.is_traversing_depth() or p._is_dead:
		return Vector4.ZERO
	if bank.route.has("sluice"):
		var glint: Vector4 = bank.get_node("SpillChain").glint(_brass, true)
		if glint.w > 0:
			return glint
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
