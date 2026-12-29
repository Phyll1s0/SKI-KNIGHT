extends "res://scripts/ui/InputFolio.gd"

const DEADZONE_MIN: float = 0.05
const DEADZONE_MAX: float = 0.5
const DEFAULT_DEADZONE: float = 0.15

@onready var sensitivity_slider := HSlider.new()
var _did_pause_tree := false

func _ready() -> void:
	_build("重置灵敏度", _reset_to_default, close_panel, sensitivity_slider)
	var deadzone := InputMap.action_get_deadzone("move_left")
	sensitivity_slider.min_value = 1.0 - DEADZONE_MAX
	sensitivity_slider.max_value = 1.0 - DEADZONE_MIN
	sensitivity_slider.step = 0.01
	sensitivity_slider.value = 1.0 - (deadzone if deadzone > 0.0 else DEFAULT_DEADZONE)
	sensitivity_slider.value_changed.connect(_on_sensitivity_changed)
	sensitivity_slider.drag_ended.connect(TrailOptions.flush.unbind(1))

func open_panel() -> void:
	_open()
	if not get_tree().paused and get_parent().name != &"MainMenu":
		get_tree().paused = true
		_did_pause_tree = true

func close_panel() -> void:
	TrailOptions.flush()
	hide()
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false

func _on_sensitivity_changed(value: float) -> void:
	TrailOptions.change("deadzone", 1.0 - value)
	_refresh()

func _refresh() -> void:
	super()
	if selected.is_empty():
		device.text = "灵敏度"
		_value("%d%%" % roundi(sensitivity_slider.value * 100))
		hint_label.text = "左摇杆控制移动"
	else:
		hint_label.text = "在按键设置中更改"

func _reset_to_default() -> void:
	sensitivity_slider.value = 1.0 - DEFAULT_DEADZONE
	_show_page(0)

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if sensitivity_slider.has_focus():
		var step := int(event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_left", true))
		if step:
			sensitivity_slider.value += 0.05 * step
			get_viewport().set_input_as_handled()
			return
	_navigation(event, close_panel)
