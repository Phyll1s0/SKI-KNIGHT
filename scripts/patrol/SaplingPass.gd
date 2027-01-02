extends Node2D

# The kits carry their seeds across chapter boundaries. Rebuild the real
# snow and its survey together when the far mountain is loaded. No change
# to a gate, a relay, a quest item or the original climb is implied.
const Grove := preload("res://scripts/patrol/FoxGrove.gd")
const Fox := preload("res://scripts/effects/RedFox.gd")
const Rowan := preload("res://scripts/effects/Rowan.gd")
const Wind := preload("res://scripts/patrol/BoughWind.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const SITES := {
	# The first pip reaches the next landing immediately. The innermost
	# limb catches a drop off the left bridge lip or a jump from below.
	"sled_shop": {"seed":"timber_cut", "roots":[15886], "shade":Color.WHITE,
		"perch":15750, "boughs":[[15501,819, 15630,801, 15736,797, 15854,815, 15981,843, 16127,867]]},
	# Two frozen crowns over the basin. The second points at the sluice.
	"head_gate": {"seed":"timber_cut", "roots":[14460,15230], "shade":Color("#a1dffa"),
		"perch":15488, "boughs":[[13980,815, 14140,790, 14370,810, 14665,854],
				[14857,759, 15155,778, 15325,829, 15660,864]]},
	# Carry the wind off the long branch to the search party's doorway.
	"lost_train": {"seed":"timber_cut", "roots":[14015], "shade":Color("#f9d0ae"),
		"perch":14608, "boughs":[[13460,789, 13729,815, 13970,779, 14230,795],
				[13930,672, 14232,686, 14518,623, 14867,601]]},
	# Come back west above the warm sill. The upper branch leaves a gap
	# short enough to hop across from a stop after the second reversal.
	"vesper_dam": {"seed":"sun_tree", "roots":[9550], "shade":Color("#ffae90"),
		"perch":9100, "boughs":[[9366,784, 9607,811, 9890,820],
				[9200,675, 9430,671, 9780,705], [8933,536, 9210,562, 9500,563, 9790,592]]},
	# Two broken trunks. Stay on the low side for the ordinary return or
	# cross the split, turn uphill and jump back towards the last banner.
	"split_bark": {"seed":"frost_hand", "roots":[14970,15880], "shade":Color("#d0c5ff"),
		"perch":16033, "boughs":[[14460,821, 14655,798, 14860,791, 15170,812],
				[15318,727, 15615,703, 15970,679], [15400,603, 15720,584, 15930,553, 16228,566]]},
}

var _rider: CharacterBody2D
var _fox := Fox.new()
var _perch := Vector2.ZERO
var _side := 1
var _along: PackedVector2Array
var _clock := 0.0
var _scent := 0.0
var _bridge := PackedVector2Array()


static func lay(room: Dictionary) -> void:
	if not SITES.has(room.id) or room.has("saplings"):
		return
	var plan: Dictionary = SITES[room.id]
	if not GameManager.has_story_flag(Grove.harvest(plan.seed)):
		return
	var rails: Array[PackedVector2Array] = []
	for path in plan.boughs:
		var edge := Land.shelf_at(room, Span.TIMBER, path)
		room.decks[-1].bough = true
		rails.append(edge)
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(Land.foot(rails[-1], plan.perch) + Vector2.UP * 97)
	room.vistas = views
	room.saplings = rails


# The new branch is an alternate approach to the existing workbench.
# From below an old bridge, use a reachable takeoff on the snow. On the
# upper road follow the deck to its own lip, without a detour to the valley.
static func bench(book, room: Dictionary, foot: Vector2, sign: Dictionary) -> bool:
	if not room.has("saplings") or foot.x < room.saplings[0][0].x:
		return false
	var limb: PackedVector2Array = room.saplings[0]
	var snow := Land.foot(room.ground, foot.x)
	if foot.x < limb[-1].x and foot.y <= Land.foot(limb, foot.x).y + 22:
		sign.tip = "向左滑下树枝，落到工作台上。按住取滑木。"
		sign.action = ""
		return true
	for door in room.ports:
		if door.target != "turn_apron": continue
		var span: PackedVector2Array = book.support(room, door.place)
		var high := foot.x <= span[-1].x + 10 and foot.x >= span[0].x - 15 and foot.y < snow.y - 39
		if high:
			sign.approach = room.origin + Land.foot(span, span[0].x + 245)
			sign.boarding = "石桥左端"
			sign.tip = "滑过桥上的门，从左端向左跳到树枝上。再往左滑到工作台。"
		elif foot.x >= span[-1].x - 215:
			sign.approach = room.origin + Land.foot(room.ground, span[-1].x - 35)
			sign.boarding = "石桥右端"
			sign.tip = "向左跳上石桥，滑过桥上的门，再跳到狐狸身边。也可以从桥下走。"
		elif foot.x >= limb[-1].x - 58:
			sign.approach = room.origin + Land.foot(room.ground, span[0].x + 42)
			sign.boarding = "花楸树下"
			sign.tip = "靠近桥的左端，向左跳到树枝上，再滑到工作台。也可以去左边找矮台。"
		else:
			return false
		sign.action = "jump"
		return true
	return false


static func dress(wing) -> void:
	if not SITES.has(wing.route.id):
		return
	var plan: Dictionary = SITES[wing.route.id]
	if not wing.route.has("saplings"):
		if wing.route.id == "sled_shop": return
		var pocket := Land.foot(wing.ground, plan.roots.front())
		Rowan.piece(wing, Rowan.DEN, pocket + Vector2.DOWN * 14, 216, -5).modulate = plan.shade
		return
	var branches: Array[PackedVector2Array] = wing.route.saplings
	for i in plan.roots.size():
		var base := Land.foot(wing.ground, plan.roots[i])
		var limb := branches[i] if plan.roots.size() == 2 and i == 0 else branches[-1]
		var rise := base.y - Land.foot(limb, clampf(base.x, limb[0].x, limb[-1].x)).y
		var tree := Rowan.tree(wing, base + Vector2.DOWN * 49, rise + 199, 1 if i == 0 else -1)
		tree.modulate = plan.shade
	for i in branches.size():
		Rowan.limb(wing, branches[i], 1 if i % 2 == 1 else -1)
	var friend := new()
	friend.name = "SaplingPass"
	friend._rider = wing.rider
	friend._along = branches[-1]
	friend._perch = Land.foot(branches[-1], plan.perch)
	friend._side = 1 if wing.route.id == "vesper_dam" else -1
	friend.z_index = -1
	wing.add_child(friend)
	friend.add_child(friend._fox)
	preload("res://scripts/patrol/FoxDen.gd").visit(friend, friend._perch, true, wing.route.id)
	if wing.route.id == "sled_shop":
		friend._bridge = wing._support(wing.gates.turn_apron.position)
		# On this first approach the falling leaves also catch an early
		# jump over the foot of the new branch.
		branches = branches.duplicate()
		branches.append(friend._bridge)
	Wind.attach(wing, branches)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if not _bridge.is_empty() and not GameManager.has_story_flag("post_sled_runner"):
		_guidance(foot)
	visible = absf(foot.x - _perch.x) < (2820 if not _bridge.is_empty() else 1600)
	if not visible:
		return
	_clock = fposmod(_clock + dt, 32)
	var near := _perch.distance_to(foot) < 438
	if _scent > 0:
		_scent = maxf(0, _scent - dt)
	elif near and _rider.can_take_trail_action() and _rider.is_on_floor() and absf(foot.x - _perch.x) <= 78 \
			and absf(foot.y - Land.foot(_along, foot.x).y) < 9:
		_rider.warm_runners()
		_scent = 3
		SoundManager.play_page()
	var pose := Fox.STAND if near else Fox.SIT
	_fox.sit_near(_along, _perch, foot, pose, _side, 0.0, 1 + 0.02 * cos(4 * _clock), _clock, dt)
	queue_redraw()


func _guidance(foot: Vector2) -> void:
	if not _rider.is_on_floor() or not _rider.can_take_trail_action():
		return
	var lesson = get_parent().world.lesson
	var floor_y := Land.foot(get_parent().ground, foot.x).y
	if absf(floor_y - foot.y) < 12.0:
		if foot.x > _bridge[-1].x - 196 and foot.x < _bridge[-1].x + 481:
			lesson.fork(self, "jump", "向左跳上桥，去找小狐狸")
		elif foot.x > _along[-1].x - 52 and foot.x < _bridge[0].x + 531:
			lesson.fork(self, "jump", "向左跳到狐狸的树枝上")
	elif foot.x >= _bridge[0].x and foot.x <= _bridge[0].x + 630 \
			and absf(foot.y - Land.foot(_bridge, foot.x).y) < 12:
		lesson.fork(self, "jump", "桥尾向左跳，落到树枝上")


func _draw() -> void:
	var light := smoothstep(2.1, 3, _scent)
	var tint := Color(0.99, 0.61, 0.19, 0.52 + 0.4 * light)
	Wash.glow(self, _perch, Vector2(107, 36 + light * 75), tint)
	for j in 14:
		var t := fposmod(_clock * (0.74 + j % 3 * 0.18) + j * 2.47, 1)
		var point := _perch + Vector2(61 * sin(j * 6.82) - _side * 121 * t * t, -t * (43 + 89 * light))
		draw_circle(point, 1.9, Color(Grove.AMBER, sin(t * PI)), true, -1, true)
