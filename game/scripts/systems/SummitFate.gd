extends RefCounted

# The inventory chooses a duel, never a reward. Only the ride out of the pass
# banks an ending. These flags live in the current save, not the medal archive.
enum Tier { NONE, DAWN, LAMPS, AURORA }
const Book := preload("res://scripts/systems/BellChronicle.gd")
const Stations := preload("res://scripts/systems/ReturnLamp.gd")
const Relay := preload("res://scripts/systems/HandoffBell.gd")
const Plates := preload("res://scripts/systems/GlassPlate.gd")
const HOME := "descent_homecoming_complete"
const LIGHTS := "ending_lamps"
const CLEAR := Book.CROWN_CLEAR
const NIGHT := "aurora_homecoming"
const PRINT := "ending_aurora"
const SCARF := "north_scarf_worn"
const LAMP_DUEL := "crown_lamps_proven"
const RIFT := "crown_rift_open"
const RECORDS := [StoryLogManager.MENTOR_ACTION_COMPLETE_FLAG,
	StoryLogManager.LOCKKEEPER_COMPLETE_FLAG, "hidden_cache_trail_complete"]


static func missing_leaf() -> String:
	for i in Book.VOLUMES.size():
		var volume: Dictionary = Book.VOLUMES[i]
		for id in volume.slots:
			if not StoryLogManager.is_read(id):
				if id == "rescue_village_reply":
					return "窗下那本值班簿，还夹着给你的回信。"
				if id == "home_negatives":
					return "小屋窗边那架相机，还空着一格。"
				return "翻到《%s》，还有一页没缝进来呢。" % volume.title
	return "书背的折角里，像是还夹了什么。"


static func trail_word() -> String:
	if GameManager.has_story_flag(RIFT):
		return "山顶的裂口还开着。你师父说，她在那头替你撑着。"
	if (GameManager.has_story_flag(CLEAR) and not GameManager.has_story_flag(NIGHT)) or (GameManager.has_story_flag(LAMP_DUEL) and not GameManager.has_story_flag(LIGHTS)):
		return "铃声到了，板痕却断在山上。还差滑出山口的那一程。"
	if not Relay.paired():
		return "两道鞍口的铃，该是一问一答的。"
	for flag in Stations.FLAGS:
		if not GameManager.has_story_flag(flag):
			return "山腰还有灯没亮。以前五站能照见彼此的烟。"
	for i in 5:
		if not Book.ready(i):
			return "你那本手记，第%s卷的信还没拼上吧？" % Book.NUMERALS[i]
	if not GameManager.has_story_flag(LIGHTS) and qualified() == Tier.LAMPS:
		return "五站灯都亮了。断冠下，你师父还等着听这回的铃声。"
	for i in RECORDS.size():
		if not GameManager.has_story_flag(RECORDS[i]):
			return ["你师父上山五趟，趟趟都留下了笔迹。", "铁匠还在等三位守锁人的旧册子。", "那五条小路上，还藏着老补给匣。"][i]
	if not Plates.can_develop():
		return "五张底片，少一张也拼不出整座山。"
	return "五张底片上都有同一道裂纹。跟峰顶的断冠一模一样。"


static func qualified() -> Tier:
	if not Relay.paired():
		return Tier.DAWN
	for flag in Stations.FLAGS:
		if not GameManager.has_story_flag(flag):
			return Tier.DAWN
	for i in 5:
		if not Book.ready(i):
			return Tier.DAWN
	for flag in RECORDS:
		if not GameManager.has_story_flag(flag):
			return Tier.LAMPS
	return Tier.AURORA if Plates.can_develop() else Tier.LAMPS


static func crown_broken() -> Tier:
	# A pre-upgrade save may have a pending rift but incomplete archive data.
	# The freshly defeated mentor must still be able to release that route.
	if GameManager.has_story_flag(RIFT):
		return Tier.AURORA
	var tier := qualified()
	if tier == Tier.AURORA:
		GameManager.set_story_flag(RIFT)
	elif tier == Tier.LAMPS:
		GameManager.set_story_flag(LAMP_DUEL)
	return tier


static func echo_broken() -> void:
	if not GameManager.has_story_flag(RIFT):
		return
	GameManager.set_story_flag(CLEAR)
	GameManager.set_story_flag(RIFT, false)


static func needs_duel() -> bool:
	# A returning skier keeps every previously opened shortcut even on a loss.
	return GameManager.has_story_flag(RIFT) and not GameManager.has_story_flag(HOME)


static func arrive() -> void:
	if not GameManager.has_story_flag("final_boss_defeated") or needs_duel():
		return
	GameManager.set_story_flag(HOME)
	if GameManager.has_story_flag(LAMP_DUEL) or GameManager.has_story_flag(CLEAR):
		GameManager.set_story_flag(LIGHTS)
	if GameManager.has_story_flag(CLEAR):
		GameManager.set_story_flag(NIGHT)


static func ending() -> Tier:
	if not GameManager.has_story_flag(HOME):
		return Tier.NONE
	if GameManager.has_story_flag(NIGHT):
		return Tier.AURORA
	return Tier.LAMPS if GameManager.has_story_flag(LIGHTS) else Tier.DAWN
