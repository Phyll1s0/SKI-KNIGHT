extends CanvasLayer

const INITIAL_DELAY := 2.8
const GAP_DURATION := 1.6

enum TutorialPhase {
	INITIAL_WAIT,
	SHOW_MOVE,
	GAP_AFTER_MOVE,
	SHOW_BRAKE,
	SHOW_JUMP,
	GAP_AFTER_JUMP,
	SHOW_ATTACK,
	DONE,
}

@onready var hint_panel: PanelContainer = $CenterContainer/HintPanel
@onready var keys_label: Label = $CenterContainer/HintPanel/Padding/VBox/KeysLabel

var _phase: TutorialPhase = TutorialPhase.INITIAL_WAIT
var _timer: float = INITIAL_DELAY
var _did_move_input: bool = false
var _did_brake_input := false
var _did_jump_input: bool = false
var _did_attack_input: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	hint_panel.visible = false
	KeybindManager.prompt_changed.connect(_on_bindings_changed)

func _process(delta: float) -> void:
	if SceneManager.is_world_input_blocked():
		hint_panel.hide()
		return
	if not hint_panel.visible:
		_on_bindings_changed()
	_capture_action_progress()

	if _phase == TutorialPhase.DONE:
		set_process(false)
		return

	match _phase:
		TutorialPhase.INITIAL_WAIT:
			_timer -= delta
			if _timer <= 0.0:
				_begin_move_phase()
		TutorialPhase.SHOW_MOVE:
			if _did_move_input:
				_hide_hint()
				_phase = TutorialPhase.GAP_AFTER_MOVE
				_timer = GAP_DURATION
		TutorialPhase.GAP_AFTER_MOVE:
			_timer -= delta
			if _timer <= 0.0:
				if _did_brake_input:
					_begin_jump_phase()
				else:
					_phase = TutorialPhase.SHOW_BRAKE
					_show_brake_hint()
		TutorialPhase.SHOW_BRAKE:
			if _did_brake_input:
				_hide_hint()
				_begin_jump_phase()
		TutorialPhase.SHOW_JUMP:
			if _did_jump_input:
				_hide_hint()
				_phase = TutorialPhase.GAP_AFTER_JUMP
				_timer = GAP_DURATION
		TutorialPhase.GAP_AFTER_JUMP:
			_timer -= delta
			if _timer <= 0.0:
				_begin_attack_phase()
		TutorialPhase.SHOW_ATTACK:
			if _did_attack_input:
				_hide_hint()
				_phase = TutorialPhase.DONE
		TutorialPhase.DONE:
			pass

func _on_bindings_changed() -> void:
	match _phase:
		TutorialPhase.SHOW_MOVE:
			_show_move_hint()
		TutorialPhase.SHOW_BRAKE:
			_show_brake_hint()
		TutorialPhase.SHOW_JUMP:
			_show_jump_hint()
		TutorialPhase.SHOW_ATTACK:
			_show_attack_hint()
		_:
			pass

func _show_move_hint() -> void:
	_show_hint("%s / %s" % [KeybindManager.get_prompt_text("move_left"), KeybindManager.get_prompt_text("move_right")], "移动")

func _show_jump_hint() -> void:
	_show_hint(KeybindManager.get_prompt_text("jump"), "跳跃")

func _show_brake_hint() -> void:
	_show_hint(KeybindManager.get_prompt_text("brake"), "按住刹车")

func _show_attack_hint() -> void:
	_show_hint(KeybindManager.get_prompt_text("attack"), "攻击")

func _begin_move_phase() -> void:
	if _did_move_input:
		_phase = TutorialPhase.GAP_AFTER_MOVE
		_timer = GAP_DURATION
		return
	_show_move_hint()
	_phase = TutorialPhase.SHOW_MOVE

func _begin_jump_phase() -> void:
	if _did_jump_input:
		_phase = TutorialPhase.GAP_AFTER_JUMP
		_timer = GAP_DURATION
		return
	_show_jump_hint()
	_phase = TutorialPhase.SHOW_JUMP

func _begin_attack_phase() -> void:
	if _did_attack_input:
		_phase = TutorialPhase.DONE
		return
	_show_attack_hint()
	_phase = TutorialPhase.SHOW_ATTACK

func _show_hint(keys_text: String, description_text: String) -> void:
	keys_label.text = "%s   %s" % [keys_text, description_text]
	hint_panel.visible = true
	hint_panel.modulate.a = 1.0

func _hide_hint() -> void:
	hint_panel.visible = false

func _capture_action_progress() -> void:
	if Input.is_action_pressed("brake"):
		_did_brake_input = true
	if Input.is_action_just_pressed("move_left") or Input.is_action_just_pressed("move_right"):
		_did_move_input = true
	if Input.is_action_just_pressed("jump"):
		_did_jump_input = true
	if Input.is_action_just_pressed("attack"):
		_did_attack_input = true
