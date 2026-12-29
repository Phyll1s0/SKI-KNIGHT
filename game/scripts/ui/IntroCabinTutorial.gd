extends Node

# Offer a single gesture where it has a use. InteractionFocus gives nearby
# letters, doors and people priority over this idle cue.
const LABELS := {"move": "移动", "jump": "跳跃", "attack": "挥剑", "brake": "刹车"}
var outdoors := false
var _elapsed := 0.0
var _action := ""
var _tried := {}
@onready var _bench := get_parent().get_node_or_null("LogBench") as Node2D
@onready var rider: CharacterBody2D = get_parent().get_node("Player")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	KeybindManager.prompt_changed.connect(_refresh)

func _exit_tree() -> void:
	InteractionFocus.idle_caption = ""
	InteractionFocus.idle_keys = ""

func _process(delta: float) -> void:
	if SceneManager.is_world_input_blocked():
		return
	_elapsed += delta
	if absf(rider.velocity.x) > 20.0:
		_tried.move = true
	if Input.is_action_just_pressed("jump") or (not rider.is_on_floor() and rider.velocity.y < -100):
		_tried.jump = true
	if outdoors and Input.is_action_pressed("brake") and absf(rider.velocity.x) > 25.0:
		_tried.brake = true
	var next := _lesson(rider.position)
	if next == _action:
		return
	_action = next
	_refresh()

func _lesson(at: Vector2) -> String:
	if not rider.is_on_floor():
		return ""
	if not outdoors:
		if not _tried.has("move") and _elapsed >= 1.6:
			return "move"
		if at.y < 560 and absf(at.x - 860) < 154 and not _tried.has("attack"):
			if Input.is_action_just_pressed("attack"):
				_tried.attack = true
				return ""
			return "attack"
		if at.x > 270 and at.x < 579 and not _tried.has("jump") and absf(rider.velocity.x) < 165:
			return "jump"
		return ""
	# Leave time to recognise the key before the near edge of the woodpile.
	var takeoff := minf(-85.0, _bench.position.x - 0.9 * rider.velocity.x)
	if at.x < takeoff and rider.velocity.x > 175 and not _tried.has("brake"):
		return "brake"
	if at.x >= takeoff and at.x < 270 and not _tried.has("jump"):
		return "jump"
	if at.x >= 630 and at.x <= 831 and at.y < 515 and not GameManager.has_story_flag("first_village_chime"):
		return "attack"
	return ""

func _refresh() -> void:
	InteractionFocus.idle_caption = LABELS.get(_action, "")
	if _action.is_empty():
		InteractionFocus.idle_keys = ""
	elif _action == "move":
		InteractionFocus.idle_keys = "左摇杆" if KeybindManager.input_device() == "gamepad" else (
			KeybindManager.get_prompt_text("move_left") + " / " + KeybindManager.get_prompt_text("move_right"))
	elif _action == "brake" and KeybindManager.input_device() == "gamepad" and KeybindManager._extra_brake():
		InteractionFocus.idle_keys = "RT"
	else:
		InteractionFocus.idle_keys = KeybindManager.get_prompt_text(_action)
