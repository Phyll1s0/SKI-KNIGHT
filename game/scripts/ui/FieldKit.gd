extends CanvasLayer

# Field pages are a snapshot. Only the camp can change a loadout.
const INK := preload("res://scripts/ui/SummitUI.gd")
const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
var gear := false
var heading: Label
var strip: HBoxContainer
var caption: Label
var detail: Label
var summary: Label
var built := false

func _ready() -> void:
	name = "FieldKit"
	layer = 186
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("field_kit") and not (visible and event.is_action_pressed("ui_down")):
		if visible:
			_close()
		else:
			var rider = get_tree().get_first_node_in_group("player")
			if not rider or rider._is_dead or InteractionFocus._blocked():
				return
			get_tree().paused = true
			if not built: _build()
			show()
			_show_page(false)
	elif not visible:
		return
	elif KeybindManager.panel_back(event):
		_close()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right") or event.is_action_pressed("move_left") or event.is_action_pressed("move_right"):
		_show_page(not gear)
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		var current := get_viewport().gui_get_focus_owner()
		var idx := current.get_index() if current and current.get_parent() == strip else 0
		var step := 1 if event.is_action_pressed("ui_down") else -1
		strip.get_child(posmod(idx+step,strip.get_child_count())).grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()

func _close() -> void:
	hide()
	get_tree().paused = false

func _build() -> void:
	built = true
	heading = Label.new()
	strip = HBoxContainer.new()
	caption = Label.new()
	detail = Label.new()
	summary = Label.new()
	var veil := ColorRect.new()
	veil.color = Color("#061220e5")
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var body := VBoxContainer.new()
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation",22)
	veil.add_child(body)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(tabs)
	for side in [-1,1]:
		var arrow := Button.new()
		arrow.text = "〈" if side < 0 else "〉"
		arrow.custom_minimum_size = Vector2(90,82)
		arrow.add_theme_font_size_override("font_size",34)
		INK.style_button(arrow)
		arrow.pressed.connect(func(): _show_page(not gear))
		tabs.add_child(arrow)
		if side < 0:
			heading.custom_minimum_size.x = 315
			heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			INK.heading(heading,52)
			tabs.add_child(heading)
	strip.alignment = BoxContainer.ALIGNMENT_CENTER
	strip.add_theme_constant_override("separation",16)
	body.add_child(strip)
	for label: Label in [caption,detail,summary]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font",SceneManager.get_ui_font())
		label.add_theme_font_size_override("font_size",22)
		body.add_child(label)
	INK.heading(caption,36)
	summary.add_theme_color_override("font_color",INK.GOLD)
	var leave := Button.new()
	leave.custom_minimum_size = Vector2(150,55)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.text = "返回"
	INK.style_button(leave)
	leave.pressed.connect(_close)
	body.add_child(leave)

func _show_page(equipment: bool) -> void:
	gear = equipment
	for old in strip.get_children():
		strip.remove_child(old)
		old.queue_free()
	if gear:
		INK.set_title(heading, "雪具")
		summary.text = "Lv. %d     ·     生命  %d / %d     ·     基础攻击  %d" % [GameManager.player_level, GameManager.player_hp, GameManager.player_max_hp, GameManager.player_attack]
		var next := GameManager.exp_needed_for_next_level()
		if next > 0:
			summary.text += "     ·     经验  %d / %d" % [GameManager.player_exp,next]
		for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
			var active := EquipmentManager.refit_equipped(slot)
			var recipe: Dictionary = EquipmentManager.REFITS[slot]
			var perk := "%s +%d%s" % [recipe.stat,EquipmentManager.refit_bonus(slot),"" if slot==EquipmentManager.Slot.SUIT else "%"]
			if slot == EquipmentManager.Slot.SNOWBOARD:
				perk = "疾滑雪板" if EquipmentManager.has_equipment(slot) else "初行雪板"
				if EquipmentManager.refit_bonus(slot) > 0:
					perk += "    ·    转向 +%d%%" % EquipmentManager.refit_bonus(slot)
			elif slot == EquipmentManager.Slot.GOGGLES:
				perk = "攻击距离 +%d%%    ·    伤害 +%d%%" % [roundi(100*EquipmentManager.attack_range_bonus()),roundi(100*EquipmentManager.attack_damage_bonus())]
			elif slot == EquipmentManager.Slot.SUIT:
				perk = "防寒" if EquipmentManager.refit_bonus(slot)==0 else "防寒    ·    " + perk
			elif slot == EquipmentManager.Slot.HELMET:
				perk = "碰撞减伤 %d%%    ·    击退减免 %d%%" % [roundi(100*EquipmentManager.collision_damage_reduction()),roundi(100*(1-EquipmentManager.knockback_received_multiplier()))]
			if slot == EquipmentManager.Slot.SNOWBOARD and GameManager.has_story_flag("cirque_cloud_spurs"):
				perk += "    ·    逆风齿蜡  上坡 +24%"
			if EquipmentManager.fitted(slot) and slot == EquipmentManager.Slot.SNOWBOARD:
				perk += "    ·    " + EquipmentManager.FITTINGS[slot].effect
			_tile(EquipmentManager.gear_icon(slot),EquipmentManager.EQUIPMENT_ICON_PATHS[slot].label,perk if active else "未装备",active)
	else:
		INK.set_title(heading, "雪誓徽记")
		summary.text = "誓位    %d  /  %d" % [SnowOathManager.get_used_capacity(),SnowOathManager.get_capacity()]
		for id in SnowOathManager.equipped_oaths:
			var item := SnowOathManager.get_definition(id)
			_tile(FOLIO.pin(id), item.name, item.description, true, item.cost, item.category)
		for i in SnowOathManager.get_remaining_capacity():
			_tile(null,"未镶嵌","休息时可调整雪誓",false)
	strip.get_child(0).grab_focus()

func _tile(icon: Texture2D, title: String, description: String, active: bool,
		points := 0, category := "") -> void:
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(164,178)
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	INK.style_button(tile)
	tile.focus_entered.connect(func():
		INK.set_title(caption, title)
		detail.text = description
		if points > 0:
			summary.text = "%s   ·   占 %d 格      誓位   %d / %d" % [category, points, SnowOathManager.get_used_capacity(), SnowOathManager.get_capacity()]
		elif not gear:
			summary.text = "誓位    %d  /  %d" % [SnowOathManager.get_used_capacity(), SnowOathManager.get_capacity()]
	)
	tile.draw.connect(func():
		var c := tile.size/2
		if points > 0:
			tile.draw_texture_rect(FOLIO.icon(FOLIO.MOUNT),Rect2(c-Vector2(74,74),Vector2(148,148)),false)
			tile.draw_texture_rect(icon,Rect2(c-Vector2(43,43),Vector2(86,86)),false)
			for i in points:
				FOLIO.lozenge(tile, c + Vector2((i - 0.5*(points-1))*16,80), 5.0, INK.GOLD)
			return
		tile.draw_circle(c,65,Color("#101e2e"),true,-1,true)
		tile.draw_arc(c,66,0,TAU,64,INK.GOLD if tile.has_focus() else Color("#6592a799"),1.6,true)
		if icon:
			tile.draw_texture_rect(icon,Rect2(c-Vector2(61,61),Vector2(122,122)),false,Color.WHITE if active else Color("#77849599"))
	)
	strip.add_child(tile)
