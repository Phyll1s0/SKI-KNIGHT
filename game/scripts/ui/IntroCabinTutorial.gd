extends Node

const INITIAL_DELAY := 2.8
const GAP_DURATION := 1.6
const LESSONS := [
	{"actions": ["move_left", "move_right"], "label": "移动"},
	{"actions": ["brake"], "label": "刹车"},
	{"actions": ["jump"], "label": "跳跃"},
	{"actions": ["attack"], "label": "攻击"},
]

var _tried := {}
var _step := 0
var _delay := INITIAL_DELAY


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	KeybindManager.prompt_changed.connect(_refresh)


func _exit_tree() -> void:
	InteractionFocus.idle_caption = ""


func _process(delta: float) -> void:
	if SceneManager.is_world_input_blocked():
		return
	# A rider can jump onto the table before the first lesson has appeared.
	for i in range(_step, LESSONS.size()):
		if _tried.has(i):
			continue
		for action in LESSONS[i].actions:
			if Input.is_action_pressed(action) or Input.is_action_just_pressed(action):
				_tried[i] = true
				break

	if _tried.has(_step):
		while _tried.has(_step):
			_step += 1
		InteractionFocus.idle_caption = ""
		_delay = maxf(_delay, GAP_DURATION)
		if _step == LESSONS.size():
			set_process(false)
		return
	if _delay > 0.0:
		_delay -= delta
		if _delay <= 0.0:
			_refresh()


func _refresh() -> void:
	if _delay > 0.0 or _step >= LESSONS.size():
		return
	var lesson: Dictionary = LESSONS[_step]
	var keys := PackedStringArray()
	for action in lesson.actions:
		keys.append(KeybindManager.get_prompt_text(action))
	if KeybindManager.input_device() == "gamepad":
		if _step == 0: keys = PackedStringArray(["左摇杆"])
		elif _step == 1 and KeybindManager._extra_brake(): keys = PackedStringArray(["RT"])
	InteractionFocus.idle_keys = " / ".join(keys)
	InteractionFocus.idle_caption = lesson.label
