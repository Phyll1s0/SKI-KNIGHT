extends RefCounted

# The same part can travel a long way. Only the real receiving fixture may
# record a visit. Owning the part alone never reveals the return slope.
const Places := preload("res://scripts/ui/ChartPlaces.gd")
const Book := preload("res://scripts/patrol/PassBook.gd")
const Pack := preload("res://scripts/systems/TrailPack.gd")
const Finds := Pack.Finds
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
			_add(sites, "rescue_haul_winch", Relics.PIN_FLAG,
					map.get_node("LiftBrake").global_position, "LiftBrake")


static func route_stops(room: Dictionary, sites: Dictionary) -> void:
	for bench in room.get("stops", []):
		var part: String = bench.get("needs", "")
		if not part.is_empty() and Pack.INSTALLED.get(part) == bench.flag:
			_add(sites, room.id, part, room.origin + Book.stop_seat(room, bench).origin, bench.flag)


static func _add(sites: Dictionary, room: String, part: String, at: Vector2, node: String, key := "") -> void:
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
	sites[room].append({"room":room, "pos":at, "tool":true, "flag":Pack.INSTALLED[part],
		"stamp":key if not key.is_empty() else "fit/" + part, "node":node,
		"part":part, "icon":icon, "label":Finds.ITEMS[part][1]})


# In a long room the receiver can be several screens away. Point from
# the centre of the current sheet, including the player's drag and zoom.
static func bearing(canvas: Control, at: Vector2, target: Vector2) -> void:
	var plot := Rect2(Vector2.ZERO, canvas.size)
	if plot.has_point(target):
		return
	var dir := plot.get_center().direction_to(target)
	var side := dir.orthogonal()
	var tip := at + dir * 9
	for width in [6.0, 3.0]:
		var color := Color("#102331") if width > 3 else Color("#86dfde")
		canvas.draw_line(at - dir * 10, tip, color, width, true)
		canvas.draw_polyline(PackedVector2Array([at - side * 8, tip, at + side * 8]), color, width, true)
