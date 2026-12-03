extends Control

const INK := preload("res://scripts/ui/SummitUI.gd")
const BENCH := preload("res://scripts/ui/RefitBench.gd")
var kit: BENCH

@onready var keybind_settings: Control = $KeybindSettings
@onready var gamepad_settings: Control = $GamepadSettings

func _ready() -> void:
	add_to_group("pause_menu")
	visible = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	INK.heading($VBox/Title, 48)
	for button in $VBox.get_children():
		if button is Button:
			INK.style_button(button)
	$VBox/EquipmentBtn.pressed.connect(_show_kit)

func _show_kit() -> void:
	$VBox.hide()
	if kit == null:
		kit = BENCH.new()
		kit.name = "Equipment"
		kit.back.connect(_hide_kit)
		add_child(kit)
	kit.open(false)

func _hide_kit() -> void:
	kit.hide()
	$VBox.show()
	$VBox/EquipmentBtn.grab_focus()

func open_menu() -> void:
	if visible:
		return
	visible = true
	if kit != null:
		kit.hide()
	_show_journal(false)
	get_tree().paused = true

func close_menu() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if keybind_settings != null and keybind_settings.visible:
		return
	if gamepad_settings != null and gamepad_settings.visible:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if kit != null and kit.visible:
			_hide_kit()
		elif $Journal.visible:
			_show_journal(false)
		else:
			_on_continue_pressed()

func _on_continue_pressed() -> void:
	close_menu()

func _on_settings_pressed() -> void:
	if keybind_settings != null:
		keybind_settings.call("open_panel")

func _on_gamepad_pressed() -> void:
	if gamepad_settings != null:
		gamepad_settings.call("open_panel")

func _on_menu_pressed() -> void:
	SaveSystem.save()
	close_menu()
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")

func _show_journal(open: bool) -> void:
	$VBox.visible = not open
	$Journal.visible = open
	if not open:
		$VBox/ContinueBtn.grab_focus()
		return
	$Journal/Page/Room.text = GameManager.current_room_name
	$Journal/Page/Route.text = _get_current_objective()
	$Journal/Page/Stats.text = "生命 %d / %d    等级 %d    经验 %d    金币 %d" % [
		GameManager.player_hp, GameManager.player_max_hp, GameManager.player_level, GameManager.player_exp, GameManager.gold]
	var skills := PackedStringArray()
	for skill in SkillManager.Skill.values():
		if SkillManager.has_skill(skill):
			skills.append(NotificationManager.get_skill_description(skill).name)
	$Journal/Page/Kit.text = " · ".join(skills)
	$Journal/Page/Kit.visible = not skills.is_empty()
	$Journal/Page/Last.visible = not NotificationManager.last_entry.is_empty()
	$Journal/Page/Last.text = NotificationManager.last_entry
	$Journal/Page/Back.grab_focus()

func _get_current_objective() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return ""
	if GameManager.current_room_id.begins_with("rescue_") and GameManager.current_room_scene == scene.scene_file_path:
		var room := scene.get_node_or_null("MapRooms/Room_" + GameManager.current_room_id)
		if room != null:
			if GameManager.has_story_flag(room.challenge_flag):
				return "回路已通，可由两端返回主路" if GameManager.current_room_id.ends_with("_hall") else "记录已收好；落回雪道，从铜铃处返回"
			return room.challenge_name
	match String(scene.name):
		"IntroCabin":
			return "出门往冰川营地去；师父的留言在桌上"
		"TestMap":
			if GameManager.current_room_id == "post_cutting":
				if GameManager.has_story_flag("viaduct_last_mailbag") and not GameManager.has_story_flag("viaduct_mail_delivered"):
					return "可在暖窗驿站休息交信，或沿邮沟向东进冰川"
				return "沿暖窗走低道，或搭西侧升降台上运邮桥"
			if GameManager.current_room_id == "mail_viaduct":
				return "取回信号臂旁的邮袋，沿东引桥滑下山" if not GameManager.has_story_flag("viaduct_last_mailbag") else "邮袋已取回；沿东引桥前往冰川"
			if GameManager.current_room_id in ["glacier_pass", "east_post"]:
				return "沿旧邮路向东，进入冰川营地"
			if GameManager.current_room_id in ["training_yard", "training_ridge"]:
				return "沿雪窝向右；金色训练门可以绕过"
			return "越过风铃庇护所，到山口找冰川营地"
		"GlacierMaze":
			if not GameManager.has_story_flag("boss1_defeated"):
				if GameManager.current_room_id == "melt_camp":
					return "去第一锁；点燃坡顶铜炉能化开低道冰刺"
				if GameManager.has_story_flag("glacier_melt_beacon_lit") and GameManager.current_room_id == "three_ice_tongues":
					return "循亮灯穿过低道，在前庭乘缆车上锁室"
				return "选择营地道、疾滑道或旧巡山道，抵达第一锁门"
			return "从第一锁门进入暴风雪高地"
		"BlizzardHighlands":
			match GameManager.current_room_id:
				"lake_inlet": return "向东下到测雪湖；向西返回守卫前庭"
				"gauge_basin": return "沿冻湖去东岸水房，栈桥下可以补给"
				"gauge_station": return "乘索道上北岸，向西滑回前庭" if GameManager.has_story_flag("highland_lake_gauge_raised") else "在暖窗旁收紧索绳，接通北岸回路"
				"gauge_traverse": return "沿栈桥向西，雪舌尽头落回溢洪堤" if GameManager.has_story_flag("highland_survey_fieldbook") else "在北岸找巡山手簿，再顺雪舌向西滑回"
			if not GameManager.has_story_flag("boss2_defeated"):
				return "低谷避寒，高脊借风；到风门找守卫"
			return "从风门进入地下冰窟"
		"IceCave":
			if not GameManager.has_story_flag("boss3_defeated"):
				return "循蓝灯深入山腹，找看守锁链的巨人"
			return "沿解封冰道前往雪山顶峰"
		"SnowyPeak":
			if not GameManager.has_story_flag("final_boss_defeated"):
				return "登上王座，击败雪山之王"
			return "沿新雪道下山"
		"EndingVillage":
			return "和村民交谈，看看风停之后的山脚"
		_:
			return ""
