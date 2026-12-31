extends CanvasLayer

# Field pages are read-only.
const INK := preload("res://scripts/ui/SummitUI.gd")
const FOLIO := preload("res://scripts/ui/FieldFolio.gd")
const Details := preload("res://scripts/ui/GearDetails.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
var details: Details
enum Page { OATHS, GEAR, MOVES }
const Skill := SkillManager.Skill
const MOVES := {
	Skill.PARALLEL_SKIING: ["ski", 22],
	Skill.ICE_BLADE: ["attack", 13],
	Skill.BACK_FLIP: ["jump_again", 6],
	Skill.CARVING: ["brake", 5],
}
var page := Page.GEAR
var pages: Array[Page] = []
var arrows: Array[Button] = []
var heading: Label
var strip: HBoxContainer
var leave: Button
var _selected := 0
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
	if not KeybindManager.fresh_press(event) or (details and details.visible):
		return
	if visible and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT: return
	var step := KeybindManager.page_step(event)
	if visible and step != 0:
		_turn(step)
	elif event.is_action_pressed("field_kit") and not (visible and KeybindManager.navigates(event)):
		if visible:
			_close()
		else:
			var rider = get_tree().get_first_node_in_group("player")
			if not rider or rider._is_dead or InteractionFocus._blocked():
				return
			get_tree().paused = true
			if not built: _build()
			show()
			pages.clear()
			if not SnowOathManager.equipped_oaths.is_empty():
				pages.append(Page.OATHS)
			pages.append(Page.GEAR)
			if MOVES.keys().any(SkillManager.has_skill):
				pages.append(Page.MOVES)
			for arrow in arrows:
				arrow.visible = pages.size() > 1
			_show_page(pages[0])
	elif not visible:
		return
	elif KeybindManager.panel_back(event):
		_close()
	elif event.is_action_pressed("ui_down"):
		leave.grab_focus()
	elif event.is_action_pressed("ui_up"):
		strip.get_child(_selected).grab_focus()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("move_left"):
		strip.get_child(posmod(_selected-1,strip.get_child_count())).grab_focus()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("move_right"):
		strip.get_child(posmod(_selected+1,strip.get_child_count())).grab_focus()
	else:
		return
	get_viewport().set_input_as_handled()

func _turn(step: int) -> void:
	if pages.size() > 1:
		_show_page(pages[posmod(pages.find(page) + step, pages.size())])

func _close() -> void:
	get_viewport().gui_release_focus()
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
		arrows.append(arrow)
		arrow.pressed.connect(_turn.bind(side))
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
	leave = Button.new()
	leave.custom_minimum_size = Vector2(150,55)
	leave.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	leave.text = "返回"
	INK.style_button(leave)
	leave.pressed.connect(_close)
	body.add_child(leave)
	details = Details.new()
	add_child(details)
	details.closed.connect(func(slot: int): strip.get_child(EquipmentManager.worn_slots().find(slot)).grab_focus())

func _show_page(which: Page) -> void:
	page = which
	detail.visible = true
	summary.visible = page != Page.MOVES
	for old in strip.get_children():
		strip.remove_child(old)
		old.queue_free()
	if page == Page.MOVES:
		INK.set_title(heading, "招式")
		for skill: SkillManager.Skill in MOVES:
			if SkillManager.has_skill(skill):
				_move_tile(skill)
	elif page == Page.GEAR:
		INK.set_title(heading, "雪具")
		summary.text = "等级 %d     ·     生命  %d / %d     ·     挥剑伤害  %d" % [GameManager.player_level, GameManager.player_hp, GameManager.player_max_hp, EquipmentManager.standing_cut()]
		var next := GameManager.exp_needed_for_next_level()
		if next > 0:
			summary.text += "     ·     经验  %d / %d" % [GameManager.player_exp,next]
		for slot: EquipmentManager.Slot in EquipmentManager.worn_slots():
			var effect := ""
			if slot == EquipmentManager.Slot.SNOWBOARD:
				if TrailOptions.values.input_hints:
					effect = "雪势过金线，刹车可蓄势"
				if EquipmentManager.refit_rank(slot):
					effect = "雪势一档 / 二档剑伤  " + EquipmentManager.board_cut_text()
			elif slot == EquipmentManager.Slot.SWORD and EquipmentManager.refit_rank(slot):
				effect = "锻造加成  " + EquipmentManager.refit_effect(slot)
			var gift: Dictionary = Gifts.BY_SLOT[slot]
			# Use the existing caption. Never hide a smith's stat when hints are off.
			if effect.is_empty() or (TrailOptions.values.input_hints and Gifts.earned(gift)):
				effect = Gifts.hint(gift)
			_tile(EquipmentManager.gear_icon(slot), EquipmentManager.gear_name(slot), effect)
			var button := strip.get_child(-1) as Button
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.pressed.connect(details.open.bind(slot))
	else:
		INK.set_title(heading, "雪誓徽记")
		summary.text = "誓位    %d  /  %d" % [SnowOathManager.get_used_capacity(),SnowOathManager.get_capacity()]
		for id in SnowOathManager.equipped_oaths:
			var item := SnowOathManager.get_definition(id)
			_tile(FOLIO.pin(id), item.name, item.description, item.cost, item.category)
	strip.get_child(0).grab_focus()

# The preview borrows the current skin and animation library, never the
# live sprite or its attack events. Each pose includes the actual pair of skis.
func _move_tile(skill: SkillManager.Skill) -> void:
	var move := NotificationManager.get_skill_description(skill)
	_tile(null, move.name, move.desc)
	var tile := strip.get_child(-1) as Button
	var rider = get_tree().get_first_node_in_group("player")
	var pose := Sprite2D.new()
	pose.name = "Sprite2D"
	pose.texture = rider.sprite.texture
	pose.hframes = rider.sprite.hframes
	pose.vframes = rider.sprite.vframes
	pose.position = Vector2(82, 82)
	pose.scale = Vector2.ONE * 0.54
	var rest: int = MOVES[skill][1]
	pose.frame = rest
	tile.add_child(pose)
	var skis := preload("res://scripts/player/TwinSkis.gd").new()
	pose.add_child(skis)
	skis.pitch = -0.18 if skill == Skill.BACK_FLIP else 0.0
	skis.bank = 0.12 if skill == Skill.CARVING else 0.0
	var player := AnimationPlayer.new()
	tile.add_child(player)
	player.add_animation_library("", rider.anim.get_animation_library(""))
	player.speed_scale = 0.43
	var demonstrate := func():
		player.stop()
		player.play(MOVES[skill][0])
	tile.pressed.connect(demonstrate)
	tile.focus_entered.connect(demonstrate)
	tile.focus_exited.connect(func():
		player.stop()
		pose.frame = rest
	)

func _tile(icon: Texture2D, title: String, description: String,
		points := 0, category := "") -> void:
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(164,178)
	if points > 0:
		var count := SnowOathManager.equipped_oaths.size()
		var gaps := strip.get_theme_constant("separation") * (count - 1)
		tile.custom_minimum_size.x = minf(164, floorf((1120.0 - gaps) / count))
	tile.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	INK.style_button(tile)
	tile.mouse_entered.connect(tile.grab_focus)
	tile.focus_entered.connect(func():
		_selected = tile.get_index()
		INK.set_title(caption, title)
		detail.text = description
		if points > 0:
			summary.text = "%s   ·   占 %d 格      誓位   %d / %d   ·   营火旁装配" % [category, points, SnowOathManager.get_used_capacity(), SnowOathManager.get_capacity()]
	)
	tile.draw.connect(func():
		var c := tile.size/2
		if points > 0:
			var mount := Vector2.ONE * minf(148, tile.size.x - 16)
			var pin := mount * 0.58
			tile.draw_texture_rect(FOLIO.icon(FOLIO.MOUNT),Rect2(c-mount/2,mount),false)
			tile.draw_texture_rect(icon,Rect2(c-pin/2,pin),false)
			for i in points:
				FOLIO.lozenge(tile, c + Vector2((i - 0.5*(points-1))*16,mount.y/2+6), 5.0, INK.GOLD)
			return
		tile.draw_circle(c,65,Color("#101e2e"),true,-1,true)
		tile.draw_arc(c,66,0,TAU,64,INK.GOLD if tile.has_focus() else Color("#6592a799"),1.6,true)
		if icon:
			tile.draw_texture_rect(icon,Rect2(c-Vector2(61,61),Vector2(122,122)),false)
	)
	strip.add_child(tile)
