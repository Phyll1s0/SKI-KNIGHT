extends CanvasLayer
class_name RestMenu

var _save_point: Node = null
var _did_pause_tree := false
var _screen: Control = null
var _status_label: Label = null
var _skin_button: Button = null
var _refit_button: Button
@onready var _caption := Label.new()
@onready var _choices := HBoxContainer.new()
const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const BENCH := preload("res://scripts/ui/RefitBench.gd")
var _bench: BENCH

const _BLONDE_SKIN_UNLOCK_FLAG := "heroine_blonde_skin_unlocked"
const _BLONDE_SKIN_EQUIPPED_FLAG := "heroine_blonde_skin_equipped"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 190
	_build_ui()
	visible = false

func configure(save_point: Node) -> void:
	_save_point = save_point

func open_menu() -> bool:
	if _save_point == null or not _save_point.has_method("has_nearby_player") \
			or not bool(_save_point.call("has_nearby_player")):
		return false
	if visible or get_tree().paused or not _save_point.rest_and_save():
		return false
	visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	else:
		_did_pause_tree = false
	var room_name := GameManager.current_room_name
	INK.set_title(_status_label, room_name if not room_name.is_empty() else "风雪暂歇")
	_refresh_skin_button()
	_show_bench(false)
	_focus_choice(_refit_button)
	return true

func close_menu() -> void:
	if not visible:
		return
	visible = false
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false

func is_open() -> bool:
	return visible

func restore_and_save(persist_progress: bool = true) -> bool:
	if _save_point == null or not _save_point.has_method("rest_and_save"):
		return false
	var restored := bool(_save_point.call("rest_and_save", persist_progress))
	if restored:
		close_menu()
	return restored

func open_area_map() -> bool:
	return _browse("full_map_ui", "Map", "open_map", "map_closed")

func open_oath_menu() -> bool:
	return _browse("snow_oath_ui", "Oaths", "open_menu", "closed")

func open_story_log() -> bool:
	return _browse("story_log_ui", "StoryLog", "open_log", "closed")

# Lend the current pause to the child page. Returning is not another rest:
# it must not refill health, renew rescue charges, or write a second save.
func _browse(group: String, choice: String, action: String, done: String) -> bool:
	var page := get_tree().get_first_node_in_group(group)
	if page == null or not visible:
		return false
	hide()
	page.call(action)
	if not page.visible:
		_resume_at(choice)
		return false
	page.connect(done, _resume_at.bind(choice), CONNECT_ONE_SHOT)
	return true

func _resume_at(choice: String) -> void:
	show()
	var button := _choices.get_node(choice) as Button
	button.grab_focus()
	_focus_choice(button)

func toggle_cosmetic_skin(persist_progress: bool = true) -> bool:
	if not GameManager.has_story_flag(_BLONDE_SKIN_UNLOCK_FLAG):
		return false
	var equip_blonde := not GameManager.has_story_flag(_BLONDE_SKIN_EQUIPPED_FLAG)
	GameManager.set_story_flag(_BLONDE_SKIN_EQUIPPED_FLAG, equip_blonde)
	for player in get_tree().get_nodes_in_group("player"):
		if player.has_method("refresh_cosmetic_skin"):
			player.call("refresh_cosmetic_skin")
	_refresh_skin_button()
	INK.set_title(_status_label, "当前外观：%s" % ("晨曦淡金发" if equip_blonde else "冰蓝银白发"))
	if persist_progress:
		SaveSystem.save()
	return true

func _refresh_skin_button() -> void:
	if _skin_button == null:
		return
	var unlocked := GameManager.has_story_flag(_BLONDE_SKIN_UNLOCK_FLAG)
	_skin_button.visible = unlocked
	_skin_button.disabled = not unlocked
	if unlocked:
		var blonde_equipped := GameManager.has_story_flag(_BLONDE_SKIN_EQUIPPED_FLAG)
		_skin_button.set_meta("caption","切换发色：%s" % ("冰蓝银白" if blonde_equipped else "晨曦淡金"))
		if _skin_button.has_focus(): _focus_choice(_skin_button)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if KeybindManager.panel_back(event):
		if _bench != null and _bench.visible:
			_show_bench(false)
		else:
			close_menu()
		get_viewport().set_input_as_handled()

func _show_bench(active: bool) -> void:
	$Screen/Panel.visible = not active
	if active:
		if _bench == null:
			_bench = BENCH.new()
			_bench.name = "RefitBench"
			_bench.back.connect(_show_bench.bind(false))
			_screen.add_child(_bench)
		_bench.open(true)
	else:
		if _bench != null:
			_bench.hide()
		var ready_parts := EquipmentManager.REFITS.keys().any(EquipmentManager.can_refit)
		_refit_button.set_meta("caption","装备改良  ◆" if ready_parts else "装备改良")
		_refit_button.grab_focus()

func _build_ui() -> void:
	var font := SceneManager.get_ui_font()
	_screen = Control.new()
	_screen.name = "Screen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.01, 0.025, 0.045, 0.74)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(dim)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -530
	panel.offset_top = -198
	panel.offset_right = 530
	panel.offset_bottom = 198
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_screen.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",20)
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(content)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	INK.heading(_status_label,44)
	content.add_child(_status_label)
	_choices.alignment = BoxContainer.ALIGNMENT_CENTER
	_choices.add_theme_constant_override("separation",15)
	content.add_child(_choices)
	_refit_button = _choice("Refit","装备改良",EquipmentManager.gear_icon(EquipmentManager.Slot.SNOWBOARD),_show_bench.bind(true))
	_choice("Oaths","调整雪誓徽记",FOLIO.icon(FOLIO.MOUNT),open_oath_menu)
	_choice("Map","区域地图",_keepsake(Rect2(1040,510,486,500)),open_area_map)
	_choice("StoryLog","翻阅手记",FOLIO.icon(FOLIO.LETTER),open_story_log)
	_skin_button = _choice("CosmeticSkin","发色",_pin(1),toggle_cosmetic_skin)
	_choice("Close","启程",_pin(0),close_menu)
	_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_caption.add_theme_font_override("font",font)
	_caption.add_theme_font_size_override("font_size",25)
	_caption.add_theme_color_override("font_color",INK.GOLD)
	content.add_child(_caption)

func _keepsake(rect: Rect2) -> Texture2D:
	var icon := AtlasTexture.new()
	icon.atlas = preload("res://assets/generated/foregrounds/pass_keepsakes.png")
	icon.region = rect
	return icon

func _pin(index: int) -> Texture2D:
	return FOLIO.pin(SnowOathManager.OATH_ORDER[index])

func _focus_choice(button: Button) -> void:
	_caption.text = button.get_meta("caption")
	for choice in _choices.get_children():
		choice.self_modulate = Color.WHITE if choice == button else Color("#9bb3cb")
		choice.queue_redraw()

func _choice(id: String, title: String, icon: Texture2D, action: Callable) -> Button:
	var button := Button.new()
	button.name = id
	button.set_meta("caption",title)
	button.custom_minimum_size = Vector2(150,150)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	INK.style_button(button)
	button.draw.connect(func():
		var c := button.size/2
		var active := button.has_focus()
		var d := 110 if active else 88
		button.draw_circle(c,62,Color("#081728bb"),true,-1,true)
		button.draw_arc(c,61,0,TAU,64,INK.GOLD if active else Color("#89adc477"),1.6,true)
		button.draw_texture_rect(icon,Rect2(c-Vector2.ONE*d/2,Vector2.ONE*d),false)
	)
	button.focus_entered.connect(_focus_choice.bind(button))
	button.pressed.connect(action)
	_choices.add_child(button)
	return button
