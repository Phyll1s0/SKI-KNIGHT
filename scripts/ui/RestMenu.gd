extends CanvasLayer
class_name RestMenu

var _save_point: Node = null
var _did_pause_tree := false
var _screen: Control = null
var _status_label: Label = null
const Wrap := preload("res://scripts/player/NorthScarf.gd")
var _skin_button: Button = null
var _wrap_button: Button
var _pack_button: Button
const Artisan := preload("res://scripts/ui/ArtisanBench.gd")
var _bench: Artisan
@onready var _caption := Label.new()
@onready var _choices := HBoxContainer.new()
const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")

const _BLONDE_SKIN_UNLOCK_FLAG := "heroine_blonde_skin_unlocked"
const _BLONDE_SKIN_EQUIPPED_FLAG := "heroine_blonde_skin_equipped"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 190
	_build_ui()
	visible = false

func configure(save_point: Node) -> void:
	_save_point = save_point
	if save_point.get("has_bench"):
		var tool := _choice("Refit", "改良", FOLIO.icon(FOLIO.STEEL), _open_bench)
		_choices.move_child(tool, 1)
		for choice in _choices.get_children():
			choice.custom_minimum_size.x = 114

func _open_bench() -> void:
	if not _bench:
		_bench = Artisan.new()
		add_child(_bench)
		_bench.closed.connect(func():
			_bench.hide()
			_screen.show()
			_resume_at("Refit")
		)
	_screen.hide()
	_bench.open()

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
	const BINDINGS := {"Map":"open_map","StoryLog":"open_story_log","Backpack":"open_pack","Oaths":"field_kit"}
	for choice in _choices.get_children():
		if BINDINGS.has(String(choice.name)):
			choice.tooltip_text = "%s · %s" % [choice.get_meta("caption"), KeybindManager.get_prompt_text(BINDINGS[String(choice.name)])]
			if choice.name == &"Map":
				choice.tooltip_text += "   /   小地图 · " + KeybindManager.get_prompt_text("toggle_minimap")
	_pack_button.grab_focus()
	_focus_choice(_pack_button)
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

func open_backpack() -> bool:
	return _browse("backpack_ui", "Backpack", "open_pack", "closed")

func open_area_map() -> bool:
	return _browse("full_map_ui", "Map", "open_nearby", "map_closed")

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
	INK.set_title(_status_label, "晨曦" if equip_blonde else "霜白")
	if persist_progress:
		SaveSystem.save()
	return true

func toggle_scarf(persist_progress := true) -> bool:
	if not GameManager.has_story_flag(Wrap.Fate.PRINT):
		return false
	var wear := not GameManager.has_story_flag(Wrap.Fate.SCARF)
	GameManager.set_story_flag(Wrap.Fate.SCARF,wear)
	_refresh_skin_button()
	INK.set_title(_status_label, "北岭红" if wear else "轻装")
	if persist_progress:
		SaveSystem.save()
	return true

func _refresh_skin_button() -> void:
	if _skin_button == null:
		return
	_wrap_button.visible = GameManager.has_story_flag(Wrap.Fate.PRINT)
	_wrap_button.disabled = not _wrap_button.visible
	_wrap_button.set_meta("caption","围巾  ·  %s" % ("收起" if GameManager.has_story_flag(Wrap.Fate.SCARF) else "北岭红"))
	if _wrap_button.has_focus(): _focus_choice(_wrap_button)
	var unlocked := GameManager.has_story_flag(_BLONDE_SKIN_UNLOCK_FLAG)
	_skin_button.visible = unlocked
	_skin_button.disabled = not unlocked
	if unlocked:
		var blonde_equipped := GameManager.has_story_flag(_BLONDE_SKIN_EQUIPPED_FLAG)
		_skin_button.set_meta("caption","发色  ·  %s" % ("霜白" if blonde_equipped else "晨曦"))
		if _skin_button.has_focus(): _focus_choice(_skin_button)

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if KeybindManager.panel_back(event):
		if _bench and _bench.visible:
			_bench.back()
		else:
			close_menu()
		get_viewport().set_input_as_handled()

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
	const Art := preload("res://scripts/systems/TrailHardware.gd")
	_pack_button = _choice("Backpack","背包",_keepsake(Art.REGIONS[Art.Part.PACK]),open_backpack)
	_choice("Oaths","雪誓徽记",FOLIO.icon(FOLIO.MOUNT),open_oath_menu)
	_choice("Map","山路地图",_keepsake(Rect2(1040,510,486,500)),open_area_map)
	_choice("StoryLog","手记",FOLIO.icon(FOLIO.LETTER),open_story_log)
	_skin_button = _choice("CosmeticSkin","发色",_pin(1),toggle_cosmetic_skin)
	_wrap_button = _choice("NorthScarf","围巾",Wrap.icon(),toggle_scarf)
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
	button.custom_minimum_size = Vector2(138,150)
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	INK.style_button(button)
	button.draw.connect(func():
		var c := button.size/2
		var active := button.has_focus()
		var d := 110 if active else 88
		button.draw_circle(c,62,Color("#081728bb"),true,-1,true)
		button.draw_arc(c,61,0,TAU,64,INK.GOLD if active else Color("#89adc477"),1.6,true)
		var span := icon.get_size() * (float(d) / maxf(icon.get_width(),icon.get_height()))
		button.draw_texture_rect(icon,Rect2(c-span/2,span),false)
		if id == "StoryLog" and not StoryLogManager.unread.is_empty():
			button.draw_circle(c + Vector2(42,-43), 8, Color("#2a1710"), true, -1, true)
			button.draw_circle(c + Vector2(42,-43), 5, Color("#ec8868"), true, -1, true)
	)
	button.focus_entered.connect(_focus_choice.bind(button))
	button.mouse_entered.connect(button.grab_focus)
	button.pressed.connect(action)
	_choices.add_child(button)
	return button
