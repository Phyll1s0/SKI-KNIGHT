extends Node

const Target := preload("res://scripts/systems/InteractionTarget.gd")
var focused: Target
var _panel: Target
var caption := preload("res://scripts/ui/InteractionCue.gd").new()
var idle_caption := ""
var idle_keys := ""
var _binding := ""
# A passenger can hold the same binding to tend the burner, but the
# basket must never become a second boarding target in flight.
var carrier: Target
var _checkpoint: Target
var _inspection: Target
var _observation := ""
var _inspected_action := ""
var _observation_left := 0.0
var _focus_time := 0.0
const REACH_WINDOW := 0.12
var _pending: Target
var _reach_left := 0.0
var _reach_from := Vector2.INF
var _targets: Array[Target] = []
var _passages: Array[Node2D] = []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 90 # After proximity updates and before rendering.
	process_physics_priority = 90 # After the skier's collision step.
	var overlay := CanvasLayer.new()
	overlay.layer = 8
	add_child(overlay)
	overlay.add_child(caption)
	KeybindManager.prompt_changed.connect(_refresh_key)
	_refresh_key()

func _refresh_key() -> void:
	_binding = KeybindManager.get_prompt_text("interact")

func has_open_panel() -> bool:
	return is_instance_valid(_panel) and _panel.has_open_panel()

func register_target(target: Target) -> void:
	_targets.append(target)

func unregister_target(target: Target) -> void:
	_targets.erase(target)
	if carrier == target:
		carrier = null
	if _pending == target:
		_pending = null
	if focused == target:
		focused = null
	if _checkpoint == target:
		_checkpoint = null
	if _inspection == target:
		_inspection = null
		_observation_left = 0.0

func _available_rider() -> Node2D:
	var rider := SceneManager.current_rider()
	return null if _blocked(rider) else rider

func _nearest_target(player: Node2D, at_press := false) -> Target:
	if player == null:
		return null
	var nearest: Target
	var best := INF
	var airborne: bool = player is CharacterBody2D and not player.is_on_floor()
	for target in _targets:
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
	for target in _targets:
		var radius := target.approach_radius()
		if radius <= 0 or not target.is_visible_in_tree() or not player.get_parent().is_ancestor_of(target):
			continue
		var gap := target.global_position - player.global_position
		if player.is_on_floor() and player.velocity.x * gap.x <= 0.0:
			continue
		# Remember the press for the same fraction of a second on a fast
		# downhill. Actual use still requires contact with this exact item.
		var margin := minf(90.0, player.velocity.length() * REACH_WINDOW)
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
	# A hit or a short rescue passage ends the approach even if the
	# same tray is still the closest target when the boots touch down.
	if player.has_method(&"can_link_trail_action") and not player.can_link_trail_action(_reach_from, player.global_position):
		_pending = null
		return
	_reach_from = player.global_position
	var chosen := _nearest_target(player, true)
	if chosen == null: return
	# Never redirect an early press to another object on the way through.
	var same := chosen == _pending
	_pending = null
	if same: _use(chosen)

# A failed attempt borrows the action line; it isn't an item pickup.
func note_checkpoint(target: Target) -> void:
	_checkpoint = target

func observe(target: Target, detail: String, memory := "") -> void:
	_inspection = target
	_observation = detail
	_inspected_action = target.prompt_label.text
	_observation_left = 1.65
	if not memory.is_empty():
		NotificationManager.record_entry(detail, memory)


# Gates speak only after a failed crossing. Their timers and unlock state can
# change while the skier is stationary, so keep live sources rather than text.
func note_passage(mouth: Node2D) -> void:
	if not _passages.has(mouth):
		_passages.append(mouth)

func _passage_hint(player: Node2D) -> String:
	var within := 116.0 * 116.0
	var message := ""
	for i in range(_passages.size() - 1, -1, -1):
		var mouth := _passages[i]
		if not is_instance_valid(mouth) or not mouth.is_inside_tree():
			_passages.remove_at(i)
			continue
		var hint: String = mouth.blocked_hint()
		var portal := mouth.is_in_group(&"portal")
		if not portal and hint.is_empty():
			_passages.remove_at(i)
			continue
		if not mouth.is_visible_in_tree() or not player.get_parent().is_ancestor_of(mouth):
			continue
		var offset := mouth.to_local(player.global_position)
		if mouth.is_in_group(&"ability_gate"):
			offset.y = maxf(0.0, absf(offset.y) - mouth.gate_height * 0.5)
		if offset.length_squared() < within:
			if portal and hint.is_empty():
				if player is CharacterBody2D and absf(player.velocity.x) > 210.0:
					continue
				# A chapter starts within speaking distance of its way back.
				# Don't announce the last mountain while looking up the new one.
				if mouth.name == &"PortalBack" and player.get("_facing") == 1:
					continue
				hint = mouth.destination_hint()
				if hint.is_empty():
					continue
			within = offset.length_squared()
			message = hint
	return message

# Preview a named junction while there is still time to brake. The preview
# cannot arm travel or steal a press from a closer pickup on the same slope.
func _notice(player: CharacterBody2D) -> String:
	if get_tree().has_group("local_dialogue"):
		return ""
	var speed := absf(player.velocity.x)
	# At rest use the actual side of the item, never a residual velocity
	# (or an assumption that the player is facing it). Keep the view local.
	var slow := speed < 118.0
	var reach := minf(204.0 + speed * 0.68, 680.0)
	var choice := ""
	var best := INF
	for target in _targets:
		if not target.calls_ahead() or not target.is_visible_in_tree() \
				or not player.get_parent().is_ancestor_of(target):
			continue
		var ahead := target.global_position - player.global_position
		var x := absf(ahead.x)
		if x > reach or absf(ahead.y - 24) > 112.0 + x * 0.21:
			continue
		var behind := not slow and ahead.x * player.velocity.x < 0.0
		if behind and x > 389.0:
			continue
		if absf(ahead.y - 24) > 54.0 + x * 0.27:
			continue
		var cost := x + (reach if behind else 0.0)
		if cost < best:
			best = cost
			var where := "刚经过" if behind else "前方"
			if slow:
				where = "左边" if ahead.x < 0 else "右边"
				if x < 46: where = "附近"
			choice = where + "  " + target.approach_name
	return choice


func _process(delta: float) -> void:
	var player := _available_rider()
	var previous := focused
	focused = _nearest_target(player)
	_focus_time = _focus_time + delta if focused == previous and is_instance_valid(focused) else delta
	var message := focused.prompt_label.text if is_instance_valid(focused) else ""
	var key := _binding if is_instance_valid(focused) and focused.offers_action() else ""
	if _observation_left > 0.0:
		_observation_left -= delta
		if focused == _inspection and is_instance_valid(focused) and message == _inspected_action:
			message = _observation
			key = ""
		else:
			_observation_left = 0.0
	if player != null and not is_instance_valid(focused) and not _passages.is_empty():
		message = _passage_hint(player)
	var passing := false
	# Named landmarks remain readable even at full downhill speed.
	if player is CharacterBody2D and is_instance_valid(focused) and not focused.calls_ahead() \
			and not focused.allows_airborne_reach():
		var speed := absf(player.velocity.x)
		passing = speed > 260.0
		if passing:
			_focus_time = 0.0
		if _focus_time < 0.065 or (_focus_time < 0.18 and speed > 130.0 and not caption.visible):
			message = ""
			key = ""
	# The skier can leave a camp before its confirmation has faded. The
	# camp owns the timer. Never carry the rest action away from the fire.
	if is_instance_valid(_checkpoint):
		if player == null or _checkpoint.offers_action() or not _checkpoint.is_visible_in_tree() \
				or not player.get_parent().is_ancestor_of(_checkpoint):
			_checkpoint = null
		elif message.is_empty() and key.is_empty():
			message = _checkpoint.prompt_label.text
	# Landmarks are part of the route even with key tips disabled. A
	# jump or a strike with a short window takes priority over a preview.
	if player is CharacterBody2D and message.is_empty() and key.is_empty() and idle_caption.is_empty() \
			and (not is_instance_valid(focused) or passing):
		message = _notice(player)
	# A hidden conversation on the street must not interrupt a jump cue.
	if player != null and message.is_empty() and key.is_empty() \
			and (not is_instance_valid(focused) or passing):
		message = idle_caption
		if not message.is_empty(): key = idle_keys
	var talk := get_tree().get_first_node_in_group("local_dialogue")
	if talk and is_instance_valid(focused):
		var line: String = talk.prompt_for(focused)
		if not line.is_empty():
			message = line
			key = _binding
	if is_instance_valid(carrier) and carrier.is_visible_in_tree() and not get_tree().paused \
			and not SceneManager.is_world_input_blocked() and not has_open_panel():
		message = carrier.prompt_label.text
		key = _binding if not message.is_empty() else ""
	caption.present(message, key, delta)

func _blocked(rider: CharacterBody2D = SceneManager.current_rider()) -> bool:
	if get_tree().paused or get_tree().has_group("victory_sequence") or has_open_panel() or SceneManager.is_world_input_blocked():
		return true
	return rider != null and (rider.get("_is_dead") == true or
		(rider.has_method("is_traversing_depth") and (rider.is_traversing_depth() or rider.aboard_balloon)))

func _input(event: InputEvent) -> void:
	if not KeybindManager.fresh_press(event):
		return
	# The panel keeps ownership until it closes, even when a note pauses the tree.
	if has_open_panel():
		# Don't let a mouse binding swallow clicks on the open book.
		var dismiss := event.is_action_pressed("interact") and not event is InputEventMouseButton
		if dismiss or KeybindManager.panel_back(event):
			get_viewport().set_input_as_handled()
			_panel.use_focused()
			if not has_open_panel():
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
				_reach_from = rider.global_position
				_reach_left = REACH_WINDOW
				get_viewport().set_input_as_handled()

func _use(chosen: Target) -> void:
	focused = chosen
	chosen.use_focused()
	if is_instance_valid(chosen) and chosen.has_open_panel():
		_panel = chosen
		caption.hide()
