extends RefCounted

# These light relays burn on an open grate. Other LAMP stops use glass.
const BRAZIERS := ["coals_glow", "cove_warm", "winter_wax"]
const IMAGE := preload("res://assets/generated/foregrounds/expedition_goods.webp")
const WIND := preload("res://assets/generated/foregrounds/windworks.webp")
enum {BOX, BAG, SAP, BANNER, BUOY, SLUICE, HOUR, LAMP, SAIL, LOOM, KITE, ORGAN, CART, GONG, SCOPE, MOON, FAN, MAST, SPOOL, SHUTTLE, FLIER, FIRE, PRISM, REEL, GEAR, SUN, PIPE, LENS, LETTERS, QUILT, PENNANT, SPYGLASS}
const DETAIL := [
 Rect2(70,3,177,304),Rect2(321,56,289,242),Rect2(666,23,238,276),Rect2(946,3,298,307),
 Rect2(18,329,280,287),Rect2(317,318,301,303),Rect2(645,319,281,295),Rect2(1004,317,194,301),
 Rect2(23,625,276,310),Rect2(318,636,302,294),Rect2(627,676,313,242),Rect2(967,635,262,299),
 Rect2(17,958,291,283),Rect2(319,949,299,293),Rect2(638,944,288,305),Rect2(970,942,245,306),
 Rect2(7,0,304,302),Rect2(335,0,269,303),Rect2(686,15,197,289),Rect2(945,108,306,106),
 Rect2(30,311,269,317),Rect2(338,309,265,308),Rect2(638,338,290,257),Rect2(943,330,311,267),
 Rect2(5,634,304,301),Rect2(318,629,300,305),Rect2(628,698,309,156),Rect2(947,630,299,304),
 Rect2(8,969,304,259),Rect2(316,976,310,255),Rect2(636,943,299,303),Rect2(944,977,300,244)]
const SIZES := [109,57,70,126,79,92,98,80,132,124,68,128,81,126,116,108,142,106,52,27,110,77,53,69,65,64,35,62,40,55,99,48]

static func at(parent: Node2D, type: int, foot: Vector2, height := 0.0, layer := 0) -> Sprite2D:
	var sprite := Sprite2D.new()
	var cut := MAST if type == SAIL else type
	sprite.texture = WIND if cut >= FAN else IMAGE
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.region_enabled = true
	sprite.region_filter_clip_enabled = true
	var area: Rect2 = DETAIL[cut]
	sprite.region_rect = area
	sprite.offset = Vector2.UP * area.size.y * 0.5
	sprite.z_index = layer
	sprite.position = foot
	sprite.scale = Vector2.ONE * (height if height>0 else SIZES[type])/area.size.y
	parent.add_child(sprite)
	if type == SAIL:
		var sail := at(sprite,FAN,Vector2(0,-274),324,0)
		sail.name = "Rotor"
		sail.offset = Vector2(-1,-9)
		sail.rotation = -0.17
	return sprite

# Some pieces are painted in three-quarter view. Plant their rear
# feet in the snow rather than balancing them on the closest pixel.
static func bury(type: int) -> float:
	match type:
		SLUICE: return 20.0
		SCOPE: return 11.0
		LOOM, SAIL, CART, REEL, QUILT, BANNER, PENNANT: return 7.0
		_: return 3.0

static func turn(tower: Sprite2D, east := false) -> void:
	var vane := tower.get_node("Rotor") as Sprite2D
	if vane.has_meta("turning"): return
	vane.set_meta("turning",true)
	var arc := -TAU if east else TAU
	var start := vane.create_tween()
	start.tween_property(vane, "rotation", arc * 0.1, 0.82).as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	start.finished.connect(func():
		vane.create_tween().set_loops().tween_property(vane, "rotation", arc, 4.1).as_relative()
	)


const Letters := preload("res://scripts/patrol/PatrolLetters.gd")
const REPLY_ART := {
	"ash_sleeping": [FIRE, 72, "看炉门"], "winter_wax": [SAP, 62, "看蜡桶"],
	"lamp_glove": [LAMP, 74, "看灯罩"], "pilot_signal": [SPOOL, 53, "看针脚"],
	"spare_lining": [KITE, 53, "看毯角"], "strung_warp": [QUILT, 53, "看毯边"],
	"handed_notes": [BAG, 55, "看封口"], "ore_tally": [BOX, 79, "看铜签"],
	"two_poles": [SPYGLASS, 54, "看镜匣"], "dusk_light": [MOON, 78, "看刻线"],
}


class Brazier:
	static func light(body: Sprite2D, lit: bool) -> void:
		# Leave the cold bowl, including its feet, when the wick is out.
		var cut: Rect2 = DETAIL[FIRE]
		if not lit:
			cut = Rect2(cut.position + Vector2.DOWN * 147, cut.size - Vector2.DOWN * 147)
		body.region_rect = cut
		body.offset = Vector2.UP * cut.size.y * 0.5


# Use the same snow as the stop. Nine of these shelves have another
# skiable line directly underneath them, including a door one step down.
static func mount_replies(hill: Node2D) -> void:
	for pair in Letters.REPLIES:
		var paper: bool = hill.marks.has(pair.letter)
		var key: String = pair.letter if paper else pair.work
		if not hill.marks.has(key):
			continue
		var fixture = hill.marks[key]
		var seat: Vector2 = fixture.data.place
		var edge: PackedVector2Array = hill._support(seat)
		var x := clampf(seat.x - 76.0, edge[0].x + 42, edge[-1].x - 42)
		var reply := TrailReply.new()
		reply.name = "TrailReply"
		reply.position = hill._foot(edge, x)
		var slope: Vector2 = hill._foot(edge, x + 27) - hill._foot(edge, x - 27)
		reply.rotation = slope.angle()
		reply.z_index = -1
		reply.pair = pair
		reply.lines = pair.paper if paper else pair.bench
		reply.fixture = fixture
		reply.rider = hill.rider
		var piece: Array = REPLY_ART[key]
		reply.body = at(reply, piece[0], Vector2.DOWN * bury(piece[0]), piece[1], -1)
		reply.body.name = "Keepsake"
		reply.get_node("PromptLabel").text = piece[2]
		hill.add_child(reply)
		return


class TrailReply extends "res://scripts/systems/InteractionTarget.gd":
	const INK := Color("#392631")
	const PAPER := Color("#f4d69e")
	const THREAD := Color("#b63a39")
	const GOLD := Color("#eba950")
	const LIGHT := Color("#fff7cb")
	var fixture
	var rider: CharacterBody2D
	var body: Sprite2D
	var pair: Dictionary
	var lines: Array
	var found := false
	var worked := false

	func _init() -> void:
		var prompt := Label.new()
		prompt.name = "PromptLabel"
		add_child(prompt)
		collision_layer = 0
		collision_mask = 0

	func _ready() -> void:
		GameManager.story_flag_changed.connect(_changed)
		_refresh()

	func _changed(flag: String, _active: bool) -> void:
		if flag == pair.work or flag == pair.letter or flag == StoryLogManager.get_read_flag(pair.letter):
			_refresh()

	func _refresh() -> void:
		found = GameManager.has_story_flag(pair.letter) or StoryLogManager.is_read(pair.letter)
		worked = GameManager.has_story_flag(pair.work)
		body.modulate = Color.WHITE if worked else Color("#96a4bd")
		if fixture.data.flag == "ash_sleeping":
			Brazier.light(body, worked)
		queue_redraw()

	func detail() -> String:
		if not found and not worked:
			return ""
		return lines[int(found) + 2 * int(worked) - 1]

	func can_focus() -> bool:
		if not (found or worked) or not is_instance_valid(rider) or not rider.is_on_floor():
			return false
		if absf(rider.velocity.x) > 100.0 or rider.is_traversing_depth() or fixture.can_focus():
			return false
		var gap := rider.global_position - global_position
		# Reading the main piece can remove its prompt. Do not immediately
		# hand the same position (and a second tap) to the new reply.
		if absf(gap.x) + 18.0 > absf(fixture.global_position.x - rider.global_position.x):
			return false
		return absf(gap.x) <= 70 and absf(gap.y + 25) <= 39 and within_reach(rider, 85.0)

	func focus_penalty() -> float:
		return 180.0

	func use_focused() -> void:
		if can_focus():
			InteractionFocus.observe(self, detail())

	func _star(at: Vector2, radius: float, color: Color) -> void:
		var points := PackedVector2Array()
		for j in 10:
			points.append(at + Vector2.UP.rotated(j * TAU / 10.0 + 0.17) * radius * (1.0 if j % 2 == 0 else 0.45))
		draw_colored_polygon(points, color)

	func _draw() -> void:
		match pair.letter:
			"ash_sleeping":
				var y := -15.0 if fixture.data.flag == pair.letter else -24.0
				draw_rect(Rect2(-15, y - 9, 30, 18), INK)
				draw_rect(Rect2(-14, y - 8, 28, 16), PAPER)
				if found:
					_star(Vector2(-6, y), 6.5, INK)
				if worked:
					_star(Vector2(6, y), 6, Color("#bb5d27"))
			"lamp_glove":
				_shade()
			"spare_lining":
				_cover()
			"handed_notes":
				_seal()
			"two_poles":
				_sight()

	func _shade() -> void:
		# The pierced cloth is still on the spool at the signal station.
		var seam := PackedVector2Array([Vector2(-15, -26), Vector2(-8, -32), Vector2(0, -29),
				Vector2(8, -31), Vector2(14, -25)])
		if fixture.data.flag == pair.work:
			draw_rect(Rect2(-16, -36, 32, 17), PAPER)
		if found:
			draw_line(Vector2(4, -23), Vector2(17, -48), INK, 3.0, true)
			draw_line(Vector2(4, -23), Vector2(17, -48), LIGHT, 1.5, true)
			draw_polyline(seam, THREAD, 2.5, true)
		for hole in seam:
			if worked:
				draw_circle(hole, 5, Color("#ffba484d"))
			draw_circle(hole, 1.9, LIGHT if worked else INK, true, -1, true)

	func _cover() -> void:
		# Two empty cuffs become a pair. The woven hem can arrive first
		# when the rider already has the warm suit.
		draw_line(Vector2(-23, -13), Vector2(23, -13), INK, 4.0, true)
		if worked:
			draw_line(Vector2(-23, -13), Vector2(23, -13), GOLD, 2.5, true)
			for j in 5:
				_star(Vector2(-20 + j * 10, -17), 3.2, LIGHT)
		if found:
			for side in [-1, 1]:
				var cuff := Vector2(side * 9, -23)
				draw_line(cuff, cuff + Vector2.UP * 10, INK, 14.0, true)
				draw_circle(cuff + Vector2.UP * 10, 7, INK, true, -1, true)
				draw_circle(cuff + Vector2(side * 6, -4), 3.5, THREAD, true, -1, true)
				draw_line(cuff, cuff + Vector2.UP * 10, THREAD, 11.0, true)
				draw_circle(cuff + Vector2.UP * 10, 5.5, THREAD, true, -1, true)
				draw_line(cuff + Vector2.LEFT * 6, cuff + Vector2.RIGHT * 6, PAPER, 3.0, true)

	func _seal() -> void:
		if not found and not worked:
			return
		# Leather is left bare until a real seal or stamp is attached.
		var y := -21.0 if fixture.data.flag == pair.letter else -38.0
		draw_set_transform(Vector2(0, y), -0.18 if not worked else 0.08)
		var link := PackedVector2Array([Vector2(-9, -11), Vector2(-7, -14),
				Vector2(-3, -12), Vector2(-6, -4)])
		draw_polyline(link, INK, 2.8, true)
		draw_polyline(link, GOLD, 1.4, true)
		if worked:
			var plate := PackedVector2Array([Vector2(-11,-1), Vector2(-6,-6), Vector2(14,-6),
					Vector2(14,5), Vector2(-6,5), Vector2(-11,1)])
			draw_polygon(plate, PackedColorArray([Color("#925331"), Color("#c78448"), PAPER,
					Color("#a55b23"), GOLD, Color("#7d482a")]))
			plate.append(plate[0])
			draw_polyline(plate, INK, 1.5, true)
			for j in 3:
				var stamp := Vector2(2 + j * 4.4, -1)
				draw_circle(stamp + Vector2.DOWN, 1.55, PAPER, true, -1, true)
				draw_circle(stamp, 1.55, INK, true, -1, true)
		if found:
			var wax := Vector2(-6, 1)
			draw_circle(wax, 7.5, INK, true, -1, true)
			draw_circle(wax + Vector2.UP, 6.8, THREAD, true, -1, true)
			draw_arc(wax + Vector2.UP, 4.8, -PI, 0.25, 10, Color("#ff9761"), 1.0, true)
			for j in 3:
				var a := wax + Vector2(-3, j * 1.9 - 1.8)
				draw_line(a, a + Vector2(5, -2.8), PAPER, 0.9, true)
		draw_set_transform(Vector2.ZERO)

	func _sight() -> void:
		if not found and not worked:
			return
		var pane := Vector2(-12, -17)
		draw_circle(pane, 8.8, INK, true, -1, true)
		draw_circle(pane, 7.8, GOLD, true, -1, true)
		draw_circle(pane, 6.7, Color("#173656"), true, -1, true)
		if worked:
			const Glow := preload("res://scripts/effects/ReflectedLight.gd")
			Glow.glow(self, pane, Vector2.ONE * 22, Color("#ffcc74a4"))
			for i in 4:
				var corner := pane + Vector2(-4 + (i % 2) * 4.5, -4 + (i >> 1) * 4.5)
				draw_rect(Rect2(corner, Vector2(3.5, 3.5)), LIGHT)
		if found:
			var pin := Vector2(15, -36)
			var tip := pane + Vector2(6, -4)
			draw_line(pin, tip, INK, 3.8, true)
			draw_line(pin, tip, GOLD, 1.7, true)
			draw_circle(pin, 3.5, INK, true, -1, true)
			draw_circle(pin, 2.5, GOLD, true, -1, true)
			if worked:
				_star(tip, 5.0, LIGHT)
