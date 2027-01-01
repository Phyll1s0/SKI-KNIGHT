extends RefCounted

# The same part can travel a long way. Only the real receiving fixture may
# record a visit. Owning the part alone never reveals the return slope.
const Places := preload("res://scripts/ui/ChartPlaces.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Pack := preload("res://scripts/systems/TrailPack.gd")
const Finds := Pack.Finds
const Stock := Pack.Stock
const Relics := Pack.Relics
const Hardware := Finds.Hardware


static func fixed_stops(map: Node, sites: Dictionary) -> void:
	match map.scene_file_path.get_file():
		"TestMap.tscn":
			var fire := map.get_node("PostHouseRest") as Node2D
			# Reuse the camp's own visit, including on a returning save.
			var key := Places.stamp("savepoint", fire.global_position)
			_add(sites, "post_cutting", "viaduct_last_mailbag", fire.global_position, "PostHouseRest", key)
		"GlacierMaze.tscn":
			var cirque := map.get_node("EastCirque") as Node2D
			var dock := cirque.to_global(cirque.get_node("SoundingBalloon").docks[0])
			_add(sites, "cirque_balloon", Relics.MATCH_FLAG, dock, "EastCirque/SoundingBalloon")
			_add(sites, "cirque_bivouac", Relics.CLASP_FLAG,
					cirque.get_node("PatrolChest").global_position, "EastCirque/Matches")
			var hatch := map.get_node("SledHatch") as Node2D
			if hatch.unlock_flag == Relics.PIN_FLAG:
				var key := Places.stamp("cave", hatch.global_position)
				var stop := _add(sites, "cirque_pass", Relics.PIN_FLAG, hatch.global_position, "SledHatch", key)
				stop.via = "rescue_haul_bed"
			_add(sites, "rescue_haul_winch", Relics.PIN_FLAG,
					map.get_node("LiftBrake").global_position, "LiftBrake")


static func route_stops(room: Dictionary, sites: Dictionary) -> void:
	for bench in room.get("stops", []):
		var parts := Stock.parts_for(bench)
		if not parts.is_empty():
			if not sites.has(room.id):
				var holders: Array[Dictionary] = []
				sites[room.id] = holders
			sites[room.id].append({"room":room.id, "pos":room.origin + Book.stop_seat(room, bench).origin,
					"tool":true, "flag":bench.flag, "node":bench.flag,
					"stamp":Stock.stamp(bench.flag), "supplies":parts})
			continue
		var tool := Relics.gauge_for(bench.flag)
		if not tool.is_empty():
			var stop := _add(sites, room.id, tool, room.origin + Book.stop_seat(room, bench).origin, bench.flag)
			stop.flag = bench.flag
			if bench.flag == Pack.INSTALLED[tool]:
				stop.requires = Relics.GAUGES[tool].test
			continue
		var part: String = bench.get("needs", "")
		if not part.is_empty() and Pack.INSTALLED.get(part) == bench.flag:
			_add(sites, room.id, part, room.origin + Book.stop_seat(room, bench).origin, bench.flag)


static func carried(site: Dictionary) -> Dictionary:
	for part: String in site.supplies:
		if not GameManager.has_story_flag(part):
			continue
		var copy := site.duplicate()
		copy.part = part
		copy.done = false
		copy.label = Stock.PARTS[part][0]
		copy.icon = Stock.icon(part)
		return copy
	return {}


static func _add(sites: Dictionary, room: String, part: String, at: Vector2, node: String, key := "") -> Dictionary:
	if not sites.has(room):
		var marks: Array[Dictionary] = []
		sites[room] = marks
	var icon: AtlasTexture
	if part == "viaduct_last_mailbag":
		icon = AtlasTexture.new()
		icon.atlas = preload(Hardware.KEEPSAKES)
		icon.region = Hardware.REGIONS[Hardware.Part.MAIL]
	else:
		icon = Relics.icon(Relics.GOODS[part][0])
	var stop := {"room":room, "pos":at, "tool":true, "flag":Pack.INSTALLED[part],
		"stamp":key if not key.is_empty() else Relics.stamp(part, room), "node":node,
		"part":part, "icon":icon, "label":Finds.ITEMS[part][1]}
	sites[room].append(stop)
	return stop
