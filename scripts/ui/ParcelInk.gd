extends RefCounted

# A receipt belongs to one room. The rack and the place that completes
# the work can be several hills apart. Neither one discovers the other.
const LABELS := {
	"sled_lantern": "小灯", "sled_float": "浮圈", "sled_kite": "纸鸢",
	"sled_gear": "铜轮", "sled_flag": "小旗"
}


static func site(room: Dictionary) -> Dictionary:
	var post: Dictionary = room.parcel.post
	return {"room":room.id, "pos":room.origin + room.parcel.seat,
		"flag":post.part, "node":post.part, "stamp":"parcel/" + post.part, "parcel":post}


# Stamp a physical working point, not its decorative bag or the unshifted
# position in the route book. A new slot needs to reach this same floor.
static func observe(hill: Node2D, scene: String, site: Dictionary, seen: Dictionary) -> bool:
	var key: String = site.parcel.service
	if not is_instance_valid(hill.rider) or not hill.rider.is_on_floor() or GameManager.has_story_flag(key) \
			or hill.rider.aboard_balloon or hill.rider.is_traversing_depth() or hill.rider._is_dead:
		return false
	if hill.marks.has(key):
		var station: Node2D = hill.marks[key]
		return station.is_visible_in_tree() and _visit(hill, scene, site.room, key, station.global_position, seen)
	for gate in hill.activities:
		if gate.get("signal_id", "") == key and not gate.down \
				and _visit(hill, scene, site.room, gate.stamp, hill.to_global(gate.pos), seen):
			return true
	return false


static func _visit(hill: Node2D, scene: String, id: String, flag: String, at: Vector2, seen: Dictionary) -> bool:
	var gap: Vector2 = hill.rider.global_position + Vector2.DOWN * 24 - at
	if absf(gap.x) > 92.0 or absf(gap.y) > 46.0 or not GameManager.chart_shows(scene, id, at):
		return false
	var key := "work/%s:%d:%d" % [flag, floori(at.x), floori(at.y)]
	if seen.has(key):
		return false
	seen[key] = true
	return true


static func receipt(scene: String, slip: Dictionary, taken: bool, seen: Dictionary) -> void:
	var key: String = slip.parcel.service
	slip.done = taken and GameManager.has_story_flag(key)
	slip.waiting = taken and not slip.done
	slip.tool = slip.waiting
	slip.targets = PackedVector2Array()
	if not slip.waiting:
		slip.targets.append(slip.pos)
		return
	# Never point back at the empty rack. If the other end is unknown,
	# only the room caption and the receipt on the overview remain.
	if key == "weight_in" and not GameManager.has_story_flag("cart_chain"):
		return
	var plotted := {}
	for stamp: String in seen:
		if not stamp.begins_with("work/" + key):
			continue
		var parts := stamp.split(":")
		if parts.size() != 3 or not parts[1].is_valid_int() or not parts[2].is_valid_int():
			continue
		var flag := parts[0].trim_prefix("work/")
		if key == "cross_slope":
			if flag not in ["cross_slope_0", "cross_slope_1", "cross_slope_2"]:
				continue
		elif flag != key:
			continue
		var pos := Vector2(parts[1].to_int(), parts[2].to_int())
		if not plotted.has(flag) and not GameManager.has_story_flag(flag) and GameManager.chart_shows(scene, slip.room, pos):
			slip.targets.append(pos)
			plotted[flag] = true


static func caption(slip: Dictionary) -> String:
	var part: String = slip.flag
	var label: String = LABELS[part]
	if slip.done:
		return label + "已寄往村口"
	if not slip.waiting:
		if part == "sled_gear" and not GameManager.has_story_flag("sled_drum_free"):
			return "铜轮还悬着，先去右上方松闸"
		return slip.parcel.verb
	match part:
		"sled_lantern": return "小灯已挂好，去寄件架右下方添灯油"
		"sled_float": return "浮圈已系好，去寄件架左下方拨亮炭火"
		"sled_kite": return "纸鸢还缺风，去寄件架左下方拨帆"
		"sled_gear":
			if not GameManager.has_story_flag("cart_chain"):
				return "铜轮等着过磅，先去%s接矿车" % ("换签厅" if GameManager.can_mark("ChimeFault", "sorting_gate") else "井下")
			return "把矿车停上寄件架右下方的秤台"
		"sled_flag":
			var left := 0
			for n in 3:
				if not GameManager.has_story_flag("cross_slope_" + str(n)):
					left += 1
			return "寄件架右下方还剩%d面旗，滑快些穿过去" % left
	return label
