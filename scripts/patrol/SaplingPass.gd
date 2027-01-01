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


static func dress(wing) -> void:
	if not SITES.has(wing.route.id):
		return
	var plan: Dictionary = SITES[wing.route.id]
	if not wing.route.has("saplings"):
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
	Wind.attach(wing, branches)
	var friend := new()
	friend.name = "SaplingPass"
	friend._rider = wing.rider
	friend._along = branches[-1]
	friend._perch = Land.foot(branches[-1], plan.perch)
	friend._side = 1 if wing.route.id == "vesper_dam" else -1
	friend.z_index = -1
	wing.add_child(friend)
	friend.add_child(friend._fox)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	visible = absf(foot.x - _perch.x) < 1600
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
	var bow := 0.12 * smoothstep(2.65, 2.96, _scent)
	_fox.pose(_perch, pose, _side, bow * _side, 1 + 0.02 * cos(4 * _clock))
	queue_redraw()


func _draw() -> void:
	var light := smoothstep(2.1, 3, _scent)
	var tint := Color(0.99, 0.61, 0.19, 0.52 + 0.4 * light)
	Wash.glow(self, _perch, Vector2(107, 36 + light * 75), tint)
	for j in 14:
		var t := fposmod(_clock * (0.74 + j % 3 * 0.18) + j * 2.47, 1)
		var point := _perch + Vector2(61 * sin(j * 6.82) - _side * 121 * t * t, -t * (43 + 89 * light))
		draw_circle(point, 1.9, Color(Grove.AMBER, sin(t * PI)), true, -1, true)
