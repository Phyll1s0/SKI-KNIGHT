extends Node

# Offer a single gesture where it has a use. InteractionFocus gives nearby
# letters, doors and people priority over this idle cue.
const LABELS := {"move": "移动", "jump": "跳跃", "attack": "挥剑", "brake": "刹车", "open_map": "查看路线"}
var _action := ""
@onready var rider: CharacterBody2D = get_parent().get_node("Player")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	KeybindManager.prompt_changed.connect(_refresh)

func _exit_tree() -> void:
	InteractionFocus.idle_caption = ""
	InteractionFocus.idle_keys = ""

func _offer(next: String) -> void:
	if next == _action:
		return
	_action = next
	_refresh()

func _refresh() -> void:
	InteractionFocus.idle_caption = LABELS.get(_action, "")
	if _action.is_empty():
		InteractionFocus.idle_keys = ""
	elif _action == "move":
		InteractionFocus.idle_keys = "左摇杆" if KeybindManager.input_device() == "gamepad" else (
			KeybindManager.get_prompt_text("move_left") + " / " + KeybindManager.get_prompt_text("move_right"))
	elif _action == "brake" and KeybindManager.input_device() == "gamepad" and KeybindManager._extra_brake():
		InteractionFocus.idle_keys = "RT"
	elif _action == "brake_jump":
		InteractionFocus.idle_keys = KeybindManager.get_prompt_text("brake") + " + " + KeybindManager.get_prompt_text("jump")
	else:
		InteractionFocus.idle_keys = KeybindManager.get_prompt_text(_action)
