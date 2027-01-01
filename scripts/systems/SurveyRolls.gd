extends RefCounted

const Journey := preload("res://scripts/systems/MountainJourney.gd")
const PRICES := [10, 15, 20, 25, 35]
const FLAG := "survey_roll_%d"
const KEEPERS := ["", "boss1", "boss2", "boss3", "final_boss"]


static func chapter(zone: String) -> int:
	if zone == "EndingVillage" or zone == "IntroCabin":
		return 0
	for i in Journey.ACTS.size():
		if zone in Journey.ACTS[i]:
			return i + 1
	return 0


static func library() -> Array[int]:
	var acts: Array[int] = []
	for act in range(1, PRICES.size() + 1):
		if owned(act):
			acts.append(act)
	return acts


static func price(act: int) -> int:
	return PRICES[act - 1] if act >= 1 and act <= PRICES.size() else 0


static func owned(act: int) -> bool:
	return price(act) > 0 and GameManager.has_story_flag(FLAG % act)


static func available(act: int) -> bool:
	if price(act) == 0:
		return false
	if act == 1 or owned(act):
		return true
	# Old journeys can predate room ink, or even room discovery. A keeper
	# proves a visit to its own slope, not to the far side of its gate.
	var keeper: String = KEEPERS[act - 1]
	if GameManager.has_story_flag(keeper + "_defeated") or GameManager.has_story_flag(keeper + "_intro_seen"):
		return true
	if act == 5 and GameManager.has_story_flag("descent_homecoming_complete"):
		return true
	for zone: String in Journey.ACTS[act - 1]:
		# The last act shares the departure village with the prologue.
		if zone == "EndingVillage":
			continue
		var path := "res://scenes/maps/%s.tscn" % zone
		if GameManager.respawn_scene == path:
			return true
		var rooms: Variant = GameManager.discovered_rooms.get(path)
		if rooms is Dictionary:
			for room in rooms:
				if room is String and not room.strip_edges().is_empty() and is_same(rooms[room], true):
					return true
	return false


static func buy(act: int) -> bool:
	var cost := price(act)
	if not available(act) or owned(act) or GameManager.gold < cost:
		return false
	if GameManager.developer_mode_enabled or not SaveSystem.purchase(cost, [FLAG % act]):
		return false
	PlaytestTelemetry.record_purchase(GameManager.AREA_NAMES[Journey.SPINE[act - 1]] + "纸图", cost)
	return true
