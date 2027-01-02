extends StaticBody2D

# A calf leaps out of the lens. Its wake is solid only behind its tail.
# The ordinary path and every step of the old switchback stay in place.
const Land := preload("res://scripts/patrol/Relief.gd")
const Snow := preload("res://scripts/systems/SnowCrossing.gd")
const Lake := preload("res://scripts/patrol/LakeSignal.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Bow := preload("res://scripts/effects/WhaleBow.gd")
const Needle := preload("res://scripts/patrol/NeedleLight.gd")
const CALL := "起跳引浪"
const LEAP := "踏浪起跳"
const HEIGHTS := {
	# Whistle, direction, low bank, high bank, earlier crossing.
	"lens_cell": [12110, 1, 13382, 13865, "colour_pass"],
	"mercury_bowl": [18072, -1, 16740, 16446, "moor_line"],
}
const REACH := 828.0
const EARLIEST := -389.0
const RIM := 94.0
const LIP := 417.0
var _rider: CharacterBody2D
var _sky: Bow
var _side := 1
var _lake := ""
var _mark := ""
var _rail := PackedVector2Array()
var _faces: Array[CollisionShape2D] = []
var _banks := PackedVector2Array()
var _early := false
var _seen := false
var _age := -1.0
var _aim := -1
var _aboard := false
var _last := Vector2.INF
var _clock := 0.0
var _spray := 0.0


static func memory(key: String) -> String:
	return "whale_leap_" + key


static func lay(room: Dictionary) -> void:
	if not HEIGHTS.has(room.id) or room.has("whistle"):
		return
	var pin := Land.foot(room.ground, HEIGHTS[room.id][0])
	room.whistle = pin
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(pin + Vector2.UP * 166)
	views.append(pin + Vector2(REACH * HEIGHTS[room.id][1], -220))
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("whistle"):
		return
	var wave := new()
	wave.name = "WhaleWake"
	wave.position = wing.route.whistle
	wave.z_index = -1
	wave._rider = wing.rider
	wave.process_physics_priority = wing.rider.process_physics_priority + 2
	wing.add_child(wave)
	wave._mount(wing, HEIGHTS[wing.route.id])


func _mount(wing, plan: Array) -> void:
	_side = plan[1]
	_lake = plan[4]
	_mark = memory(wing.route.id)
	_seen = GameManager.has_story_flag(_mark)
	for x: float in [plan[2], plan[3]]:
		for ledge: Dictionary in wing.route.decks:
			var rail: PackedVector2Array = ledge.surface
			if x >= rail[0].x and x <= rail[-1].x:
				_banks.append(Land.foot(rail, x) - position)
				break
	# Never aim for an empty space if a landing is moved.
	if _banks.size() != 2:
		push_error("Missing whale landing in " + wing.route.id)
		queue_free()
		return
	var knots := PackedVector2Array([Vector2(103,-62), Vector2(244,-88), Vector2(401,-92),
			Vector2(548,-82), Vector2(674,-95), Vector2(765,-124), Vector2(REACH,-141)])
	for i in knots.size():
		knots[i].x *= _side
	if _side < 0:
		knots.reverse()
	_rail.append(knots[0])
	Land.append_grade(_rail, knots)
	_faces = Snow.ice_faces(self, _rail)
	_sky = Bow.new()
	add_child(_sky)
	_sky.prepare(_rail, _side, REACH, GameManager.has_story_flag(Needle.EYE))


func survey_crossing(paper, key: String) -> void:
	for i in _faces.size():
		paper.add_ice_span(key, _faces[i], to_global(_rail[i]), to_global(_rail[i+1]))


func _front(length: float) -> void:
	for i in _faces.size():
		var ahead := maxf(absf(_rail[i].x), absf(_rail[i+1].x))
		var closed := length < ahead
		if closed != _faces[i].disabled:
			_faces[i].set_deferred("disabled", closed)


func _ground(foot: Vector2) -> bool:
	var snow := Land.foot(get_parent().ground, position.x + foot.x)
	return absf(position.y + foot.y - snow.y) < 12


func _on_wave(foot: Vector2) -> bool:
	return _age >= 0.0 and _rider.is_on_floor() and foot.x * _side > 90 \
			and foot.x * _side < REACH + 12 and absf(foot.y - Land.foot(_rail, foot.x).y) < 10


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	var x := foot.x * _side
	visible = x > -1640 and x < REACH + 1840
	if not live or not visible:
		_aboard = false
		_aim = -1
		if _age >= 0:
			_front(0)
		_age = -1.0
		_spray = 0.0
	if not visible:
		_last = foot
		return
	_clock = fposmod(_clock + dt, TAU * 4)
	_spray = maxf(0, _spray - dt * 1.16)
	_early = _sky.paired or Lake.complete(_lake) or Lake.complete("undertone") or Gifts.active(Gifts.FLOAT_RING)
	if live:
		_ride(dt, foot, x)
	var crest := clampf(_age * 1090.0, 0, REACH)
	_sky.leap(_clock, _age, crest, _early, _spray, _seen, x)
	_last = foot


func _ride(dt: float, foot: Vector2, x: float) -> void:
	var lesson = get_parent().world.lesson
	var push := _side * Input.get_axis("move_left", "move_right")
	if _age < 0.0:
		var start := _last.x * _side
		if _rider.is_on_floor() and _ground(foot) and not lesson.knows(CALL):
			if push < -0.1 and x > 0 and x < 330:
				lesson.suggest(self, "brake", "停下折回")
			elif push >= -0.1 and x >= EARLIEST and x <= RIM:
				lesson.suggest(self, "jump", CALL)
		if _rider.snow_takeoff and push >= -0.1 and _ground(_last) and start >= EARLIEST and start <= RIM:
			lesson.learned(CALL)
			_age = 0.0
			# An early call needs enough speed to meet the rising ice.
			var speed := clampf(354.0 - start, 478, 663)
			_rider.launch_from_sling(Vector2(_side * speed, -521))
			SoundManager.play_clasp()
		return
	_age += dt
	if _age - dt < REACH / 1090.0:
		_front(_age * 1090.0)
	var on_wave := _on_wave(foot)
	if on_wave and push >= -0.1 and x >= LIP:
		lesson.suggest(self, "jump", LEAP)
	if _aboard and _rider.snow_takeoff and push >= -0.1 and _last.x * _side >= LIP:
		lesson.learned(LEAP)
		_aim = 1 if _early and not _rider._brake_held else 0
		_spray = 1.0
		var dist := _banks[_aim] - foot
		var span := clampf(absf(dist.x) / 546.0, 0.94, 2.32)
		_rider.launch_from_sling(dist / span + Vector2.UP * _rider.gravity * (span + dt) * 0.5)
		SoundManager.play_home_bell(_aim == 1)
	_aboard = on_wave
	if not _rider.is_on_floor():
		_rider.ease_descent(595)
		return
	if on_wave:
		return
	if _aim >= 0 and foot.distance_to(_banks[_aim]) < 138:
		if _aim == 1:
			# Leave room to see the lens or the pass. A held direction
			# glides straight through, a neutral stick settles on the shelf.
			_rider.velocity.x = clampf(_rider.velocity.x, -144, 144) if push > 0.1 else 0.0
			_rider.hold_at_station()
		else:
			_rider.warm_runners()
		if not _seen:
			_seen = true
			GameManager.set_story_flag(_mark)
			SaveSystem.save_trail_mark(_mark)
	_aim = -1
	_age = -1.0
	_front(0)
