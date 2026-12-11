extends Node

const Target := preload("res://scripts/systems/InteractionTarget.gd")
var focused: Target
var _panel: Target
var caption := Label.new()
var _ribbon := Node2D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 90 # After proximity updates and before rendering.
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

func _process(_delta: float) -> void:
	var targets := get_tree().get_nodes_in_group("world_interaction_target")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var nearest: Target = null
	var available := player != null and not _blocked()
	if available:
		var best := INF
		for target: Target in targets:
			if not target.can_focus() or not target.is_visible_in_tree() or not player.get_parent().is_ancestor_of(target):
				continue
			var distance := player.global_position.distance_to(target.global_position) + target.focus_penalty()
			if target == focused:
				distance -= 8.0
			if distance < best:
				best = distance
				nearest = target
	focused = nearest
	var message := focused.prompt_label.text if is_instance_valid(focused) else ""
	if available and message.is_empty():
		var within := 116.0 * 116.0
		for exit: Node2D in get_tree().get_nodes_in_group("portal"):
			if not exit.is_visible_in_tree() or not exit.has_method("blocked_hint"): continue
			var distance := exit.global_position.distance_squared_to(player.global_position)
			if distance < within:
				var hint: String = exit.blocked_hint()
				if not hint.is_empty():
					within = distance
					message = hint
	caption.visible = not message.is_empty()
	if caption.text != message:
		caption.text = message
		_ribbon.queue_redraw()

func _blocked() -> bool:
	if get_tree().paused or has_open_panel() or SceneManager.is_world_input_blocked():
		return true
	var rider := get_tree().get_first_node_in_group("player")
	return rider != null and rider.has_method("is_traversing_depth") and (rider.is_traversing_depth() or rider.aboard_balloon)

func _input(event: InputEvent) -> void:
	# The panel keeps ownership until it closes, even when a note pauses the tree.
	if has_open_panel():
		if event.is_action_pressed("interact") or event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			_panel.use_focused()
			_panel = null
		return
	if event.is_action_pressed("interact") and not _blocked() and is_instance_valid(focused) and focused.can_focus():
		get_viewport().set_input_as_handled()
		var chosen := focused
		chosen.use_focused()
		if is_instance_valid(chosen) and chosen.has_open_panel():
			_panel = chosen
			caption.hide()
