extends Node

const Target := preload("res://scripts/systems/InteractionTarget.gd")
var focused: Target
var _panel: Target
var caption := Label.new()
var idle_caption := ""
var _ribbon := Node2D.new()
var _focus_time := 0.0
const REACH_WINDOW := 0.12
var _pending: Target
var _reach_left := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 90 # After proximity updates and before rendering.
	process_physics_priority = 90 # After the skier's collision step.
	var overlay := CanvasLayer.new()
	overlay.layer = 8
	add_child(overlay)
	caption.name = "InteractionCaption"
	overlay.add_child(caption)
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_left = 16
	caption.offset_right = -16
	caption.offset_top = -45
	caption.offset_bottom = -9
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_theme_font_size_override("font_size",22)
	caption.add_theme_color_override("font_color",Color("#ecf4ee"))
	caption.add_theme_color_override("font_outline_color",Color("#17232c"))
	caption.add_theme_constant_override("outline_size",5)
	caption.add_theme_font_override("font", SceneManager.get_ui_font())
	caption.add_child(_ribbon)
	_ribbon.show_behind_parent = true
	_ribbon.draw.connect(_paint_ribbon)
	caption.resized.connect(_ribbon.queue_redraw)
	caption.hide()

func _paint_ribbon() -> void:
	if caption.text.is_empty():
		return
	var width := caption.get_theme_font("font").get_string_size(caption.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, caption.get_theme_font_size("font_size")).x
	var half := minf(width * 0.5 + 14.0, caption.size.x * 0.5 - 20.0)
	var c := caption.size * 0.5
	var ink := Color("#172630df")
	_ribbon.draw_rect(Rect2(c - Vector2(half, 16), Vector2(half * 2, 32)), ink)
	for side: float in [-1.0, 1.0]:
		var edge := c + Vector2(side * half, 0)
		_ribbon.draw_colored_polygon(PackedVector2Array([edge + Vector2(0,-16),
				edge + Vector2(side * 14,0), edge + Vector2(0,16)]), ink)
		_ribbon.draw_line(edge, edge + Vector2(side * 6,0), Color("#cba671"), 1.5, true)

func has_open_panel() -> bool:
	return is_instance_valid(_panel) and _panel.has_open_panel()

func _available_rider() -> Node2D:
	if _blocked():
		return null
	return get_tree().get_first_node_in_group("player") as Node2D

func _nearest_target(player: Node2D, at_press := false) -> Target:
	if player == null:
		return null
	var nearest: Target
	var best := INF
	var airborne: bool = player is CharacterBody2D and not player.is_on_floor()
	for target: Target in get_tree().get_nodes_in_group("world_interaction_target"):
		if not target.is_visible_in_tree() or not player.get_parent().is_ancestor_of(target):
			continue
		if airborne and not target.allows_airborne_reach():
			continue
		# The proximity cache belongs to the last drawn frame. A brief press
		# between two draws needs the player's current lane and distance.
		var radius := target.approach_radius() if at_press else 0.0
		if radius > 0.0:
			if not target.within_reach(player, radius): continue
		elif not target.can_focus():
			continue
		var distance := player.global_position.distance_to(target.global_position) + target.focus_penalty()
		if target == focused:
			distance -= 8.0
		if distance < best:
			best = distance
			nearest = target
	return nearest

func _approaching(player: CharacterBody2D) -> Target:
	if player == null or (not player.is_on_floor() and player.velocity.y <= 0.0):
		return null
	var nearest: Target
	var best := INF
	for target: Target in get_tree().get_nodes_in_group("world_interaction_target"):
		var radius := target.approach_radius()
		if radius <= 0 or not target.is_visible_in_tree() or not player.get_parent().is_ancestor_of(target):
			continue
		var gap := target.global_position - player.global_position
		if player.is_on_floor() and player.velocity.x * gap.x <= 0.0:
			continue
		var margin := minf(34.0, player.velocity.length() * REACH_WINDOW)
		if gap.length_squared() < best and target.within_reach(player, radius + margin):
			nearest = target
			best = gap.length_squared()
	return nearest

func _physics_process(delta: float) -> void:
	if not is_instance_valid(_pending): return
	_reach_left -= delta
	var player := _available_rider()
	if player == null or _reach_left < 0.0 or not _pending.is_visible_in_tree() or _pending.approach_radius() <= 0.0:
		_pending = null
		return
	var chosen := _nearest_target(player, true)
	if chosen == null: return
	# Never redirect an early press to another object on the way through.
	var same := chosen == _pending
	_pending = null
	if same: _use(chosen)

func _process(delta: float) -> void:
	var player := _available_rider()
	var previous := focused
	focused = _nearest_target(player)
	_focus_time = _focus_time + delta if focused == previous and is_instance_valid(focused) else delta
	var message := focused.prompt_label.text if is_instance_valid(focused) else ""
	if player != null and message.is_empty():
		var within := 116.0 * 116.0
		for exit: Node2D in get_tree().get_nodes_in_group("portal"):
			if not exit.is_visible_in_tree() or not exit.has_method("blocked_hint"): continue
			var distance := exit.global_position.distance_squared_to(player.global_position)
			if distance < within:
				var hint: String = exit.blocked_hint()
				if not hint.is_empty():
					within = distance
					message = hint
	if player != null and not is_instance_valid(focused) and message.is_empty():
		message = idle_caption
	# A fly-by may last only a few frames. Silence the ribbon, never the
	# interaction. Braking brings it back without a new proximity event.
	if player is CharacterBody2D and is_instance_valid(focused) and not focused.allows_airborne_reach():
		var speed := absf(player.velocity.x)
		if speed > 260.0:
			_focus_time = 0.0
		if _focus_time < 0.065 or (_focus_time < 0.18 and speed > 130.0 and not caption.visible):
			message = ""
	caption.visible = not message.is_empty()
	caption.modulate.a = move_toward(caption.modulate.a, 1.0, delta * 11.0) if caption.visible else 0.0
	if caption.text != message:
		caption.text = message
		_ribbon.queue_redraw()

func _blocked() -> bool:
	if get_tree().paused or has_open_panel() or SceneManager.is_world_input_blocked():
		return true
	var rider := get_tree().get_first_node_in_group("player")
	return rider != null and (rider.get("_is_dead") == true or
		(rider.has_method("is_traversing_depth") and (rider.is_traversing_depth() or rider.aboard_balloon)))

func _input(event: InputEvent) -> void:
	# The panel keeps ownership until it closes, even when a note pauses the tree.
	if has_open_panel():
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_panel.use_focused()
			_panel = null
		return
	if event.is_action_pressed("interact"):
		_pending = null
		var rider := _available_rider()
		var chosen := _nearest_target(rider, true)
		if chosen != null:
			get_viewport().set_input_as_handled()
			_use(chosen)
		elif rider is CharacterBody2D:
			_pending = _approaching(rider)
			if _pending != null:
				_reach_left = REACH_WINDOW
				get_viewport().set_input_as_handled()

func _use(chosen: Target) -> void:
	focused = chosen
	chosen.use_focused()
	if is_instance_valid(chosen) and chosen.has_open_panel():
		_panel = chosen
		caption.hide()
