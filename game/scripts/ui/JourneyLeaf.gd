extends Control

const Book := preload("res://scripts/ui/RidgeLedger.gd")
const INK := preload("res://scripts/ui/SummitUI.gd")
const Journey := preload("res://scripts/systems/MountainJourney.gd")
const Spread := preload("res://scripts/ui/KeepsakeSpread.gd")
var keepsakes: Spread
var objects: Button
var page: Control
var vista: TextureRect
var area: Label
var room: Label
var route: Label
var last: Label
var hp: Label
var rank: Label
var xp: Label
var purse: Label
var kit: Label
var leave: Button
var notes: Button
var loadout: Control
var life := 1.0
var experience := 0.0

func _ready() -> void:
	page = Control.new()
	page.name = "Page"
	add_child(page)
	Book.bind(self,page)
	area = Book.label(page,"",Rect2(114,58,460,45),23,INK.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	vista = Book.image(page,null,Rect2(80,104,519,227))
	vista.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var wash := ShaderMaterial.new()
	wash.shader = preload("res://scripts/effects/AlbumWash.gdshader")
	vista.material = wash
	room = Book.title(page,"",Rect2(85,332,508,65),43)
	room.name = "Room"
	Book.band(page,412,160,520)
	route = Book.paragraph(page,Rect2(109,427,461,91),24,INK.IVORY,2)
	route.name = "Route"
	route.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	last = Book.paragraph(page,Rect2(109,514,461,74),20,Book.TEAL,2)
	last.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	Book.title(page,"山行手记",Rect2(695,50,485,72),44)
	Book.image(page,Book.emblem(Book.HEART),Rect2(722,139,40,40))
	hp = Book.label(page,"",Rect2(774,133,386,42),23,INK.IVORY)
	Book.image(page,Book.emblem(Book.STAR),Rect2(722,201,39,39))
	rank = Book.label(page,"",Rect2(774,198,149,37),21,INK.IVORY)
	xp = Book.label(page,"",Rect2(908,198,251,37),19,Book.TEAL,HORIZONTAL_ALIGNMENT_RIGHT)
	page.draw.connect(_gauges)
	Book.image(page,Book.emblem(Book.COIN),Rect2(725,270,33,33))
	purse = Book.label(page,"",Rect2(774,268,378,38),21,INK.GOLD)
	purse.name = "Stats"
	Book.band(page,325,716,1163)
	loadout = Control.new()
	loadout.mouse_filter = MOUSE_FILTER_IGNORE
	page.add_child(loadout)
	kit = Book.paragraph(page,Rect2(693,462,493,97),19,Book.TEAL,3)
	kit.name = "Kit"
	kit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	notes = Book.button(page,"翻阅",Rect2(757,575,154,54),_open_notes)
	notes.name = "Letters"
	objects = Book.button(page,"拾遗",Rect2(871,575,138,54),_open_objects)
	objects.name = "Finds"
	leave = Book.button(page,"合上",Rect2(972,575,154,54),func(): get_parent()._show_journal(false))
	leave.name = "Back"

func _open_objects() -> void:
	var found := Spread.Finds.collected()
	if found.is_empty():
		return
	if not keepsakes:
		keepsakes = Spread.new()
		add_child(keepsakes)
		keepsakes.closed.connect(_return_to_index)
	page.hide()
	keepsakes.open(found)

func _return_to_index() -> void:
	keepsakes.hide()
	page.show()
	objects.grab_focus()

func _open_notes() -> void:
	var reader := get_tree().get_first_node_in_group("story_log_ui")
	if reader == null or reader.is_open(): return
	hide()
	reader.closed.connect(func():
		show()
		notes.grab_focus()
	,CONNECT_ONE_SHOT)
	reader.open_log()

func _gauges() -> void:
	Book.gauge(page,Rect2(776,178,380,5),life,Color("#cf695a"))
	Book.gauge(page,Rect2(776,241,380,5),experience,Color("#73b5c9"))

func refresh(objective: String) -> void:
	if keepsakes:
		keepsakes.hide()
	page.show()
	objects.visible = not Spread.Finds.collected().is_empty()
	notes.position.x = 708 if objects.visible else 757
	leave.position.x = 1017 if objects.visible else 972
	var scene := get_tree().current_scene
	var here := Journey.area(scene)
	vista.texture = Journey.view(scene)
	area.text = GameManager.AREA_NAMES.get(here, "雪山")
	INK.set_title(room, GameManager.current_room_name if not GameManager.current_room_name.is_empty() else area.text)
	if room.text == area.text: area.text = "山脚" if here=="IntroCabin" else "雪山"
	room.add_theme_font_size_override("font_size",36 if room.text.length()>10 else 43)
	route.text = objective
	last.text = NotificationManager.last_entry.get_slice("：",0).get_slice("\n",0)
	last.visible = not last.text.is_empty()
	if last.visible:
		# A blocked pickup leaves just its physical detail in the open journal.
		var recent := "最近  ·  " + last.text
		for seal: Array in Spread.Finds.Relics.SEALS.values():
			if last.text == seal[1]:
				recent = seal[2]
				break
		last.text = recent
	hp.text = "生命      %d / %d" % [GameManager.player_hp, GameManager.player_max_hp]
	rank.text = "等级      %d" % GameManager.player_level
	var needed := GameManager.exp_needed_for_next_level()
	xp.text = "经验   %d" % GameManager.player_exp + (" / %d" % needed if needed else "")
	purse.text = "金币      %d" % GameManager.gold
	life = float(GameManager.player_hp)/maxi(1,GameManager.player_max_hp)
	var start := GameManager.EXP_TABLE[clampi(GameManager.player_level-1,0,GameManager.EXP_TABLE.size()-1)]
	experience = float(GameManager.player_exp-start)/maxi(1,needed-start) if needed>start else 1.0
	page.queue_redraw()
	_draw_kit()
	leave.grab_focus()

func _draw_kit() -> void:
	for old in loadout.get_children(): old.free()
	var gear := [EquipmentManager.Slot.SNOWBOARD, EquipmentManager.Slot.HELMET, EquipmentManager.Slot.GOGGLES, EquipmentManager.Slot.SUIT]
	var titles := ["双板","头盔","雪镜","雪服"]
	for i in gear.size():
		var own := i == 0 or EquipmentManager.has_equipment(gear[i])
		var icon := Book.image(loadout,EquipmentManager.gear_icon(gear[i]),Rect2(723+116*i,332,83,76))
		if not own: icon.modulate = Color(0.55,0.68,0.71,0.42)
		var level := int(EquipmentManager.equipment_level[gear[i]])
		var caption: String = titles[i] + ("  II" if level > 1 else "")
		Book.label(loadout,caption,Rect2(714+116*i,406,102,32),18,INK.IVORY if own else Book.SOFT,HORIZONTAL_ALIGNMENT_CENTER)
	var skills := PackedStringArray()
	for skill in SkillManager.Skill.values():
		if SkillManager.has_skill(skill):
			skills.append(NotificationManager.get_skill_description(skill).name)
	var relics := PackedStringArray()
	if GameManager.has_story_flag(GameManager.GUIDE_COMPASS): relics.append("领滑罗盘")
	if GameManager.has_story_flag(GameManager.HOME_COMPASS): relics.append("归途罗盘")
	var lines := PackedStringArray()
	if not skills.is_empty(): lines.append("  ·  ".join(skills))
	if not relics.is_empty(): lines.append("  ·  ".join(relics))
	kit.text = "\n".join(lines)
	kit.visible = not lines.is_empty()
	kit.position.y = 486 if not SnowOathManager.equipped_oaths.is_empty() else 450
	var pins := SnowOathManager.equipped_oaths
	for i in pins.size():
		var x := 938 - 30*pins.size() + i*60
		var badge := Book.image(loadout,Book.pin(pins[i]),Rect2(x,439,58,58))
		badge.tooltip_text = SnowOathManager.get_definition(pins[i]).name
		badge.mouse_filter = MOUSE_FILTER_PASS
