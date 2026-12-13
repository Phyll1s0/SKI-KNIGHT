extends "res://scripts/systems/InteractionTarget.gd"

const Print := preload("res://scripts/systems/SignalArch.gd")
const WEST := "west_saddle_bell"
const NORTH := "north_saddle_bell"
var side: String
var rider: CharacterBody2D
var frame: Sprite2D
var swing: ShaderMaterial
var chime: Tween


static func paired() -> bool:
	return GameManager.has_story_flag(WEST) and GameManager.has_story_flag(NORTH)


func hang(world: Node2D, at: Vector2, angle: float, north: bool) -> void:
	name = "RelayBell"
	collision_layer = 0
	collision_mask = 0
	side = NORTH if north else WEST
	position = at
	rider = world.get_node("Player")
	var label := Label.new()
	label.name = "PromptLabel"
	add_child(label)
	world.add_child(self)
	frame = Print.bell(self, 153, -2)
	frame.position.y = 6.0
	frame.rotation = angle
	swing = frame.material as ShaderMaterial
	rider.attack_performed.connect(_strike)
	KeybindManager.prompt_changed.connect(_legend)
	_legend()
	_tint()


func _legend() -> void:
	prompt_label.text = "[%s] 叩铃" % KeybindManager.get_prompt_text("interact")


func _tint() -> void:
	frame.modulate = Color("#ffefcd") if GameManager.has_story_flag(side) else Color("#a8c3d8")


func can_focus() -> bool:
	if not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	var gap := global_position - rider.global_position
	return absf(gap.x) < 79 and absf(gap.y - 24.0) < 33


func use_focused() -> void:
	if can_focus():
		_ring(rider._facing)


func _strike(at: Vector2, _flow: float) -> void:
	var delta := global_position + Vector2.UP * 48.0 - at
	var forward: float = delta.x * rider._facing
	if forward >= -12 and forward <= rider.attack_forward_reach + 8 and absf(delta.y) < 49:
		_ring(rider._facing)


func _ring(direction: float) -> void:
	if chime and chime.is_running():
		return
	if not GameManager.has_story_flag(side):
		GameManager.set_story_flag(side)
		SaveSystem.save()
	SoundManager.play_home_bell(false)
	_tint()
	chime = create_tween()
	chime.tween_method(_swing.bind(direction), 0.0, 1.6, 1.6)
	if paired():
		for delay: float in [0.68, 1.13]:
			chime.parallel().tween_callback(SoundManager.play_home_bell.bind(true)).set_delay(delay)


func _swing(t: float, direction: float) -> void:
	var motion := direction * 0.155 * sin(t * TAU * 1.875) * exp(-t * 1.85)
	swing.set_shader_parameter("swing", motion)
	frame.self_modulate = Color.WHITE.lerp(Color(1.55, 1.38, 1.23), exp(-t * 4.0))
