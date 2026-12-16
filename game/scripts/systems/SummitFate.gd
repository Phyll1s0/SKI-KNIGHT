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
const CLEAR := "white_night_echo"
const NIGHT := "aurora_homecoming"
const PRINT := "ending_aurora"
const SCARF := "north_scarf_worn"
const LAMP_DUEL := "crown_lamps_proven"
const RIFT := "crown_rift_open"
const RECORDS := [StoryLogManager.MENTOR_ACTION_COMPLETE_FLAG,
	StoryLogManager.LOCKKEEPER_COMPLETE_FLAG, "hidden_cache_trail_complete"]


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
