extends RefCounted

# Printed addresses for letters bound before the journal recorded a location.
# Keep this edition fixed: new copies carry their own origin, not the location
# of a translated title or of the skier who re-opened the page.
const FIRST_EDITION := {
	"TestMap": {
		"mentor_training_rule": "training_yard",
		"mentor_broken_wind_direction": "training_yard",
		"mentor_route_annotation": "bell_shelter",
		"first_lock_pass_stone": "glacier_pass",
		"viaduct_last_delivery": "post_cutting",
		"rescue_mail_record": "rescue_mail_loft",
		"mentor_first_lock_route": "mentor_observatory",
		"plate_post": "rescue_post_balcony",
	},
	"ForestPost": {
		"rail_letter": "red_platform",
		"ash_sleeping": "pine_cellar",
		"cedar_wax": "long_wick",
		"wood_index": "saw_cradle",
		"coal_names": "lantern_room",
		"undelivered_mail": "forage",
		"night_baton": "racer_gate",
	},
	"GlacierMaze": {
		"white_night_first_warning": "melt_camp",
		"winter_pattern": "melt_camp",
		"mentor_glacier_beacon_action": "three_ice_tongues",
		"glacier_sled_tare": "weigh_sorting_loft",
		"first_lock_patrol_record": "nightwatch_gallery",
		"rescue_thaw_record": "rescue_thaw_loft",
		"cirque_pilot_log": "cirque_balloon",
		"three_lock_rhyme": "rescue_haul_trestle",
		"plate_ice": "rescue_haul_loft",
		"boss_identity_first_lock": "star_vault",
		"lockkeeper_first_archive": "sealed_ice_archive",
	},
	"RimeWorks": {
		"blue_harbour": "life_station",
		"rill_race": "press_gate",
		"level_nick": "shingle",
		"lamp_glove": "lamp_well",
		"tidal_clock": "hour_house",
	},
	"BlizzardHighlands": {
		"mentor_highland_watch_action": "buried_watchtower",
		"lockkeeper_second_wind_rule": "crosswind_corridor",
		"rescue_sail_record": "rescue_sail_loft",
		"boss_identity_second_lock": "wind_chapel",
		"plate_wind": "rescue_sails_loft",
	},
	"WindAbbey": {
		"twin_vanes": "wind_mill",
		"tattered_sleeve": "lee_breach",
		"spare_lining": "spare_bed",
		"woven_shelter": "camp_cloth",
		"inverted_sails": "fold_closet",
		"rescue_kite": "paper_wing",
	},
	"IceCave": {
		"white_night_below_stone": "blue_lantern_entrance",
		"mentor_core_warning": "black_square_maze",
		"rescue_echo_record": "rescue_echo_loft",
		"third_lock_chain_truth": "giant_lock_room",
		"boss_identity_third_lock": "chain_crucible",
		"lockkeeper_third_chain_map": "chain_memory_room",
		"under_lake_signal": "echo_vault",
		"plate_forge": "rescue_cast_choir",
	},
	"ChimeFault": {
		"organ_stop": "organ_loft",
		"handed_notes": "hearth_bend",
		"ore_shift": "last_cart",
		"bronze_eclipse": "melt_nave",
		"forge_witness": "hammer_crypt",
	},
	"SnowyPeak": {
		"mentor_summit_retreat_action": "pilgrimage_ridge",
		"rescue_crown_record": "rescue_crown_loft",
		"king_is_last_gate": "snow_king_arena",
		"snow_king_last_gate_identity": "crown_sanctum",
		"new_road_marker": "snow_king_arena",
	},
	"MoonTraverse": {
		"waxing_dial": "pale_scale",
		"two_poles": "meridian",
		"petal": "long_gaze",
		"old_summit": "old_mark",
		"plate_lune": "moon_eye",
		"earthshine": "earthrise",
		"star_station": "crossbeam",
	},
}


static func from_entry(entry: Dictionary) -> Array:
	if entry.has("origin"):
		var at: Variant = entry.origin
		if at is Array and at.size() == 2 and at[0] is String and at[1] is String:
			return [at[0], at[1]]
		return []
	for zone in FIRST_EDITION:
		var room: String = FIRST_EDITION[zone].get(entry.get("id", ""), "")
		if not room.is_empty():
			return [zone, room]
	return []
