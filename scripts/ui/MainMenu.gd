extends Control

const INPUT_GUARD_DURATION := 0.25
const REPOSITORY_URL := "https://github.com/Phyll1s0/SKI-KNIGHT"

@onready var main_buttons := $MainButtons
@onready var start_btn: Button = $MainButtons/StartBtn
@onready var settings_menu := $SettingsMenu
@onready var picker := $Journeys

var _menu_input_guard_active := true


func _ready() -> void:
	TrailLab.abandon()
	get_tree().paused = false
	main_buttons.set_enabled(false)
	main_buttons.modulate.a = 0.0
	create_tween().tween_property(main_buttons, "modulate:a", 1.0, 0.45).set_trans(Tween.TRANS_SINE)
	_release_input_guard.call_deferred()


func _on_title() -> bool:
	return main_buttons.is_visible_in_tree() and not _menu_input_guard_active and not SceneManager.is_transitioning()


func _on_start_pressed() -> void:
	if not _on_title():
		return
	main_buttons.hide()
	picker.open()


func _close_slots() -> void:
	picker.hide()
	_return_to(start_btn)


func _open_achievements() -> void:
	if not _on_title():
		return
	main_buttons.hide()
	$AchievementsPage.open(false)


func _close_achievements() -> void:
	$AchievementsPage.hide()
	_return_to($MainButtons/AchievementsBtn)


func _on_settings_pressed() -> void:
	if not _on_title():
		return
	main_buttons.hide()
	settings_menu.show()


func _on_back_pressed() -> void:
	settings_menu.hide()
	_return_to($MainButtons/SettingsBtn)


func _return_to(button: Button) -> void:
	main_buttons.show()
	button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if settings_menu.visible and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_on_back_pressed()


func _open_repository() -> void:
	if _on_title() and OS.shell_open(REPOSITORY_URL) != OK:
		$MainButtons/Hint.text = "无法打开浏览器"


func _on_quit_pressed() -> void:
	if _on_title() and not OS.has_feature("web"):
		SoundManager.request_quit()


func _release_input_guard() -> void:
	await get_tree().create_timer(INPUT_GUARD_DURATION).timeout
	while _is_menu_activation_still_pressed():
		await get_tree().process_frame
	_menu_input_guard_active = false
	main_buttons.set_enabled(true)
	start_btn.grab_focus()


func _is_menu_activation_still_pressed() -> bool:
	return _is_action_pressed_if_exists("ui_accept") \
		or _is_action_pressed_if_exists("ui_select") \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)

func _is_action_pressed_if_exists(action_name: String) -> bool:
	return InputMap.has_action(action_name) and Input.is_action_pressed(action_name)


func _start_fresh() -> void:
	GameManager.player_max_hp          = GameManager.BASE_PLAYER_MAX_HP
	GameManager.player_hp              = GameManager.BASE_PLAYER_MAX_HP
	GameManager.player_exp             = 0
	GameManager.player_level           = 1
	GameManager.player_attack          = GameManager.BASE_PLAYER_ATTACK
	GameManager.evolution_count        = 0
	GameManager.has_double_jump        = false
	GameManager.gold                   = 0
	GameManager.has_suit_fragment      = false
	GameManager.has_goggles_part       = false
	GameManager.has_ice_blade          = false
	GameManager.respawn_position       = Vector2.ZERO
	GameManager.respawn_scene          = ""
	GameManager.story_flags.clear()
	GameManager.set_story_flag(preload("res://scripts/patrol/PatrolLinks.gd").FRESH)
	GameManager.clear_room_progress()
	EquipmentManager.equipment_level[EquipmentManager.Slot.HELMET]    = 0
	EquipmentManager.equipment_level[EquipmentManager.Slot.GOGGLES]   = 0
	EquipmentManager.equipment_level[EquipmentManager.Slot.SNOWBOARD] = 0
	EquipmentManager.equipment_level[EquipmentManager.Slot.SUIT]      = 0
	EquipmentManager.unlocked_level[EquipmentManager.Slot.HELMET]    = 0
	EquipmentManager.unlocked_level[EquipmentManager.Slot.GOGGLES]   = 0
	EquipmentManager.unlocked_level[EquipmentManager.Slot.SNOWBOARD] = 0
	EquipmentManager.unlocked_level[EquipmentManager.Slot.SUIT]      = 0
	GameManager.pending_equipment_drops.clear()
	EquipmentManager.ensure_departure_goggles()
	GameManager.rest_pacing_samples.clear()
	GameManager.clear_death_retry_state()
	SkillManager.unlocked_skills[SkillManager.Skill.ICE_BLADE]       = false
	SkillManager.unlocked_skills[SkillManager.Skill.PARALLEL_SKIING] = false
	SkillManager.unlocked_skills[SkillManager.Skill.CARVING]         = false
	SkillManager.unlocked_skills[SkillManager.Skill.BACK_FLIP]       = false
	StoryLogManager.reset()
	SnowOathManager.reset()
	PlaytestTelemetry.start_new_save_session()
	SceneManager.go_to("res://scenes/ui/NewGameIntro.tscn")
