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
	$Controls.back.connect(_show_controls.bind(false))
	for button in $VBox.get_children():
		if button is Button:
			INK.style_button(button)
	$VBox/EquipmentBtn.pressed.connect(_show_kit)

func _show_controls(open: bool) -> void:
	$VBox.visible = not open
	$Controls.visible = open
	if not open: $VBox/SettingsBtn.grab_focus()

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
	$Controls.hide()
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
	if KeybindManager.panel_back(event):
		get_viewport().set_input_as_handled()
		if kit != null and kit.visible:
			_hide_kit()
		elif $Controls.visible:
			_show_controls(false)
		elif $Journal.visible:
			_show_journal(false)
		else:
			_on_continue_pressed()

func _on_continue_pressed() -> void:
	close_menu()

func _on_menu_pressed() -> void:
	SaveSystem.save()
	close_menu()
	SceneManager.go_to("res://scenes/ui/MainMenu.tscn")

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
	var relics := PackedStringArray()
	if GameManager.has_story_flag(GameManager.GUIDE_COMPASS):
		relics.append("领滑罗盘  生命 +%d" % GameManager.GUIDE_VITALITY)
	if GameManager.has_story_flag(GameManager.HOME_COMPASS):
		relics.append("归途罗盘  命中守锁者回血 3%")
	var lines := PackedStringArray()
	if not skills.is_empty(): lines.append(" · ".join(skills))
	if not relics.is_empty(): lines.append("    ".join(relics))
	$Journal/Page/Kit.text = "\n".join(lines)
	$Journal/Page/Kit.visible = not lines.is_empty()
	$Journal/Page/Last.visible = not NotificationManager.last_entry.is_empty()
	$Journal/Page/Last.text = NotificationManager.last_entry
	$Journal/Page/Back.grab_focus()

func _get_current_objective() -> String:
	var scene := get_tree().current_scene
	if scene == null:
		return ""
	if String(scene.name) in ["IntroCabin","TestMap","GlacierMaze"]:
		return "沿药橇的雪痕，寻找师父。" if GameManager.has_story_flag("boss1_defeated") else "查清师父的药橇为什么没能越过第一锁。"
	if GameManager.current_room_id.begins_with("rescue_") and GameManager.current_room_scene == scene.scene_file_path:
		match GameManager.current_room_id:
			"rescue_flag_run":
				return "师父的滑痕，刻在领滑员的罗盘上。" if GameManager.has_story_flag(GameManager.GUIDE_COMPASS) else "练习谷尽头，埋着领滑员的罗盘。"
			"rescue_crown_run":
				return "归途罗盘的针尖指向山脚。" if GameManager.has_story_flag(GameManager.HOME_COMPASS) else "越过双旗，便是归途罗盘最后停下的地方。"
		var room := scene.get_node_or_null("MapRooms/Room_" + GameManager.current_room_id)
		if room and room.challenge_flag.begins_with("workshop_"):
			return "旧工坊的回程闸已经升起。" if GameManager.has_story_flag(room.challenge_flag) else room.challenge_name
		if room != null:
			if GameManager.has_story_flag(room.challenge_flag):
				return "回路已通，可由两端返回主路" if GameManager.current_room_id.ends_with("_hall") else "记录已收好；落回雪道，从铜铃处返回"
			return room.challenge_name
	match String(scene.name):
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
			return "沿村口的雪道回到训练坡。" if not GameManager.has_story_flag("descent_homecoming_complete") else "和村民交谈，看看风停之后的山脚"
		_:
			return ""
