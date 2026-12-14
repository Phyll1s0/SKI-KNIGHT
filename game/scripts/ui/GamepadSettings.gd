extends Control

const Book := preload("res://scripts/ui/RidgeLedger.gd")

@onready var sensitivity_slider: HSlider = $Overlay/Panel/VBox/Content/SensitivityRow/Slider
@onready var sensitivity_value: Label = $Overlay/Panel/VBox/Content/SensitivityRow/ValueLabel
@onready var mapping_list: VBoxContainer = $Overlay/Panel/VBox/Content/Scroll/MappingList

const DEADZONE_MIN: float = 0.05
const DEADZONE_MAX: float = 0.5
const DEFAULT_DEADZONE: float = 0.15

var _current_deadzone: float = DEFAULT_DEADZONE
var _did_pause_tree: bool = false

func _ready() -> void:
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	Book.style_input_panel($Overlay/Panel)
	Book.style_slider(sensitivity_slider, $Overlay/Panel/VBox/Content/SensitivityRow/SensitivityLabel)
	# 确保按钮在树暂停时也能接收点击事件
	$Overlay/Panel/VBox/Footer/CloseBtn.process_mode = Node.PROCESS_MODE_ALWAYS
	$Overlay/Panel/VBox/Footer/ResetBtn.process_mode = Node.PROCESS_MODE_ALWAYS
	
	# 从 project.godot 读取当前 deadzone
	var move_left_deadzone = InputMap.action_get_deadzone("move_left")
	if move_left_deadzone > 0.0:
		_current_deadzone = move_left_deadzone
	
	# 初始化滑块
	sensitivity_slider.min_value = 1.0 - DEADZONE_MAX
	sensitivity_slider.max_value = 1.0 - DEADZONE_MIN
	sensitivity_slider.step = 0.01
	sensitivity_slider.value = 1.0 - _current_deadzone
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	
	_update_sensitivity_label()
	_build_mapping_list()
	KeybindManager.bindings_changed.connect(_build_mapping_list)
	
	$Overlay/Panel/VBox/Footer/CloseBtn.pressed.connect(close_panel)
	$Overlay/Panel/VBox/Footer/ResetBtn.pressed.connect(_reset_to_default)

func open_panel() -> void:
	visible = true
	move_to_front()
	sensitivity_slider.grab_focus()
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true

func close_panel() -> void:
	visible = false
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false

func _on_sensitivity_changed(value: float) -> void:
	_current_deadzone = 1.0 - value
	_update_sensitivity_label()
	TrailOptions.change("deadzone",_current_deadzone)

func _update_sensitivity_label() -> void:
	var percentage := roundi((1.0 - _current_deadzone) * 100)
	sensitivity_value.text = str(percentage) + "%"

func _reset_to_default() -> void:
	sensitivity_slider.value = 1.0 - DEFAULT_DEADZONE

func _build_mapping_list() -> void:
	for child in mapping_list.get_children():
		child.queue_free()
	
	# 手柄按键映射说明
	var mappings := [
		{"action": "移动", "key": "左摇杆 左/右 或 方向键"},
		{"action": "跳跃", "key": KeybindManager.get_display_text_by_kind("jump", "joy_button")},
		{"action": "刹车", "key": KeybindManager.get_display_text_by_kind("brake", "joy_button")},
		{"action": "攻击", "key": KeybindManager.get_display_text_by_kind("attack", "joy_button")},
		{"action": "技能", "key": KeybindManager.get_display_text_by_kind("skill", "joy_button")},
		{"action": "交互", "key": KeybindManager.get_display_text_by_kind("interact", "joy_button")},
		{"action": "暂停/取消", "key": KeybindManager.get_display_text_by_kind("ui_cancel", "joy_button")},
	]
	
	for mapping in mappings:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		
		var action_label := Label.new()
		action_label.text = mapping["action"]
		action_label.custom_minimum_size = Vector2(130, 36)
		action_label.add_theme_font_size_override("font_size", 19)
		action_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		action_label.add_theme_color_override("font_color", Book.TEAL)
		
		var key_label := Label.new()
		key_label.text = mapping["key"]
		key_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_label.add_theme_font_size_override("font_size", 19)
		key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_label.add_theme_color_override("font_color", Book.INK.IVORY)
		
		row.add_child(action_label)
		row.add_child(key_label)
		mapping_list.add_child(row)

func _input(event: InputEvent) -> void:
	if visible and KeybindManager.panel_back(event):
		close_panel()
		get_viewport().set_input_as_handled()
