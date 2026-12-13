extends CanvasLayer

# The same matte as the old mine. Light belongs to the rider and the next
# physical lanterns; it is never derived from map progress.
const Cave := preload("res://scripts/systems/IceCave.gd")
var shade: ShaderMaterial
var elapsed := 0.0
var tracing: Node2D


func _ready() -> void:
	tracing = get_parent()
	layer = Cave._DARKNESS_LAYER
	var hud := tracing.get_node("HUD") as CanvasLayer
	hud.layer = maxi(hud.layer, Cave._HUD_LAYER_ABOVE_DARKNESS)
	var shader := Shader.new()
	shader.code = Cave._DARKNESS_SHADER_CODE
	shade = ShaderMaterial.new()
	shade.shader = shader
	shade.set_shader_parameter("feather", 176.0)
	shade.set_shader_parameter("lamp_radius", 146.0)
	shade.set_shader_parameter("darkness_color", Color(0.008, 0.021, 0.054, 0.91))
	var veil := ColorRect.new()
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = shade
	add_child(veil)


func _process(delta: float) -> void:
	var p: CharacterBody2D = tracing._player
	var bank: Node2D = tracing.active
	if not is_instance_valid(p) or not is_instance_valid(bank):
		return
	var view := get_viewport().get_visible_rect().size
	if view.x <= 0 or view.y <= 0:
		return
	var wavering := smoothstep(0.0, 2.5, tracing.heat)
	var span := Vector2(211, 139)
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
	elapsed += delta
	shade.set_shader_parameter("time", elapsed)
	shade.set_shader_parameter("viewport_size", view)
	shade.set_shader_parameter("half_size", span)
	shade.set_shader_parameter("center_uv", p.get_global_transform_with_canvas().origin / view)
	shade.set_shader_parameter("gates", lamps)
	shade.set_shader_parameter("lamplight", 0.97)
