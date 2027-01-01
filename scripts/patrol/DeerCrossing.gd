extends Node2D

# The first deer bounds back over the post road, away from the guard.
# Ease to a stop before it bolts and the next prints blossom in the snow.
const Stag := preload("res://scripts/effects/CopperStag.gd")
const Meadow := preload("res://scripts/effects/AlpineGarden.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const FRIEND := "cedar_antlers"
const CROSSINGS := {
	"cedar_valley": [3092, 2690, 2260],
	"pink_pitch": [13840, 14280, 14780, 15210, 15600, 16085, 16510],
	"frost_hand": [1680, 2010, 2440, 2890, 3350, 3760, 4200, 4610],
	"earthrise": [7430, 7740, 8110, 8500]
}
const STRIDE := [4, 5, 6, 7, 7, 0, 0, 1, 2, 3]
var _rider: CharacterBody2D
var _deer := Stag.new()
var _rest := PackedVector2Array()
var _flowers: Array[Meadow] = []
var _stage := ""
var _still := 0.0
var _flight := -1.0
var _bound := 0
var _greeted := false
var _lit := false
var _dust := -1.0


static func valley(world: Node2D) -> void:
	var pass_bed: PackedVector2Array = world.get_node("PassRunout/Shape").polygon.slice(0, -2)
	var cedar: PackedVector2Array = world.get_node("EntryValleyTerrain/CedarValleyMass/Collision").polygon
	pass_bed.append_array(cedar.slice(1, -2))
	_fit(world, world.get_node("Player"), "cedar_valley", pass_bed)


static func dress(wing) -> void:
	var key: String = wing.route.id
	if not CROSSINGS.has(key) or (key == "earthrise" and not GameManager.has_story_flag(FRIEND)):
		return
	var bridge: PackedVector2Array = []
	if key == "pink_pitch":
		bridge = wing.route.orchard[0]
	_fit(wing, wing.rider, key, wing.ground, bridge)


static func _fit(host, rider: CharacterBody2D, key: String, snow: PackedVector2Array,
		deck := PackedVector2Array()) -> void:
	var glade := new()
	glade.name = "DeerCrossing"
	glade.z_index = -1
	glade._rider = rider
	glade._stage = key
	glade.process_physics_priority = rider.process_physics_priority + 1
	host.add_child(glade)
	for x: int in CROSSINGS[key]:
		var high := not deck.is_empty() and x > deck[0].x and x < deck[-1].x
		var path: PackedVector2Array = deck if high else snow
		glade._rest.append(Land.foot(path, x))
		var flowers := Meadow.new()
		flowers.plant(path, x, 2 if key == "earthrise" else 0, 148, 58, 5)
		glade.add_child(flowers)
		glade._flowers.append(flowers)
	glade.add_child(glade._deer)
	glade._reset()


func _reset() -> void:
	_bound = 0
	_flight = -1
	_greeted = false
	_still = 0
	_dust = -1
	_lit = GameManager.has_story_flag(FRIEND)
	_deer.position = _rest[0]
	_deer.modulate.a = 1.0
	_deer.pose(0, Stag.GRAZE, -1, 0)
	visible = false


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var dx := _rest[0].x - foot.x
	if foot.x < minf(_rest[0].x, _rest[-1].x) - 1040 or foot.x > maxf(_rest[0].x, _rest[-1].x) + 1040 \
			or absf(foot.y - _rest[0].y) > 980:
		if visible:
			_reset()
		return
	visible = true
	if not _rider.can_take_trail_action():
		return
	_dust -= dt
	for row in _flowers:
		row.sway(dt, foot.x)
	if _bound == _rest.size() - 1:
		_deer.modulate.a = maxf(0, _deer.modulate.a - dt * 3)
	elif _flight >= 0:
		_leap(dt, foot.x)
	else:
		_watch(dt, dx)
	queue_redraw()


func _watch(dt: float, dx: float) -> void:
	var close := absf(dx) < 449
	var braking: bool = _rider._brake_held and _rider.is_on_floor() and not _rider._is_attacking
	var quiet := braking and absf(_rider.velocity.x) < 55 and close
	var lamp := quiet and Gifts.active(Gifts.LAMP)
	var t := 0.24 if lamp or _lit else 0.58
	_still = move_toward(_still, t if quiet else 0.0, dt)
	if quiet and _still >= t and not _greeted:
		_greeted = true
		_lit = true
		_flowers[0].flower(-1)
		SoundManager.play_narrative_chime()
		if not GameManager.has_story_flag(FRIEND):
			GameManager.set_story_flag(FRIEND)
			SaveSystem.save()
	var frame := Stag.GRAZE if not close or _greeted else Stag.LISTEN
	if _still > 0 and not _greeted:
		frame = Stag.CALL
	_deer.pose(dt, frame, -1 if dx > -1 else 1, 1.0 if _greeted else _still / t)
	var flee := 308 if _stage == "cedar_valley" else 186
	if ((_greeted or absf(dx) < flee) and not braking) or absf(dx) < 45 \
			or (close and _rider._is_attacking):
		_flight = 0
		_dust = 0.51


func _leap(dt: float, x: float) -> void:
	# Wait at the next landing so a slower skier can see which level
	# we took, especially where the glasshouse rises out of view.
	if _bound > 0 and _flight == 0 and _stage != "cedar_valley" and _rest[_bound].x > x + 114:
		_deer.pose(dt, Stag.LISTEN, 1, 0.75 if _lit else 0.0)
		return
	var start := _rest[_bound]
	var end := _rest[_bound + 1]
	var height := (140 if _stage == "cedar_valley" else 99) + absf(end.y - start.y) * 0.29
	var way := 1 if end.x > start.x else -1
	_flight = minf(1, _flight + dt * (498 if _stage == "cedar_valley" else 401) / absf(end.x - start.x))
	var t := _flight
	_deer.position = start.lerp(end, t) + Vector2.UP * (4 * t * (1 - t) * height)
	_deer.pose(dt, STRIDE[mini(int(t * STRIDE.size()), STRIDE.size() - 1)], way, 0.92 if _lit else 0.0)
	if t < 1:
		return
	_dust = 0.51
	_bound += 1
	_flight = 0
	if _lit:
		_flowers[_bound].flower(way)
		if _stage == "frost_hand":
			Patch.pack_drifts(get_parent(), start.x, end.x)


func _draw() -> void:
	for i in _bound + 1:
		var p := _rest[i]
		var print_color := Color("#ffc159") if _lit else Color("#3a5379ab")
		for x in [-21, 16]:
			draw_line(p + Vector2(x, -1), p + Vector2(x + 7, 1), print_color, 3.4, true)
			draw_line(p + Vector2(x, 3), p + Vector2(x + 6, 5), print_color, 2.3, true)
	if _dust > 0:
		var t := 1 - _dust / 0.51
		for i in 20:
			var p := _rest[_bound] + Vector2((t * 78 + 21) * sin(3.9 * i), -sin(PI * t) * (17 + 5 * (i % 9)))
			draw_circle(p, 3.3 - t, Color(0.93, 0.98, 1, (1 - t) * 0.89), true, -1, true)
