extends Control
# 主菜单

const INPUT_GUARD_DURATION := 0.25
const INK := preload("res://scripts/ui/SummitUI.gd")
const Book := preload("res://scripts/ui/RidgeLedger.gd")
const Journey := preload("res://scripts/systems/MountainJourney.gd")
@onready var _folio := Control.new()
@onready var _leaf := Control.new()
var _plate: TextureRect
var _place: Label
var _number: Label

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
	_frame_dawn()
	$Overwrite/Keep.pressed.connect(_cancel_new_game)
	$Overwrite/Replace.pressed.connect(_confirm_new_game)
	settings_menu.back.connect(_on_back_pressed)
	$MainButtons/AchievementsBtn.pressed.connect(_open_achievements)
	$AchievementsPage.back.connect(_close_achievements)
	var text_face := INK.menu_face(0.28, 1)
	for group in [main_buttons, $Overwrite]:
		for item in group.get_children():
			if item is Button:
				INK.style_button(item, true)
				item.add_theme_font_override("font", text_face)
				item.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	_animate_entrance()
	_release_input_guard.call_deferred()

func _frame_dawn() -> void:
	# Shade only the edge with the type, leaving the summit in sunlight.
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.0, 0.24, 0.5, 0.72, 1.0])
	wash.gradient.colors = PackedColorArray([Color("#071424ed"), Color("#0b1e36cd"),
		Color("#0e21354f"), Color("#14273a12"), Color("#151e3200")])
	wash.fill_to = Vector2.RIGHT
	var edge := Book.image($BG, wash, Rect2())
	edge.stretch_mode = TextureRect.STRETCH_SCALE
	edge.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	INK.set_title(title_label, title_label.text)
	subtitle.add_theme_font_override("font", INK.menu_face(0.38, 7))
	INK.menu_caption($Overwrite/Question, 39)

func _refresh_save_ui() -> void:
	subtitle.text = get_window().title
	continue_btn.visible = SaveSystem.has_save()
	$MainButtons/SlotBtn.text = "存档 %02d" % SaveSystem.active_slot

func _build_slots() -> void:
	add_child(_folio)
	move_child(_folio, $Slots.get_index())
	_folio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_folio.add_child(_leaf)
	Book.bind(_folio, _leaf)
	_number = Book.label(_leaf, "", Rect2(112, 94, 452, 64), 44, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	INK.menu_caption(_number, 44)
	_plate = Book.image(_leaf, null, Rect2(112, 198, 452, 240))
	_plate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	Book.band(_leaf, 462, 123, 553)
	_place = Book.label(_leaf, "", Rect2(106, 482, 464, 56), 30, INK.IVORY, HORIZONTAL_ALIGNMENT_CENTER)
	Book.title(_leaf, "存档", Rect2(710, 94, 450, 64), 49)
	Book.band(_leaf, 175, 746, 1124)
	_folio.hide()
	$Slots.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	$Slots.size.x = 452
	_folio.resized.connect(_fit_slots)
	_fit_slots()
	$MainButtons/SlotBtn.pressed.connect(_open_slots)
	for n in range(1,SaveSystem.SLOT_COUNT+1):
		var button := Button.new()
		button.custom_minimum_size.y = 64
		button.add_theme_font_size_override("font_size", 29)
		button.add_theme_font_override("font", INK.PRINT_FACE)
		button.focus_entered.connect(_preview_slot.bind(n))
		button.pressed.connect(_choose_slot.bind(n))
		$Slots.add_child(button)
		INK.style_button(button)
	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size.y = 86
	back.add_theme_font_override("font", INK.PRINT_FACE)
	back.add_theme_font_size_override("font_size", 28)
	back.pressed.connect(_close_slots)
	$Slots.add_child(back)
	INK.style_button(back)

func _fit_slots() -> void:
	$Slots.scale = _leaf.scale
	$Slots.position = _leaf.position + Vector2(709, 198) * _leaf.scale

func _preview_slot(n: int) -> void:
	var preview := SaveSystem.slot_preview(n)
	var area: String = preview.area
	_number.text = "%02d" % n
	_place.text = "山脚小屋" if preview.label == "空白" else preview.label
	_plate.visible = not area.is_empty()
	if not _plate.visible:
		_plate.texture = null
		return
	for i in Journey.ACTS.size():
		if area in Journey.ACTS[i] and not area in Journey.VIEWS:
			area = Journey.SPINE[i]
			break
	_plate.texture = load("res://assets/generated/backgrounds/" + Journey.VIEWS.get(area, "dawn_refuge.png"))
	_plate.modulate.a = 0.6
	_plate.create_tween().tween_property(_plate, "modulate:a", 1.0, 0.2)

func _open_slots() -> void:
	if _menu_input_guard_active or SceneManager.is_transitioning(): return
	for i in SaveSystem.SLOT_COUNT:
		var label := SaveSystem.slot_label(i+1)
		var button := $Slots.get_child(i) as Button
		button.set_meta(&"new_journey", label == "空白")
		button.text = "%02d    %s" % [i+1,"新旅程" if label == "空白" else label]
	main_buttons.hide()
	_folio.show()
	_fit_slots()
	$Slots.show()
	$Slots.get_child(SaveSystem.active_slot-1).grab_focus()

func _choose_slot(n: int) -> void:
	if not $Slots.visible or _menu_input_guard_active or SceneManager.is_transitioning():
		return
	SaveSystem.select_slot(n)
	if SaveSystem.active_slot != n:
		return
	# Start only the empty journey shown on the page. A file may have
	# appeared or disappeared while the picker was open.
	if $Slots.get_child(n - 1).get_meta(&"new_journey", false) and not SaveSystem.has_save():
		_start_fresh()
		return
	_refresh_save_ui()
	_close_slots()
	(continue_btn if continue_btn.visible else start_btn).grab_focus()

func _close_slots() -> void:
	$Slots.hide()
	_folio.hide()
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
	if $Slots.visible and not SceneManager.is_transitioning() and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_close_slots()
	elif $Overwrite.visible and KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		_cancel_new_game()

func _confirm_new_game() -> void:
	if $Overwrite.visible and not SceneManager.is_transitioning():
		$Overwrite.hide()
		SaveSystem.delete_save()
		_start_fresh()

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
