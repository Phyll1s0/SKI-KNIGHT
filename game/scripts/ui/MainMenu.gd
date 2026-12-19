extends Control
# 主菜单

const INPUT_GUARD_DURATION := 0.25
const INK := preload("res://scripts/ui/SummitUI.gd")

@onready var title_label: Label = $Title
@onready var subtitle: Label = $Subtitle
@onready var main_buttons: VBoxContainer = $MainButtons
@onready var settings_menu := $SettingsMenu
@onready var continue_btn: Button = $MainButtons/ContinueBtn
@onready var start_btn: Button = $MainButtons/StartBtn
@onready var settings_btn: Button = $MainButtons/SettingsBtn
@onready var quit_btn: Button = $MainButtons/QuitBtn

var _menu_input_guard_active: bool = true

func _ready() -> void:
	TrailLab.abandon()
	get_tree().paused = false
	quit_btn.visible = not OS.has_feature("web")
	_menu_input_guard_active = true
	_set_menu_input_enabled(false)
	_build_slots()
	_refresh_save_ui()
	INK.heading(title_label, 108)
	$Overwrite/Keep.pressed.connect(_cancel_new_game)
	$Overwrite/Replace.pressed.connect(_confirm_new_game)
	settings_menu.back.connect(_on_back_pressed)
	$MainButtons/AchievementsBtn.pressed.connect(_open_achievements)
	$AchievementsPage.back.connect(_close_achievements)
	for group in [main_buttons, $Overwrite]:
		for item in group.get_children():
			if item is Button:
				INK.style_button(item)
	_animate_entrance()
	_release_input_guard.call_deferred()

func _refresh_save_ui() -> void:
	subtitle.text = get_window().title
	continue_btn.visible = SaveSystem.has_save()
	$MainButtons/SlotBtn.text = "存档 %02d" % SaveSystem.active_slot

func _build_slots() -> void:
	$MainButtons/SlotBtn.pressed.connect(_open_slots)
	for n in range(1,SaveSystem.SLOT_COUNT+1):
		var button := Button.new()
		button.custom_minimum_size.y = 44
		button.pressed.connect(_choose_slot.bind(n))
		$Slots.add_child(button)
		INK.style_button(button)
	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size.y = 40
	back.pressed.connect(_close_slots)
	$Slots.add_child(back)
	INK.style_button(back)

func _open_slots() -> void:
	if _menu_input_guard_active or SceneManager.is_transitioning(): return
	for i in SaveSystem.SLOT_COUNT:
		$Slots.get_child(i).text = "%02d     %s" % [i+1,SaveSystem.slot_label(i+1)]
	main_buttons.hide()
	$Slots.show()
	$Slots.get_child(SaveSystem.active_slot-1).grab_focus()

func _choose_slot(n: int) -> void:
	SaveSystem.select_slot(n)
	_refresh_save_ui()
	_close_slots()
	(continue_btn if continue_btn.visible else start_btn).grab_focus()

func _close_slots() -> void:
	$Slots.hide()
	main_buttons.show()
	$MainButtons/SlotBtn.grab_focus()

func _animate_entrance() -> void:
	title_label.modulate.a = 0.0
	subtitle.modulate.a = 0.0
	main_buttons.modulate.a = 0.0
	var tween := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(title_label, "modulate:a", 1.0, 0.48)
	tween.tween_property(subtitle, "modulate:a", 1.0, 0.55)
	tween.tween_property(main_buttons, "modulate:a", 1.0, 0.42).set_delay(0.12)

func _on_continue_pressed() -> void:
	if _menu_input_guard_active:
		return
	if SceneManager.is_transitioning() or not main_buttons.visible:
		return
	if SaveSystem.load_save(true):
		PlaytestTelemetry.discard_session()
	else:
		subtitle.text = "存档未能读取，原文件已保留。"

func _on_start_pressed() -> void:
	if _menu_input_guard_active or SceneManager.is_transitioning() or not main_buttons.visible:
		return
	if SaveSystem.has_save():
		main_buttons.hide()
		$Overwrite/Question.text = "替换存档 %02d？" % SaveSystem.active_slot
		$Overwrite.show()
		$Overwrite/Keep.grab_focus()
		return
	_start_fresh()

func _cancel_new_game() -> void:
	$Overwrite.hide()
	main_buttons.show()
	start_btn.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if settings_menu.visible and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_on_back_pressed()
		return
	if $Slots.visible and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_close_slots()
	elif $Overwrite.visible and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_cancel_new_game()

func _confirm_new_game() -> void:
	if $Overwrite.visible and not SceneManager.is_transitioning():
		$Overwrite.hide()
		_start_fresh()

func _start_fresh() -> void:
	SaveSystem.delete_save()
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

func _open_achievements() -> void:
	if _menu_input_guard_active or SceneManager.is_transitioning() or not main_buttons.visible:
		return
	main_buttons.hide()
	$AchievementsPage.open(false)

func _close_achievements() -> void:
	$AchievementsPage.hide()
	main_buttons.show()
	$MainButtons/AchievementsBtn.grab_focus()

func _on_settings_pressed() -> void:
	if _menu_input_guard_active:
		return
	main_buttons.visible = false
	settings_menu.modulate.a = 0.0
	settings_menu.visible = true
	create_tween().tween_property(settings_menu, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC)

func _on_quit_pressed() -> void:
	if _menu_input_guard_active:
		return
	if OS.has_feature("web"):
		return
	SoundManager.request_quit()

func _on_back_pressed() -> void:
	if _menu_input_guard_active:
		return
	settings_menu.visible = false
	main_buttons.modulate.a = 0.0
	main_buttons.visible = true
	settings_btn.grab_focus()
	create_tween().tween_property(main_buttons, "modulate:a", 1.0, 0.2).set_trans(Tween.TRANS_CUBIC)

func _release_input_guard() -> void:
	await get_tree().create_timer(INPUT_GUARD_DURATION).timeout
	while _is_menu_activation_still_pressed():
		await get_tree().process_frame
	_menu_input_guard_active = false
	_set_menu_input_enabled(true)
	(continue_btn if continue_btn.visible else start_btn).grab_focus()

func _set_menu_input_enabled(enabled: bool) -> void:
	continue_btn.disabled = not enabled
	start_btn.disabled = not enabled
	settings_btn.disabled = not enabled
	quit_btn.disabled = not enabled
	$MainButtons/SlotBtn.disabled = not enabled
	$MainButtons/AchievementsBtn.disabled = not enabled

func _is_menu_activation_still_pressed() -> bool:
	return _is_action_pressed_if_exists("ui_accept") \
		or _is_action_pressed_if_exists("ui_select") \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) \
		or Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE)

func _is_action_pressed_if_exists(action_name: String) -> bool:
	return InputMap.has_action(action_name) and Input.is_action_pressed(action_name)
