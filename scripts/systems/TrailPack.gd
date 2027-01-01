extends RefCounted

# Finds are a history. This is a view of the same save after installations,
# purchases and refits, so loading an older slot cannot duplicate any stock.
const Finds := preload("res://scripts/systems/TrailFinds.gd")
const Relics := Finds.Relics
const Reward := preload("res://scripts/systems/BossRewardPickup.gd")
const Marks := preload("res://scripts/systems/HiddenCache.gd")
const Relay := preload("res://scripts/patrol/MailRelay.gd")
const Slot := EquipmentManager.Slot
const Stock := preload("res://scripts/systems/WorkshopStock.gd")
const INSTALLED := {
	"viaduct_last_mailbag": "viaduct_mail_delivered",
	"post_sled_runner": "post_sled_away",
	"post_winch_gear": "post_winch_live",
	"rime_gauge": "rime_inlet",
	Relics.CLASP_FLAG: Relics.MATCH_FLAG,
	Relics.MATCH_FLAG: "cirque_burner_lit",
	Relics.PIN_FLAG: "haul_brake_released",
	"abbey_vane": "wind_pivot_free",
	"abbey_prism": "prism_throws",
	"chime_tongue": Relics.GAUGES.chime_tongue.drive,
	"moon_vernier": Relics.GAUGES.moon_vernier.drive,
}
# The two survey plates fly straight into the arch, never into the bag.
const KEEPSAKES := [
	"hidden_cache_entry_observatory", "viaduct_last_mailbag", "back_mountain_mail",
	"glacier_high_route_patrol_cache", "cirque_blue_core", "back_mountain_thaw",
	"highland_survey_fieldbook", "highland_wind_trace", "back_mountain_sail",
	GameManager.GUIDE_COMPASS, "hidden_cache_chain_memory",
	"underice_inspection_box", "foundry_third_impression", "foundry_return_chime",
	"back_mountain_echo", "back_mountain_crown", GameManager.HOME_COMPASS,
]
const PART_ART := {
	Slot.SWORD: "frost_iron",
	Slot.SNOWBOARD: "hidden_cache_entry_valley_upper",
	Slot.HELMET: "hidden_cache_glacier_lock",
	Slot.GOGGLES: "hidden_cache_glacier_archive",
	Slot.SUIT: "well_vane_part",
}
const PART_TEXT := {
	Slot.SWORD: "敲去旧齿轮上的冰，断口泛着一层蓝光。\n匠人用它重锻巡山剑。",
	Slot.SNOWBOARD: "蜡面留着两道弧，跟板刃一样弯。",
	Slot.HELMET: "帽沿里衬的软绒。按下去，慢慢又鼓了起来。",
	Slot.GOGGLES: "磨得很薄，隔着它能看清雪花的尖角。",
	Slot.SUIT: "银线织得很密，却能卷进袖口。",
}

static func contents() -> Dictionary:
	var stacks := {}
	for id: String in Stock.PARTS:
		var piece: Array = Stock.PARTS[id]
		if GameManager.has_story_flag(id) and not GameManager.has_story_flag(piece[1]):
			stacks[id] = _item(piece[0], id, Stock.description(id))
	var mail := Relay.carried()
	if mail > 0:
		stacks.post_relay = _item("雪松邮袋", "", "袋口别着半张药签。\n封蜡上的小号角，和红橇上的一模一样。", mail)
	for slot: EquipmentManager.Slot in EquipmentManager.REFITS:
		var amount := EquipmentManager.parts_available(slot)
		if amount > 0:
			var recipe: Dictionary = EquipmentManager.REFITS[slot]
			stacks[recipe.id] = _item(recipe.part, PART_ART[slot], PART_TEXT[slot], amount)
	var iron := EquipmentManager.parts_available(Slot.SWORD)
	if iron > 0:
		stacks.frost_iron = _item(EquipmentManager.STEEL, PART_ART[Slot.SWORD], PART_TEXT[Slot.SWORD], iron)
	if Reward.has_part(Slot.SUIT):
		stacks.pattern = _item(NotificationManager.PATTERN, "", "袖口折了两道，里面还留着师父的针脚。", 1)
	if Reward.has_part(Slot.GOGGLES):
		stacks.lens_piece = _item(NotificationManager.LENS, "", "边上细细一圈霜，迎光就透亮了。", 1)
	for id: String in Relics.GOODS:
		if not GameManager.has_story_flag(id):
			continue
		if id in Relics.FABRIC:
			if EquipmentManager.has_unlocked(Slot.SUIT):
				continue
		elif GameManager.has_story_flag(INSTALLED[id]):
			continue
		stacks[id] = _find(id, 1 if id in Relics.FABRIC else 0)
		if id in Relics.GAUGES:
			stacks[id].text = Relics.gauge_note(id)
	var count := Marks.trail_count()
	if count:
		var text := Marks.edge_effect() if count >= Marks.EDGE_AT else "木片背后刻着同一个记号。"
		if count == Marks._TRAIL_CACHE_IDS.size():
			text += "\n可在营火更换「%s」。" % Marks.HAIR
		stacks.trail = _item("路标碎片", "", text, count)
	for id: String in KEEPSAKES:
		if id in INSTALLED and GameManager.has_story_flag(INSTALLED[id]):
			continue
		if GameManager.has_story_flag(id):
			stacks[id] = _find(id)
	if GameManager.has_story_flag(preload("res://scripts/systems/SummitFate.gd").PRINT):
		stacks.north_scarf = _item("北岭红围巾", "", "师父挂在门外的旧红围巾，\n角上还留着当年裹回执的折痕。\n在营火旁系上它，滑进风里，\n就像有人一直走在前面探路。")
	return stacks

static func _find(id: String, amount := 0) -> Dictionary:
	var entry: Array = Finds.ITEMS[id]
	return _item(entry[1], id, entry[2], amount)

static func _item(label: String, art: String, text: String, amount := 0) -> Dictionary:
	return {"label":label, "art":art, "text":text, "amount":amount}
