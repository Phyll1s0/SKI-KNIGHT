extends RefCounted

# These small contact sheets are both landscape and the picture in the
# journal. Only the entry ID lives in a save; the art can change independently.
const PLATES := {
	"rail_letter": ["post",0],
	"cedar_wax": ["post",1],
	"night_baton": ["post",2],
	"blue_harbour": ["rime",0],
	"rill_race": ["rime",1],
	"tidal_clock": ["rime",2],
	"twin_vanes": ["abbey",0],
	"woven_shelter": ["abbey",1],
	"rescue_kite": ["abbey",2],
	"organ_stop": ["fault",0],
	"ore_shift": ["fault",1],
	"bronze_eclipse": ["fault",2],
	"waxing_dial": ["lune",0],
	"old_summit": ["lune",1],
	"earthshine": ["lune",2],
}

# A destination and the little window in the preceding arch share a
# painting. The last value aims the window at its identifying landmark.
const VISTAS := {
	"lamp_oil": ["wick", 0, 0.34],
	"long_wick": ["wick", 1, 0.66],
	"signal_hill": ["fogbank", 0, 0.65],
	"fog_hat": ["fogbank", 1, 0.34],
	"clock_cut": ["phase", 0, 0.36],
	"bass_court": ["phase", 1, 0.64],
	"spire_knot": ["windlass", 0, 0.36],
	"spun_walk": ["windlass", 1, 0.66],
	"feather_gap": ["vigil", 0, 0.39],
	"paper_wing": ["vigil", 1, 0.66],
	"sidereal_stair": ["darkstar", 0, 0.28],
	"evening_glass": ["darkstar", 1, 0.69],
	"morning_glass": ["astrolabe", 0, 0.37],
	"split_bark": ["astrolabe", 1, 0.67],
	"drift_quiet": ["pennon", 0, 0.30],
	"red_angle": ["pennon", 1, 0.63],
	"spout_run": ["lamp", 0, 0.37],
	"lantern_tarn": ["lamp", 1, 0.68],
	"pink_pitch": ["post", 0, 0.32],
	"short_rise": ["post", 1, 0.32],
	"ebb_chime": ["crossing", 0, 0.67],
	"hollow_aqueduct": ["crossing", 1, 0.32],
	"pendulum": ["rime", 0, 0.54],
	"blue_pump": ["rime", 1, 0.36],
	"west_tooth": ["squall", 0, 0.67],
	"shrine_drum": ["squall", 1, 0.34],
	"fray_cliff": ["abbey", 0, 0.56],
	"sky_stair": ["abbey", 1, 0.41],
	"bell_water": ["cistern", 0, 0.39],
	"cup_ring": ["cistern", 1, 0.68],
	"blue_log": ["fault", 0, 0.43],
	"prayer_reed": ["fault", 1, 0.5],
	"blue_rise": ["cairn", 0, 0.30],
	"rim_light": ["cairn", 1, 0.66],
	"two_meridians": ["lune", 0, 0.53],
	"flag_base": ["lune", 1, 0.32],
}

static func replied(station: int) -> bool:
	var district: String = ["post", "rime", "abbey", "fault", "lune"][station]
	for id in PLATES:
		if PLATES[id][0] == district and not StoryLogManager.read_entries.has(id):
			return false
	return true


static func develop(mark: String) -> Texture2D:
	if not PLATES.has(mark): return null
	var plate: Array = PLATES[mark]
	return _band(load("res://assets/generated/backgrounds/%s_expeditions.webp" % plate[0]), plate[1], 3)


static func wheel_house(id: String) -> bool:
	return id in ["east_bearings", "bone_scale", "west_heat"]


static func panorama(route: Dictionary) -> Texture2D:
	var sheet := load("res://assets/generated/backgrounds/%s" % route.sky) as Texture2D
	if VISTAS.has(route.id):
		return _band(sheet, VISTAS[route.id][1], 2)
	# Each atlas has one view per district, not one continuous skyline.
	match route.sky:
		"upper_stations.webp":
			return _band(sheet, int(route.chapter == 5), 2)
		"tower_drives.webp":
			return _band(sheet, int(route.chapter == 4), 2)
		"back_mountain_galleries.webp":
			return _band(sheet, route.chapter - 1, 5)
		"return_highlands.webp":
			return _band(sheet, route.chapter - 1, 3)
		"return_summit.webp":
			return _band(sheet, route.chapter - 4, 2)
		"summit_workshops.png":
			return _band(sheet, route.chapter - 3, 3)
		"outbound_pairs.webp":
			return _print(sheet, 2, route.id in ["boreal_porch", "red_card"])
		"traverse_faces.webp":
			return _band(sheet, 0, 2)
		"homeward_pairs.webp":
			return _print(sheet, 0, route.id != "last_cart")
	if route.sky == "charcoal_hearths.webp":
		return _band(sheet, int(route.id == "sap_kiln"), 2)
	if route.sky == "timber_lampworks.webp":
		return _band(sheet, int(route.id == "lantern_room"), 2)
	if route.sky == "postal_vaults.webp":
		return _band(sheet, int(route.id == "red_platform"), 2)
	if route.sky == "mountain_wells.webp":
		return _band(sheet, 2 if route.chapter == 5 else int(route.chapter != 1), 3)
	if route.sky == "cedar_mill.webp":
		return _band(sheet, int(route.id == "turn_basin"), 2)
	if route.sky == "sled_district.webp":
		return _band(sheet, int(route.id in ["post_incline", "rope_floor"]), 2)
	if route.sky == "pump_hall.webp":
		# The shaft stitches the two banks horizontally. Here a room sees
		# only one bank, or the upper lake would hang over the player's head.
		return _band(sheet, int(wheel_house(route.id)), 2)
	if route.sky == "alpenglow.webp":
		return _band(sheet, int(route.get("sunward", false)), 2)
	return sheet


static func return_view(chapter: int) -> Texture2D:
	if chapter <= 3:
		return _band(load("res://assets/generated/backgrounds/return_highlands.webp"), chapter - 1, 3)
	return _band(load("res://assets/generated/backgrounds/return_summit.webp"), chapter - 4, 2)


# The journal dissolves between two adjacent photographs. A room and
# the glimpse in its doorway must stay inside a single photograph.
static func _print(sheet: Texture2D, row: int, right: bool) -> AtlasTexture:
	var photo := _band(sheet, row, 3)
	var half := floorf(sheet.get_width() * 0.5)
	var crop := photo.region
	crop.position.x = (half if right else 0.0) + 4
	crop.size.x = half - 8
	photo.region = crop
	return photo


static func _band(sheet: Texture2D, row: int, rows: int) -> AtlasTexture:
	var strip := AtlasTexture.new()
	strip.atlas = sheet
	var size := sheet.get_size()
	var band := size.y / rows
	var edge := roundf(band * 0.022)
	strip.region = Rect2(0, roundf(band * row) + edge, size.x, floorf(band - edge * 2))
	strip.filter_clip = true
	return strip
