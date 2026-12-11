extends CanvasLayer
class_name SnowOathMenu

const CATEGORY_COLORS := {
	"控速": Color(0.38, 0.84, 1.0, 1.0),
	"近战": Color(1.0, 0.48, 0.36, 1.0),
	"探索": Color(0.56, 1.0, 0.66, 1.0),
}

var _pending_equipped: Array[String] = []
var _selected_oath_id := ""
var _did_pause_tree := false
var _font: Font = null

var _screen: Control = null
const PINS := preload("res://assets/generated/foregrounds/oath_brooches.webp")
const INK := preload("res://scripts/ui/SummitUI.gd")
var _portrait: TextureRect
var _list_box: GridContainer = null
var _capacity_label: Label = null
var _status_label: Label = null
var _detail_name: Label = null
var _detail_category: Label = null
var _detail_description: Label = null
var _detail_source: Label = null
var _confirm_button: Button = null

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 195
	_font = SceneManager.get_ui_font()
	if _font == null:
		_font = ThemeDB.fallback_font
	_build_ui()
	visible = false
	add_to_group("snow_oath_ui")
	SnowOathManager.oath_unlocked.connect(_on_oath_unlocked)
	SnowOathManager.capacity_changed.connect(_on_capacity_changed)

func open_menu() -> bool:
	SnowOathManager.sync_progress_unlocks(false)
	_pending_equipped = SnowOathManager.equipped_oaths.duplicate()
	_selected_oath_id = _find_initial_selection()
	_rebuild_oath_list()
	_refresh_capacity()
	_refresh_detail()
	visible = true
	if not get_tree().paused:
		get_tree().paused = true
		_did_pause_tree = true
	else:
		_did_pause_tree = false
	_focus_selected_row()
	return true

func close_menu() -> void:
	if not visible:
		return
	visible = false
	_pending_equipped = SnowOathManager.equipped_oaths.duplicate()
	if _did_pause_tree:
		get_tree().paused = false
		_did_pause_tree = false

func is_open() -> bool:
	return visible

func get_pending_loadout() -> Array[String]:
	return _pending_equipped.duplicate()

func get_pending_cost() -> int:
	return SnowOathManager.get_used_capacity(_pending_equipped)

func toggle_pending_oath(oath_id: String, equipped: bool) -> bool:
	if not SnowOathManager.is_unlocked(oath_id):
		return false
	if equipped and oath_id not in _pending_equipped:
		_pending_equipped.append(oath_id)
	elif not equipped:
		_pending_equipped.erase(oath_id)
	_selected_oath_id = oath_id
	_refresh_capacity()
	_refresh_detail()
	return true

func confirm_loadout(persist_progress: bool = true) -> bool:
	if get_pending_cost() > SnowOathManager.get_capacity():
		return false
	if not SnowOathManager.set_loadout(_pending_equipped):
		return false
	if persist_progress:
		SaveSystem.save()
	close_menu()
	return true

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel"):
		close_menu()
		get_viewport().set_input_as_handled()

func _build_ui() -> void:
	_screen = Control.new()
	_screen.name = "Screen"
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_screen)
	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color(0.018, 0.032, 0.052, 0.985)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_screen.add_child(background)

	var title := Label.new()
	title.name = "Title"
	title.text = "雪誓徽记"
	title.position = Vector2(52, 28)
	title.size = Vector2(360, 44)
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.90, 0.97, 1.0, 1.0))
	INK.heading(title,42)
	_screen.add_child(title)
	_capacity_label = Label.new()
	_capacity_label.name = "Capacity"
	_capacity_label.position = Vector2(54, 86)
	_capacity_label.size = Vector2(450, 32)
	_capacity_label.add_theme_font_override("font", _font)
	_capacity_label.add_theme_font_size_override("font_size", 17)
	_screen.add_child(_capacity_label)

	var close_button := Button.new()
	close_button.name = "Close"
	close_button.text = "×"
	close_button.tooltip_text = "关闭徽记装配"
	close_button.anchor_left = 1.0
	close_button.anchor_right = 1.0
	close_button.offset_left = -66.0
	close_button.offset_top = 18.0
	close_button.offset_right = -24.0
	close_button.offset_bottom = 60.0
	close_button.add_theme_font_override("font", _font)
	close_button.add_theme_font_size_override("font_size", 24)
	close_button.pressed.connect(close_menu)
	_screen.add_child(close_button)

	var list_scroll := ScrollContainer.new()
	list_scroll.name = "OathList"
	list_scroll.anchor_right = 0.58
	list_scroll.anchor_bottom = 1.0
	list_scroll.offset_left = 48.0
	list_scroll.offset_top = 143.0
	list_scroll.offset_right = -22.0
	list_scroll.offset_bottom = -92.0
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_screen.add_child(list_scroll)
	_list_box = GridContainer.new()
	_list_box.columns = 3
	_list_box.add_theme_constant_override("h_separation",8)
	_list_box.add_theme_constant_override("v_separation",8)
	_list_box.name = "Rows"
	_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_box.add_theme_constant_override("separation", 6)
	list_scroll.add_child(_list_box)

	var divider := ColorRect.new()
	divider.name = "Divider"
	divider.color = Color(0.34, 0.62, 0.74, 0.44)
	divider.anchor_left = 0.58
	divider.anchor_right = 0.58
	divider.anchor_bottom = 1.0
	divider.offset_top = 112.0
	divider.offset_right = 1.0
	divider.offset_bottom = -92.0
	_screen.add_child(divider)

	var detail_box := VBoxContainer.new()
	detail_box.name = "Detail"
	detail_box.anchor_left = 0.58
	detail_box.anchor_right = 1.0
	detail_box.anchor_bottom = 1.0
	detail_box.offset_left = 28.0
	detail_box.offset_top = 120.0
	detail_box.offset_right = -30.0
	detail_box.offset_bottom = -98.0
	detail_box.add_theme_constant_override("separation", 18)
	_screen.add_child(detail_box)
	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(120,140)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	detail_box.add_child(_portrait)
	_detail_name = _make_detail_label(detail_box, "Name", 27, Color(0.92, 0.98, 1.0, 1.0))
	_detail_category = _make_detail_label(detail_box, "Category", 16, Color(0.66, 0.88, 0.96, 1.0))
	_detail_description = _make_detail_label(detail_box, "Description", 18, Color(0.82, 0.92, 0.96, 1.0))
	_detail_source = _make_detail_label(detail_box, "Source", 15, Color(0.66, 0.78, 0.84, 1.0))

	_status_label = Label.new()
	_status_label.name = "Status"
	_status_label.anchor_top = 1.0
	_status_label.anchor_bottom = 1.0
	_status_label.offset_left = 30.0
	_status_label.offset_top = -76.0
	_status_label.offset_right = 600.0
	_status_label.offset_bottom = -30.0
	_status_label.add_theme_font_override("font", _font)
	_status_label.add_theme_font_size_override("font_size", 15)
	_screen.add_child(_status_label)
	_confirm_button = Button.new()
	_confirm_button.name = "Confirm"
	_confirm_button.text = "确认装配"
	_confirm_button.anchor_left = 1.0
	_confirm_button.anchor_top = 1.0
	_confirm_button.anchor_right = 1.0
	_confirm_button.anchor_bottom = 1.0
	_confirm_button.offset_left = -330.0
	_confirm_button.offset_top = -76.0
	_confirm_button.offset_right = -174.0
	_confirm_button.offset_bottom = -30.0
	_confirm_button.add_theme_font_override("font", _font)
	_confirm_button.add_theme_font_size_override("font_size", 16)
	_confirm_button.pressed.connect(func(): confirm_loadout())
	_screen.add_child(_confirm_button)
	var cancel_button := Button.new()
	cancel_button.name = "Cancel"
	cancel_button.text = "取消"
	cancel_button.anchor_left = 1.0
	cancel_button.anchor_top = 1.0
	cancel_button.anchor_right = 1.0
	cancel_button.anchor_bottom = 1.0
	cancel_button.offset_left = -160.0
	cancel_button.offset_top = -76.0
	cancel_button.offset_right = -30.0
	cancel_button.offset_bottom = -30.0
	cancel_button.add_theme_font_override("font", _font)
	cancel_button.add_theme_font_size_override("font_size", 16)
	cancel_button.pressed.connect(close_menu)
	_screen.add_child(cancel_button)
	INK.style_button(cancel_button)
	INK.style_button(_confirm_button)

func _make_detail_label(parent: VBoxContainer, node_name: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.name = node_name
	label.custom_minimum_size = Vector2(340, 40)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _pin(oath_id: String) -> AtlasTexture:
	var idx := SnowOathManager.OATH_ORDER.find(oath_id)
	var icon := AtlasTexture.new()
	icon.atlas = PINS
	icon.region = Rect2((idx%3)*192,(idx/3)*192,192,192)
	return icon

func _rebuild_oath_list() -> void:
	for child in _list_box.get_children():
		_list_box.remove_child(child)
		child.queue_free()
	for oath_id in SnowOathManager.OATH_ORDER:
		var tile := Button.new()
		tile.name = oath_id
		tile.flat = true
		var blank := StyleBoxEmpty.new()
		for state in ["normal","hover","pressed","focus"]: tile.add_theme_stylebox_override(state,blank)
		tile.custom_minimum_size = Vector2(92,110)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.tooltip_text = SnowOathManager.get_definition(oath_id).name
		tile.draw.connect(_draw_pin.bind(tile,oath_id,_pin(oath_id)))
		tile.focus_entered.connect(_select_oath.bind(oath_id))
		tile.mouse_entered.connect(tile.grab_focus)
		tile.pressed.connect(func():
			toggle_pending_oath(oath_id,not oath_id in _pending_equipped)
			tile.queue_redraw()
		)
		_list_box.add_child(tile)

func _draw_pin(tile: Button, id: String, icon: Texture2D) -> void:
	var center := tile.size*0.5
	var equipped := id in _pending_equipped
	var unlocked := SnowOathManager.is_unlocked(id)
	var tint := Color.WHITE if unlocked else Color("#51595c")
	var radius := minf(48,minf(center.x,center.y)-5)
	if tile.has_focus() or equipped:
		tile.draw_arc(center,radius,0,TAU,64,INK.GOLD if equipped else Color("#929c9f"),2,true)
	var side := Vector2.ONE*(radius*1.58)
	tile.draw_texture_rect(icon,Rect2(center-side/2,side),false,tint)
	if equipped: tile.draw_circle(center+Vector2.DOWN*radius,4,INK.GOLD,true,-1,true)

func _refresh_capacity() -> void:
	var used := get_pending_cost()
	var capacity := SnowOathManager.get_capacity()
	var remaining := capacity - used
	_capacity_label.text = "誓位   %d / %d" % [used, capacity]
	if remaining < 0:
		_capacity_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.34, 1.0))
		_status_label.text = "超出 %d 誓位" % -remaining
		_status_label.add_theme_color_override("font_color", Color(1.0, 0.48, 0.38, 1.0))
		_confirm_button.disabled = true
	else:
		_capacity_label.add_theme_color_override("font_color", Color(0.72, 0.94, 1.0, 1.0))
		_status_label.text = "尚未装配" if _pending_equipped != SnowOathManager.equipped_oaths else ""
		_status_label.add_theme_color_override("font_color", Color(0.66, 0.86, 0.94, 1.0))
		_confirm_button.disabled = false

func _refresh_detail() -> void:
	var definition := SnowOathManager.get_definition(_selected_oath_id)
	if definition.is_empty():
		_detail_name.text = ""
		_detail_category.text = ""
		_detail_description.text = ""
		_detail_source.text = ""
		return
	var unlocked := SnowOathManager.is_unlocked(_selected_oath_id)
	_portrait.texture = _pin(_selected_oath_id)
	_portrait.modulate = Color.WHITE if unlocked else Color("#737d80")
	_detail_name.text = String(definition["name"])
	_detail_category.text = "%s · %d点 · %s" % [
		String(definition["category"]),
		int(definition["cost"]),
		"已获得" if unlocked else "未获得",
	]
	_detail_category.add_theme_color_override(
		"font_color",
		CATEGORY_COLORS.get(String(definition["category"]), Color.WHITE)
	)
	_detail_description.text = String(definition["description"])
	_detail_source.text = "" if unlocked else String(definition["source"])

func _find_initial_selection() -> String:
	if not _pending_equipped.is_empty():
		return _pending_equipped[0]
	for oath_id in SnowOathManager.OATH_ORDER:
		if SnowOathManager.is_unlocked(oath_id):
			return oath_id
	return SnowOathManager.OATH_ORDER[0]

func _focus_selected_row() -> void:
	var tile := _list_box.get_node_or_null(_selected_oath_id) as Button
	if tile != null: tile.grab_focus()

func _select_oath(oath_id: String) -> void:
	_selected_oath_id = oath_id
	_refresh_detail()

func _on_oath_toggled(enabled: bool, oath_id: String) -> void:
	toggle_pending_oath(oath_id, enabled)

func _on_oath_unlocked(_oath_id: String) -> void:
	if visible:
		_rebuild_oath_list()
		_refresh_capacity()

func _on_capacity_changed(_capacity: int) -> void:
	if visible:
		_refresh_capacity()
