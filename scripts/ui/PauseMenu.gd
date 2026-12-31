extends Control

const INK := preload("res://scripts/ui/SummitUI.gd")
const BENCH := preload("res://scripts/ui/RefitBench.gd")
const Ledger := preload("res://scripts/ui/RidgeLedger.gd")
const Art := preload("res://scripts/systems/TrailHardware.gd")
var kit: BENCH
var _location: Label

@onready var keybind_settings: Control = $KeybindSettings
@onready var gamepad_settings: Control = $GamepadSettings

func _ready() -> void:
	add_to_group("pause_menu")
	visible = false
	process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	_build_pause()
	$Controls.back.connect(_show_controls.bind(false))
	SaveSystem.save_recovered.connect(_on_save_recovered)
	$VBox/EquipmentBtn.pressed.connect(_show_kit)
	$VBox/BackpackBtn.pressed.connect(_show_backpack)
	$VBox/AchievementsBtn.pressed.connect(_show_achievements.bind(true))
	$AchievementsPage.back.connect(_show_achievements.bind(false))

func _build_pause() -> void:
	var wash := GradientTexture2D.new()
	wash.gradient = Gradient.new()
	wash.gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.52, 1.0])
	wash.gradient.colors = PackedColorArray([Color("#06131bf9"), Color("#081922ec"), Color("#06111c64"), Color("#040e1836")])
	wash.fill_to = Vector2.RIGHT
	var backdrop := Ledger.image($BG, wash, Rect2())
	backdrop.stretch_mode = TextureRect.STRETCH_SCALE
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	INK.heading($VBox/Title, 62)
	_location = Ledger.label($VBox, "", Rect2(), 28, Ledger.TEAL, HORIZONTAL_ALIGNMENT_CENTER)
	_location.custom_minimum_size.y = 44
	$VBox.move_child(_location, 1)
	_location.draw.connect(_underline)
	var pack := AtlasTexture.new()
	pack.atlas = preload(Art.KEEPSAKES)
	pack.region = Art.REGIONS[Art.Part.PACK]
	var icons := {
		"ContinueBtn": Ledger.emblem(Ledger.VISTA), "EquipmentBtn": Ledger.emblem(Ledger.POLES),
		"BackpackBtn": pack, "JournalBtn": Ledger.emblem(Ledger.QUILL),
		"AchievementsBtn": Ledger.emblem(Ledger.STAR), "SettingsBtn": Ledger.emblem(Ledger.PAD),
		"MenuBtn": Ledger.emblem(Ledger.SHUT),
	}
	var face := INK.menu_face(0.24, 1)
	for key in icons:
		var button: Button = $VBox.get_node(key)
		INK.style_button(button)
		button.add_theme_font_override("font", face)
		button.add_theme_font_size_override("font_size", 30)
		button.custom_minimum_size.y = 52
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.draw.connect(_draw_choice.bind(button, icons[key]))

func _underline() -> void:
	var center := Vector2(_location.size.x * 0.5, _location.size.y + 4)
	for side in [-1, 1]:
		_location.draw_line(center + Vector2(side * 10, 0), center + Vector2(side * 124, 0), Ledger.STITCH)
	Ledger.lozenge(_location, center, 4, INK.GOLD)

func _draw_choice(button: Button, icon: Texture2D) -> void:
	var active := button.has_focus()
	var tint := Color.WHITE if active else Color("#adc2cb")
	button.draw_texture_rect(icon, Rect2(43, (button.size.y - 40) * 0.5, 40, 40), false, tint)
	if active:
		var edge := Vector2(84, button.size.y - 2)
		button.draw_line(edge, Vector2(button.size.x - 84, edge.y), Ledger.STITCH)

func _show_achievements(open: bool) -> void:
	$VBox.visible = not open
	if open:
		$AchievementsPage.open(true)
	else:
		$AchievementsPage.hide()
		$VBox/AchievementsBtn.grab_focus()

func _show_controls(open: bool) -> void:
	$VBox.visible = not open
	$Controls.visible = open
	if not open: $VBox/SettingsBtn.grab_focus()

func _show_backpack() -> void:
	var bag := get_tree().get_first_node_in_group("backpack_ui")
	if not bag or bag.visible:
		return
	$VBox.hide()
	bag.closed.connect(_hide_backpack, CONNECT_ONE_SHOT)
	bag.open_pack()

func _hide_backpack() -> void:
	$VBox.show()
	$VBox/BackpackBtn.grab_focus()

func _show_kit() -> void:
	$VBox.hide()
	if kit == null:
		kit = BENCH.new()
		kit.name = "Equipment"
		kit.back.connect(_hide_kit)
		add_child(kit)
	kit.open()

func _hide_kit() -> void:
	kit.hide()
	$VBox.show()
	$VBox/EquipmentBtn.grab_focus()

func open_menu() -> void:
	if visible or SceneManager.is_world_input_blocked():
		return
	INK.set_title($VBox/Title, "暂停")
	visible = true
	_location.text = GameManager.current_room_name
	_location.visible = not _location.text.is_empty()
	if kit != null:
		kit.hide()
	$Controls.hide()
	$AchievementsPage.hide()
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
	var chart := get_tree().get_first_node_in_group("full_map_ui")
	if chart and chart.is_open():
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

func _on_save_recovered() -> void:
	if visible:
		INK.set_title($VBox/Title, "暂停")


func _on_menu_pressed() -> void:
	if not GameManager.developer_mode_enabled and not SaveSystem.save():
		INK.set_title($VBox/Title, "未能存档")
		$VBox/MenuBtn.grab_focus()
		return
	# Keep the departing world frozen through the fade. SceneManager
	# releases the pause when it replaces the scene.
	hide()
	SceneManager.go_to("res://scenes/ui/MainMenu.tscn")

func _show_journal(open: bool) -> void:
	var was_open: bool = $Journal.visible
	$VBox.visible = not open
	$Journal.visible = open
	if not open:
		if was_open:
			$VBox/JournalBtn.grab_focus()
		else:
			$VBox/ContinueBtn.grab_focus()
		return
	$Journal.refresh(_get_current_objective())

func _get_current_objective() -> String:
	return preload("res://scripts/systems/MountainJourney.gd").question(get_tree().current_scene)
