extends RefCounted

# Read-only. One survey is always built from ONE journey. Holds no live scene
# nodes and never loads another player's slot into the running game.
const Mountain := preload("res://scripts/systems/MountainJourney.gd")
const Chronicle := preload("res://scripts/systems/BellChronicle.gd")
# AchievementsAudit rebuilds this from the live routes. Reading a save should
# never have to construct the terrain, props or patrols of all five circuits.
const PATROLS := preload("res://scripts/patrol/achievement_targets.json")
const GEAR := {"helmet": 1, "goggles": 2, "snowboard": 1, "suit": 1}
const SKILLS := ["ice_blade", "parallel_skiing", "back_flip", "carving"]
const KEEPERS := ["boss1_defeated", "boss2_defeated", "boss3_defeated", "final_boss_defeated"]
const COMPASSES := ["rescue_flag_run_prize", "rescue_crown_run_prize"]
const BELLS := ["west_saddle_bell", "north_saddle_bell", "home_bell_answered"]
const CHECKLIST := {
	"objects": "物件与机关", "rooms": "房间", "pages": "手记", "oaths": "徽记",
	"gear": "雪具", "refits": "改良", "skills": "招式", "home": "通关",
}
# These objects live in scene files or are installed during map assembly.
# GrandTourAudit checks the exact IDs against all loaded and distant stops.
const SLOPE_OBJECTS := [
	# 雪山入口
	"back_mountain_mail", "coat_batting", "entry_route_marker_repaired",
	"hidden_cache_entry_observatory", "hidden_cache_entry_valley_upper", "hidden_cache_training_peak",
	"viaduct_last_mailbag",
	# 横山驮道
	"pack_arch_bearing",
	# 冰川迷宫
	"back_mountain_thaw", "cirque_blue_core", "cirque_cloud_spurs",
	"cirque_haul_pin", "cirque_matches", "cirque_pilot_log",
	"coat_copper", "coat_oilskin", "glacier_high_route_patrol_cache",
	"glacier_melt_beacon_lit", "glacier_weighbridge_lowered", "haul_brake_released",
	"hidden_cache_glacier_archive", "hidden_cache_glacier_lock",
	# 暴风雪高地
	"back_mountain_sail", "hidden_cache_watchtower", "highland_lake_gauge_raised",
	"highland_survey_fieldbook", "highland_wind_trace", "highland_wind_vane_calibrated",
	"rescue_flag_run_prize", "well_vane_part", "workshop_vane",
	# 地下冰窟
	"back_mountain_echo", "foundry_return_chime", "foundry_third_impression",
	"hidden_cache_chain_memory", "hidden_cache_upper_cave", "ice_cave_blue_lantern_relit",
	"ice_cave_drum_coupled", "underice_inspection_box", "well_prism_part",
	"workshop_prism",
	# 北壁冰脊
	"north_divide_bearing",
	# 雪山顶峰
	"back_mountain_crown", "hidden_cache_summit_shelf", "rescue_crown_run_prize",
	"summit_cable_winch_started", "well_lune_part", "workshop_lune",
]

var targets := SLOPE_OBJECTS.duplicate()
var pages: Array[String] = []
var rooms := {}
var room_count := 0


func _init() -> void:
	for volume in Chronicle.VOLUMES:
		pages.append_array(volume.slots)
	for zone in Mountain.ROOMS:
		_index(zone, Mountain.ROOMS[zone].keys())
	for zone in PATROLS.data:
		var circuit: Dictionary = PATROLS.data[zone]
		_index(zone, circuit.rooms)
		targets.append_array(circuit.objects)


func _index(zone: String, keys: Array) -> void:
	rooms["res://scenes/maps/" + zone + ".tscn"] = keys
	room_count += keys.size()


func current() -> Dictionary:
	return measure({
		"story_flags": GameManager.story_flags,
		"story_log": {"entries": StoryLogManager.read_entries},
		"discovered_rooms": GameManager.discovered_rooms,
		"snow_oaths": {"unlocked": SnowOathManager.unlocked_oaths},
		"equipment_progress": SaveSystem.gear_levels(EquipmentManager.unlocked_level),
		"skills": SkillManager.serialize(),
	})


func _dict(value: Variant) -> Dictionary:
	return value if value is Dictionary else {}


func _count(source: Dictionary, keys: Array) -> int:
	var n := 0
	for key in keys:
		if source.get(key, false):
			n += 1
	return n


func measure(data: Dictionary) -> Dictionary:
	# Backfill is permanent. Accept the same switches as Continue, including old 0/1 saves.
	var flags := SaveSystem.saved_flags(data.get("story_flags"))
	for key in SaveSystem.legacy_keeper_flags(data):
		flags[key] = true
	var entries := _dict(_dict(data.get("story_log")).get("entries"))
	var found := _dict(data.get("discovered_rooms"))
	var equipment := _dict(data.get("equipment_progress"))
	var worn := _dict(data.get("equipment"))
	var unlocked: Variant = _dict(data.get("snow_oaths")).get("unlocked")
	if unlocked is Dictionary:
		unlocked = SaveSystem.saved_flags(unlocked)
	var oath_count := 0
	for oath in SnowOathManager.OATH_ORDER:
		if (unlocked is Array and unlocked.has(oath)) or (unlocked is Dictionary and unlocked.get(oath, false)):
			oath_count += 1
	var visited := 0
	for path in rooms:
		visited += _count(SaveSystem.saved_flags(found.get(path)), rooms[path])
	var bound := 0
	for key in pages:
		var entry := _dict(entries.get(key))
		if entry.get("id") is String and entry.id == key and entry.get("body") is String and not entry.body.strip_edges().is_empty():
			bound += 1
	var equipped := 0
	for key in GEAR:
		var level: Variant = equipment.get(key, worn.get(key))
		if typeof(level) in [TYPE_FLOAT, TYPE_INT] and level >= GEAR[key]:
			equipped += 1
	var upgraded := 0
	var upgrades := 0
	for slot in EquipmentManager.REFITS:
		upgraded += EquipmentManager.refit_rank(slot, flags)
		upgrades += EquipmentManager.refit_limit(slot)
	var cleared: bool = flags.get("descent_homecoming_complete", false) and _count(flags, KEEPERS) == KEEPERS.size()
	var marks := {
		"rooms": Vector2i(visited, room_count),
		"pages": Vector2i(bound, pages.size()),
		"objects": Vector2i(_count(flags, targets), targets.size()),
		"oaths": Vector2i(oath_count, SnowOathManager.OATH_ORDER.size()),
		"gear": Vector2i(equipped, GEAR.size()),
		"refits": Vector2i(upgraded, upgrades),
		"skills": Vector2i(_count(SaveSystem.saved_flags(data.get("skills")), SKILLS), SKILLS.size()),
		"home": Vector2i(int(cleared), 1),
		"compasses": Vector2i(_count(flags, COMPASSES), COMPASSES.size()),
		"excursions": Vector2i(_count(flags, Mountain.INSCRIPTIONS.keys()), Mountain.INSCRIPTIONS.size()),
		"bells": Vector2i(_count(flags, BELLS), BELLS.size()),
	}
	for key in KEEPERS + ["armored_bear_hidden_challenge_complete", "moon_song_returned"]:
		marks[key] = Vector2i(int(flags.get(key, false)), 1)
	# A legacy negative is a page, not proof of having fought the echo or used the shutter.
	var clear: bool = flags.get("white_night_echo",false) and flags.get("final_boss_defeated",false)
	marks.ending_lamps = Vector2i(int(cleared and flags.get("ending_lamps",false)),1)
	marks.white_night_echo = Vector2i(int(clear),1)
	marks.ending_aurora = Vector2i(int(cleared and clear and flags.get("aurora_homecoming",false)
		and flags.get("ending_aurora",false)),1)
	var complete := 0
	for key in CHECKLIST:
		if marks[key].x == marks[key].y:
			complete += 1
	marks["summit"] = Vector2i(complete, CHECKLIST.size())
	return marks
