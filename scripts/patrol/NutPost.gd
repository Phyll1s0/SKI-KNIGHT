extends Node2D

# The pine on the approach fills the basket below the bridge. Jump
# with it from below, or work the brake on the bridge itself. Once
# one hollow has a winter store, its neighbours can lend a spare.
const Land := preload("res://scripts/patrol/Relief.gd")
const Rig := preload("res://scripts/effects/HazelPulley.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const POSTS := {"pink_pitch": 1, "frost_hand": 1, "sun_tree": -1}
const DROP := "斩下松果"
const LIFT := "长跳斩果"
const SKIP := "借篮上桥"
const REEL := "提起松果"
const CALL := "松针扣唤松鼠"
const MARK := "hazel_post_"
var _rider: CharacterBody2D
var _line: PackedVector2Array
var _rig := Rig.new()
var _last := Vector2.INF
var _height := 0.0
var _toss := 0.0
var _clock := 0.0
var _side := 1
var _mark := ""
var _age := -1.0
var _ready_basket := false
var _own := false
var _hold := 0.0
var _wax: Patch


static func hang(wing, tree: float, reach: float):
	if not POSTS.has(wing.route.id):
		return null
	var side: int = POSTS[wing.route.id]
	var x := tree + reach * side
	for deck in wing.route.decks:
		var rail: PackedVector2Array = deck.surface
		var sill := x + side * 222
		if minf(sill, x) <= rail[0].x or maxf(sill, x) >= rail[-1].x:
			continue
		var post := new()
		post.name = "NutPost"
		post.z_index = -1
		post._rider = wing.rider
		post._line = rail
		post._side = side
		post.position = Land.foot(rail, x)
		post._height = Land.foot(wing.ground, x).y - post.position.y
		post._mark = MARK + wing.route.id
		post.process_physics_priority = wing.rider.process_physics_priority + 2
		wing.add_child(post)
		post._dress(Land.foot(rail, sill) - post.position)
		return post
	return null


func _dress(sill: Vector2) -> void:
	_own = GameManager.has_story_flag(_mark)
	for key in POSTS:
		if GameManager.has_story_flag(MARK + key):
			_ready_basket = true
	var angle := (Land.foot(_line, position.x + 44) - Land.foot(_line, position.x - 44)).angle()
	add_child(_rig)
	_rig.mount(_side, _height, sill, angle)
	_rig.turn(0.0, -1.0, _ready_basket)
	if _own:
		_lay_track()


func _lay_track() -> void:
	# Leave the converging ends open. A trace of resin under the bridge
	# must not pull a skier on the valley floor into the fast lane.
	var x := (_line[0].x + _line[-1].x) * 0.5
	_wax = Patch.place(get_parent(), _rider, _line, x, _line[-1].x - _line[0].x - 440, Patch.TRACK, true)
	_wax.modulate = Color("#f1e5c398")


func offer(foot: Vector2, high: bool) -> void:
	if not _ready_basket and _age < 0 and foot.x * _side < 88 and absf(foot.y) < 235:
		if high and foot.y > 92:
			get_parent().world.lesson.suggest(self, "jump", LIFT)
		else:
			get_parent().world.lesson.suggest(self, "attack", DROP)


func receive(side: int) -> bool:
	if side != _side:
		return false
	_ready_basket = true
	get_parent().world.lesson.learned(DROP)
	get_parent().world.lesson.learned(LIFT)
	return true


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var live: bool = _rider.can_link_trail_action(_last, foot)
	var start := _last
	_last = foot
	if not live:
		_hold = 0.0
		_toss = 0.0
		return
	if _toss > 0:
		_toss = 0.0 if _rider.is_on_floor() else maxf(_toss - dt, 0.0)
		if _toss > 0:
			_rider.ease_descent(541)
	if absf(foot.x) > 1340 and _age < 0:
		return
	_clock = fposmod(_clock + dt, TAU * 4)
	if _age >= 0:
		_age += dt
		if _age >= Rig.HAUL:
			_age = -1.0
			_ready_basket = true
	else:
		_work(foot, start, dt)
	_rig.turn(_clock, _age, _ready_basket)


func _work(foot: Vector2, start: Vector2, dt: float) -> void:
	var jump: bool = _rider.snow_takeoff and _rider.velocity.y < -10
	if absf(foot.x) > 395 or (not _rider.is_on_floor() and not jump):
		_hold = 0.0
		return
	var p := start if jump else foot
	var x := p.x + position.x
	var low := absf(p.y + position.y - Land.foot(get_parent().ground, x).y) < 19
	var high := absf(p.y + position.y - Land.foot(_line, x).y) < 19
	var near := absf(p.x) < 125 or p.x * _rider.velocity.x < 0
	if not _ready_basket:
		if (low or high) and near and SnowOathManager.is_equipped("pine_spur"):
			get_parent().world.lesson.suggest(self, "brake", CALL)
			if absf(foot.x) < 156 and _rider._brake_held and not jump:
				_hold += dt
				if _hold >= 0.09:
					_ready_basket = true
					get_parent().world.lesson.learned(CALL)
					SoundManager.play_clasp()
				return
		_hold = 0.0
		return
	if near and (low or high):
		get_parent().world.lesson.suggest(self, "jump" if low else "brake", SKIP if low else REEL)
	if low and jump and absf(p.x) <= 138:
		# Pay exactly for the local change of elevation, then leave lateral
		# control with the player and allow ordinary jumps on the deck.
		var dy := p.y + 109
		var speed := sqrt(2.0 * _rider.gravity * dy)
		_rider.launch_from_sling(Vector2(_carry(foot.x, speed), -speed))
		_toss = 2.2
		_start(SKIP)
	elif high and not jump and _rider._brake_held and absf(p.x) < 124:
		_start(REEL)


# A fast return can sail past the short end and fall straight back under
# the arch. Leave a landing before that lip, even on a descending plank.
func _carry(x: float, lift: float) -> float:
	var speed: float = _rider.velocity.x
	var way := signf(speed)
	var rim := _line[0] if way < 0 else _line[-1]
	var landing := rim.x - way * 173
	var drop := maxf(0, 109 + Land.foot(_line, landing).y - position.y)
	var span: float = lift / _rider.gravity + sqrt(2.0 * drop / _rider.gravity) + 0.095
	return way * minf(absf(speed), absf(landing - position.x - x) / span)


func _start(cue: String) -> void:
	_age = 0.0
	_ready_basket = false
	get_parent().world.lesson.learned(cue)
	SoundManager.play_clasp()
	if not _own:
		_own = true
		_lay_track()
		GameManager.set_story_flag(_mark)
		SaveSystem.save_trail_mark(_mark)
