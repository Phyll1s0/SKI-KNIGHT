extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const STANDARD := preload("res://assets/generated/foregrounds/ridge_standard.webp")
const SILK := preload("res://scripts/effects/RidgeSilk.gdshader")

# Seen only when inspecting a closed latch. The same object is present
# on the actual task, never a destination or a list of instructions.
const CATCHES := {
	"take_canvas": "邮袋的搭扣空着。",
	"cancelled_mail": "邮戳还没落下。",
	"night_relay": "旗绳没有响。",
	"pilot_signal": "对岸还没回灯。",
	"rime_balanced": "池里的水还在打转。",
	"ready_loom": "梭眼空着。",
	"wake_bell_moving": "风里没有钟声。",
	"swallow_haul": "风筝线松着。",
	"cart_chain": "空钩还在晃。",
	"gather_brass": "镜架上空着。",
	"moon_dust": "月光刺眼。",
}

# Spine, existing bend (by index) or new apron at local x,
# valley, return sill, optional catch. The catch only faces the way IN.
const TURNOUTS := {
	1: [
		["post_yard", 4, "lamp_oil", 7200, "take_canvas"],
		["timber_cut", 1, "rope_floor", 1750, "cancelled_mail"],
		["turn_basin", 20150, "spout_run", 12050],
		["sled_shop", 17000, "turn_apron", 7050],
		["wind_fir", 2900, "short_rise", 15500, "night_relay"],
		["forage", 3800, "reed_house", 10800],
		["sled_shop", 0, "saw_bridge", 13900],
	],
	2: [
		["horsehead", 4, "moor_line", 14400],
		["shingle", 3300, "fog_hat", 7250, "pilot_signal"],
		["rime_tail", 12650, "tube_neck", 7150],
		["flood_lamp", 7300, "spring_sill", 2700],
		["loop_pool", 1, "clock_cut", 14950, "rime_balanced"],
		["silt_mouth", 12850, "ebb_chime", 12950],
	],
	3: [
		["weather_tower", 23500, "spire_knot", 8500],
		["lee_breach", 18850, "sail_cloister", 4250],
		["nunatak", 4, "shuttle_hull", 7250],
		["wind_vane_room", 9450, "knot_row", 16650, "ready_loom"],
		["singing_roof", 2250, "feather_gap", 13650, "wake_bell_moving"],
		["wake_arch", 21400, "search_party", 3800, "swallow_haul"],
	],
	4: [
		["empty_cage", 19700, "bass_court", 12950],
		["east_bearings", 19050, "bent_pipe", 16400],
		["hearth_bend", 3, "cup_ring", 8600],
		["ladle_yard", 12600, "sling_room", 12950, "cart_chain"],
		["strike_walk", 4, "vesper_dam", 10300],
		["drawbar", 15600, "sun_tapper", 9300],
	],
	5: [
		["ring_seat", 6, "sidereal_stair", 8700, "gather_brass"],
		["blue_ladder", 4, "evening_glass", 4250],
		["last_orbit", 3050, "fire_slope", 10550],
		["meridian", 0, "blue_rise", 12650],
		["brass_ridge", 15300, "rim_light", 10750],
		["shadow_cup", 1, "snow_glass", 11450],
		["dawn_scope", 5, "drift_quiet", 9500, "moon_dust"],
	],
}


static func weave(book) -> void:
	for row in TURNOUTS[book.chapter]:
		var ridge: Dictionary = book.routes[row[0]]
		var arm: Dictionary = book.routes[row[2]]
		var bed := Land.foot(arm.ground, row[3])
		var crest: Vector2 = (book.position(ridge, row[1]) if row[1] < ridge.sections.size()
				else _apron(ridge, row[1], book.tile))
		var latch: String = row[4] if row.size() == 5 else ""
		var detail := {"hint": CATCHES[latch]} if not latch.is_empty() else {}
		book.connect_landings(ridge, crest, arm, bed, latch, "", detail)
		for room in [ridge, arm]:
			room.ports[-1].spur = arm.get("assignment", "")
			room.exits[-1].spur = true
		ridge.has_turnout = true
	_trace_home(book)


static func raise_mouth(room: Dictionary, index: int, tile: int) -> void:
	var bend: Dictionary = room.sections[index]
	bend.landing = _apron(room, bend.mid, tile)
	bend.bridge = room.decks[-1].surface


# The lips are within a single standing jump on either side. Keep a level
# sill in the middle; the valley floor stays continuous below the arch.
static func _apron(room: Dictionary, x: float, tile: int) -> Vector2:
	var left := Land.foot(room.ground, x - 835.0) + Vector2.UP * 96
	var right := Land.foot(room.ground, x + 835.0) + Vector2.UP * 96
	var high := minf(Land.foot(room.ground, x).y - 218.0, minf(left.y, right.y) - 46)
	var road := Land.shelf(room, tile, PackedVector2Array([
		left, left + Vector2(119, -4),
		Vector2(x - 286, high + 12), Vector2(x - 156, high),
		Vector2(x + 156, high), Vector2(x + 286, high + 12),
		right + Vector2(-119, -4), right
	]))
	return Land.foot(road, x)


# Resolve only real, free return steps. A hidden door cannot shorten a
# public trail. The two blind attics can retrace their own hidden approach.
static func _trace_home(book) -> void:
	var inward := {}
	var queue: Array[Dictionary] = []
	var seen := {}
	for room in book.routes.values():
		if room.category == book.MAIN:
			queue.append(room)
			seen[room.id] = true
			continue
		for port in room.ports:
			if not port.lock.is_empty() or (port.deep and not room.hidden):
				continue
			if not inward.has(port.target):
				inward[port.target] = []
			inward[port.target].append([room, port])
	var index := 0
	while index < queue.size():
		var next: Dictionary = queue[index]
		index += 1
		for pair in inward.get(next.id, []):
			var room: Dictionary = pair[0]
			if not seen.has(room.id):
				pair[1].homeward = true
				for exit in room.exits:
					if exit.target_room == next.id and not exit.has("destination_scene"):
						exit.homeward = true
						break
				seen[room.id] = true
				queue.append(room)


static func standard(wing, gate) -> void:
	var port: Dictionary = gate.connection
	var continuing: bool = port.get("spine", false) and not port.returning
	# Only the yard shares its flag with the sled. Other gates can share the lock.
	if not (continuing or port.get("homeward", false)) or port.deep or port.get("travelling_standard", false):
		return
	var rail: PackedVector2Array = wing._support(port.place)
	var way: float = port.get("turn", -1.0 if port.place.x < 560.0 else 1.0)
	# Clear the repair trestle and the small speed pennant on the bell slope.
	if port.has("buffer_until") or wing.route.id == "sun_tapper":
		way = -1.0
	var setback := 207.0 if continuing else 190.0
	var foot := Land.foot(rail, clampf(port.place.x - way * setback, rail[0].x, rail[-1].x))
	var height := 157.0 if continuing else 125.0
	var flag := Sprite2D.new()
	flag.name = "RidgeStandard"
	flag.texture = STANDARD
	flag.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	flag.centered = false
	flag.offset = Vector2(-31, -493)
	flag.scale = Vector2(way * 0.66, 1.0) * height / STANDARD.get_height()
	flag.position = foot - port.place + Vector2.DOWN * 5
	flag.z_index = -1
	var silk := ShaderMaterial.new()
	silk.shader = SILK
	silk.set_shader_parameter("homeward", not continuing)
	flag.material = silk
	gate.add_child(flag)
	if port.has("buffer_until"):
		wing.dispatch_flag = flag
