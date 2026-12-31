extends RefCounted

# A receipt belongs to one room. The rack and the place that completes
# the work can be several hills apart. Neither one discovers the other.
const Book := preload("res://scripts/patrol/PassBook.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Yard := preload("res://scripts/patrol/SpurLandmark.gd")
const LABELS := {
	"sled_lantern": "小灯", "sled_float": "浮圈", "sled_kite": "纸鸢",
	"sled_gear": "铜轮", "sled_flag": "小旗"
}


# Build the stamp once per route book. The stamp follows the mechanism
# in the room, including the fan mounted on a sail's bare mast.
static func _fixture(stop: Dictionary) -> AtlasTexture:
	var icon := AtlasTexture.new()
	if stop.kind == "scale":
		icon.atlas = Yard.YARDS[floori(Yard.SCALE / 6.0)]
		icon.region = Yard.region(Yard.SCALE)
	elif stop.flag in Goods.BRAZIERS:
		icon.atlas = load(Gear.HARDWARE)
		icon.region = Gear.REGIONS[Gear.Part.BRAZIER]
	else:
		var piece: int = Goods.FAN if stop.object == Goods.SAIL else stop.object
		icon.atlas = Goods.WIND if piece >= Goods.FAN else Goods.IMAGE
		icon.region = Goods.DETAIL[piece]
	return icon


# Addresses come from the same fixtures as the snow. A saved contact
# only unlocks that address, never an arbitrary coordinate from a slot.
static func site(room: Dictionary, book: Book) -> Dictionary:
	var post: Dictionary = room.parcel.post
	var work := {}
	var approaches := {}
	var fixture: AtlasTexture
	for stop in room.stops:
		if stop.flag == post.service:
			work[post.service] = room.origin + Book.stop_seat(room, stop).origin
			fixture = _fixture(stop)
	for i in room.sections.size():
		if room.sections[i].get("signal", "") == post.service:
			var posts := book.flag_positions(room, i)
			for n in posts.size():
				var key: String = post.service + "_" + str(n)
				work[key] = room.origin + posts[n]
				# Sample the snow on both sides. On the last ridge the
				# first uphill flag is much easier on the way back.
				var before := Book.Land.foot(room.ground, posts[n].x - 180)
				var after := Book.Land.foot(room.ground, posts[n].x + 180)
				if absf(after.y - before.y) > 18:
					approaches[key] = "左侧" if after.y > before.y else "右侧"
	var slip := {"room":room.id, "pos":room.origin + room.parcel.seat, "work":work, "fixture":fixture,
		"flag":post.part, "node":post.part, "stamp":"parcel/" + post.part, "parcel":post}
	if not approaches.is_empty():
		slip.approaches = approaches
	if room.parcel.has("brake"):
		slip.brake = room.origin + room.parcel.brake
		var hall: Dictionary = book.routes.sorting_gate
		for bench in hall.stops:
			if bench.flag == "cart_chain":
				var at: Vector2 = hall.origin + Book.stop_seat(hall, bench).origin
				slip.cart = {"room":hall.id, "pos":at, "flag":bench.flag, "node":bench.flag,
					"stamp":_stamp(bench.flag, at), "transfer":true, "tool":true,
					"icon":_fixture(bench), "fixture":fixture,
					"scale":work[post.service], "return_room":room.id, "title":room.name}
	return slip


static func _stamp(flag: String, at: Vector2) -> String:
	return "work/%s:%d:%d" % [flag, floori(at.x), floori(at.y)]


static func _seen(scene: String, room: String, flag: String, at: Vector2, seen: Dictionary) -> bool:
	return seen.has(_stamp(flag, at)) and GameManager.chart_has_room(scene, room) \
			and GameManager.chart_shows(scene, room, at)


# Stamp a physical working point, not its decorative bag or the unshifted
# position in the route book. A new slot needs to reach this same floor.
static func observe(hill: Node2D, scene: String, site: Dictionary, seen: Dictionary) -> bool:
	var key: String = site.parcel.service
	if not is_instance_valid(hill.rider) or not hill.rider.is_on_floor() \
			or hill.rider.aboard_balloon or hill.rider.is_traversing_depth() or hill.rider._is_dead:
		return false
	# Passing the lower rack does not discover the handbrake two floors above.
	if site.has("brake") and not GameManager.has_story_flag("sled_drum_free") \
			and not GameManager.has_story_flag(site.flag):
		var brake: Node2D = hill.marks.sled_drum_free
		if brake.is_visible_in_tree() and brake.can_focus() \
				and _visit(hill, scene, site.room, "sled_drum_free", brake.global_position, seen):
			return true
	if GameManager.has_story_flag(key):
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
	var key := _stamp(flag, at)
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
	# Keep the stamped receipt in the book. An empty shelf is never the next job.
	if slip.done:
		return
	if not taken:
		if slip.has("brake") and not GameManager.has_story_flag("sled_drum_free"):
			if _seen(scene, slip.room, "sled_drum_free", slip.brake, seen):
				slip.targets.append(slip.brake)
				slip.show_brake = true
				slip.tool = true
			return
		slip.targets.append(slip.pos)
		return
	if key == "weight_in" and not GameManager.has_story_flag("cart_chain"):
		if _seen(scene, slip.cart.room, "cart_chain", slip.cart.pos, seen):
			slip.destination = slip.cart
			slip.icon = slip.cart.icon
		return
	for flag: String in slip.work:
		var at: Vector2 = slip.work[flag]
		if not GameManager.has_story_flag(flag) and _seen(scene, slip.room, flag, at, seen):
			slip.targets.append(at.floor())
	if not slip.targets.is_empty() and slip.fixture:
		slip.icon = slip.fixture


# The same task can be opened from either end. Once the cart is hitched,
# leave the empty hall clear and offer a return only for a visited scale.
static func transfer(scene: String, stop: Dictionary, seen: Dictionary) -> Dictionary:
	if not GameManager.has_story_flag("sled_gear") or GameManager.has_story_flag("weight_in"):
		return {}
	var slip := stop.duplicate()
	slip.done = false
	slip.targets = PackedVector2Array()
	if not GameManager.has_story_flag(stop.flag):
		if not seen.has(stop.stamp):
			return {}
		slip.targets.append(stop.pos)
		slip.label = "接矿车"
	elif _seen(scene, stop.return_room, "weight_in", stop.scale, seen):
		slip.label = "去%s过磅" % stop.title
		slip.icon = stop.fixture
		slip.destination = {"room":stop.return_room, "pos":stop.scale}
	else:
		return {}
	return slip


static func caption(slip: Dictionary) -> String:
	var part: String = slip.flag
	var label: String = LABELS[part]
	if slip.done:
		return label + "已寄往村口"
	if not slip.waiting:
		if part == "sled_gear" and not GameManager.has_story_flag("sled_drum_free"):
			return "先去上层松闸" if slip.has("show_brake") else "铜轮还悬着，先去右上方松闸"
		return slip.parcel.verb
	# A marked destination only needs its action. Keep a bearing
	# relative to the known rack while the work is still in the fog.
	var marked: bool = not slip.targets.is_empty()
	match part:
		"sled_lantern": return "添灯油" if marked else "去寄件架右下方添灯油"
		"sled_float": return "拨亮炭火" if marked else "去寄件架左下方拨亮炭火"
		"sled_kite": return "拨帆" if marked else "去寄件架左下方拨帆"
		"sled_gear":
			if not GameManager.has_story_flag("cart_chain"):
				if slip.has("destination"):
					return "去换签厅接矿车"
				return "铜轮等着过磅，先去%s接矿车" % ("换签厅" if GameManager.can_mark("ChimeFault", "sorting_gate") else "井下")
			return "停车过磅" if marked else "将矿车停在寄件架右下方的秤台"
		"sled_flag":
			var left := 0
			var last := ""
			for flag: String in slip.work:
				if not GameManager.has_story_flag(flag):
					left += 1
					last = flag
			if left > slip.targets.size():
				return "寄件架右下方，加速穿过%d面旗" % left
			if left == 1 and slip.get("approaches", {}).has(last):
				return "从%s下坡过1面旗" % slip.approaches[last]
			return "加速穿过%d面旗" % left
	return label
