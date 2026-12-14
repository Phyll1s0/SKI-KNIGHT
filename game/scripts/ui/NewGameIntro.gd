extends Control

const INK := preload("res://scripts/ui/SummitUI.gd")
const GAME_SCENE_PATH := "res://scenes/maps/IntroCabin.tscn"
var _leaving := false
var _arrival: Array[Resource] = []

@onready var intro_label: Label = $IntroLabel

func _ready() -> void:
	INK.heading(intro_label, 44)
	intro_label.modulate.a = 0.0
	var tween := create_tween().set_trans(Tween.TRANS_SINE)
	tween.tween_property(intro_label, "modulate:a", 1.0, 0.55)
	tween.tween_callback(_prepare_cabin)
	tween.tween_interval(3.4)
	tween.tween_callback(_enter_cabin)

# A threaded request still blocks on single-threaded Web. Warm the large
# dependencies one frame at a time while the opening line is already visible.
func _prepare_cabin() -> void:
	for path in ["res://scenes/player/Player.tscn", "res://scenes/ui/Minimap.tscn",
			"res://scenes/ui/StoryLog.tscn", "res://scenes/ui/HUD.tscn", GAME_SCENE_PATH]:
		await get_tree().process_frame
		if _leaving:
			return
		_arrival.append(load(path))

func _unhandled_input(event: InputEvent) -> void:
	if SceneManager.is_transitioning() or _leaving:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("jump"):
		get_viewport().set_input_as_handled()
		_enter_cabin()

func _enter_cabin() -> void:
	if not _leaving:
		_leaving = true
		SceneManager.go_to(GAME_SCENE_PATH)
