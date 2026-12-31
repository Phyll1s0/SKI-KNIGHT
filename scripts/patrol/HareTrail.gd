extends Node2D

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Hare := preload("res://scripts/effects/AlpineHare.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const FOUND := Gifts.HARE_FOUND
const HOME := Gifts.HARE_HOME

var _rider: CharacterBody2D
var _lake := false
var _bridge: PackedVector2Array
var _loft: PackedVector2Array
var _kit: Hare
var _doe: Hare
var _route: PackedVector2Array
var _turn: int
var _stop := 0
var _next := 0
var _leap := 0.0
var _calm := 0.0
var _hinted := false
var _lit := false


static func lay(room: Dictionary) -> void:
	if room.has("hare_run"):
		return
	match room.id:
		"night_green":
			room.hare_run = Land.shelf_at(room, Span.TIMBER, [
				8340,573, 8540,546, 8790,541, 9160,564, 9400,583, 9610,618])
		"lantern_tarn":
			# A second try from the lake bed, below the eastern arch.
			room.hare_run = Land.shelf_at(room, Span.ICEBOW, [
				5920,1049, 6170,1040, 6400,1038, 6610,1012, 6790,1015])
			# Seat the old arch on this lower shelf, not on the lake below.
			room.decks.push_front(room.decks.pop_back())
		_:
			return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	views.append(room.hare_run[1])
	if room.id == "night_green":
		# Track the turning hare above the deepest part of the bowl.
		views.append(Land.foot(room.hare_run, 9080))
	room.vistas = views


static func dress(wing) -> void:
	if not wing.route.has("hare_run"):
		return
	var trail := new()
	trail._rider = wing.rider
	trail._lake = wing.route.id == "lantern_tarn"
	trail._loft = wing.route.hare_run
	trail._bridge = wing.route.sections[1 if trail._lake else 2].bridge
	wing.add_child(trail)
	trail._stage(wing.ground)


func _stage(snow: PackedVector2Array) -> void:
	if GameManager.has_story_flag(HOME):
		_pack_snow()
	if _lake:
		var shore := Land.foot(snow, 7540)
		Timber.plant(self, Timber.PINE, shore + Vector2(106, 22), 194, -5)
		_doe = Hare.new()
		_doe.position = shore
		_doe.scale = Vector2(-1.1, 1.1)
		add_child(_doe)
		if not GameManager.has_story_flag(FOUND):
			return
		_route.append(Land.foot(snow, 3760))
		_trace(_bridge, [4140, 4390, 4660, 4960, 5260, 5560, 5860, 6150, 6440])
		_turn = _route.size() - 1
		_trace(_bridge, [6690, 6950])
		_trace(snow, [7210, 7484])
	else:
		Timber.plant(self, Timber.LANTERN, Land.foot(_loft, 8480), 84)
		if GameManager.has_story_flag(FOUND):
			set_physics_process(false)
			return
		_route.append(Land.foot(snow, 7750))
		_trace(_bridge, [7880, 8180, 8500, 8820, 9130, 9460, 9650])
		_turn = _route.size() - 1
		_trace(_loft, [9340, 9080, 8810, 8590])
	_kit = Hare.new()
	_kit.scale = Vector2.ONE * 0.85
	add_child(_kit)
	if GameManager.has_story_flag(HOME):
		_stop = _route.size() - 1
		_next = _stop
	_kit.position = _route[_next]


func _trace(bed: PackedVector2Array, points: Array) -> void:
	for x in points:
		_route.append(Land.foot(bed, x))


# Pack the two slow drifts under each bridge. Reuse their original shape
# so surface contact, art and the live survey change together.
func _pack_snow() -> void:
	for x in ([4962, 6063] if _lake else [7310, 9088]):
		var foot := to_global(Land.foot(get_parent().ground, x))
		for patch: Patch in _rider.snow_patches:
			if patch.kind == Patch.POWDER and patch.touches(foot):
				patch.kind = Patch.TRACK
				patch.queue_redraw()
				break


func _on(foot: Vector2, bed: PackedVector2Array) -> bool:
	return _rider.is_on_floor() and foot.x >= bed[0].x and foot.x <= bed[-1].x \
			and absf(foot.y - Land.foot(bed, foot.x).y) < 14


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth() \
			or _rider.aboard_balloon or SceneManager.is_world_input_blocked():
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	if _next >= _stop and (foot.x < (2540 if _lake else 6150) or foot.x > (9000 if _lake else 11000)):
		return
	if _doe:
		_doe.pose(dt, -1, -1, not GameManager.has_story_flag(HOME))
	if not _kit:
		if not _hinted and foot.distance_to(_doe.position) < 150 and _rider._brake_held:
			_hinted = true
			_tell("它在等谁？起铃坪的高桥上有一串小脚印。")
		return
	var done := GameManager.has_story_flag(HOME if _lake else FOUND)
	if _next < _route.size() - 1:
		_lead(foot)
		_bound(dt, foot)
		if _lake and _next == _route.size() - 1:
			_finish(HOME, "两座桥下的松雪，已踩出一条快道。")
			_pack_snow()
	else:
		_kit.pose(dt, 1, -1, not _lake)
		if not _lake and not done:
			_settle(dt, foot)
	var shine: bool = not done and _rider._brake_held and _rider.is_on_floor() and Gifts.active(Gifts.LAMP)
	if shine != _lit:
		_lit = shine
		queue_redraw()

# Remember the skier's lead through fast crests. A fall never cancels the
# last meeting, and skating beneath an arch cannot stand in for riding it.
func _lead(foot: Vector2) -> void:
	if _stop == 0 and foot.distance_to(_route[0]) < 420:
		_stop = 2
		SoundManager.play_pipe(0)
	if _on(foot, _bridge):
		var turn := 6280 if _lake else 9240
		_stop = maxi(_stop, _turn if foot.x < turn else _route.size() - 1)
	if not _lake and _on(foot, _loft):
		_stop = _route.size() - 1


func _bound(dt: float, foot: Vector2) -> void:
	if _next >= _stop:
		_kit.pose(dt, -1 if foot.x < _kit.position.x else 1, -1, true)
		return
	var a := _route[_next]
	var b := _route[_next + 1]
	var height := 47.0 + absf(b.y - a.y) * 0.44
	_leap = minf(1, _leap + dt / sqrt(8.0 * height / 2010.0))
	_kit.position = a.lerp(b, _leap) + Vector2.UP * (4 * height * _leap * (1 - _leap))
	_kit.pose(dt, signf(b.x - a.x), _leap)
	if _leap >= 1:
		_leap = 0
		_next += 1


func _settle(dt: float, foot: Vector2) -> void:
	var close := absf(foot.x - _kit.position.x) < (225 if _lit else 132)
	if not _on(foot, _loft) or not close:
		_calm = 0
		return
	if not _hinted and not _rider._brake_held:
		_hinted = true
		_tell("它有些怕人。在它身边刹住，等一会儿。")
	if not _rider._brake_held or absf(_rider.velocity.x) > 25:
		_calm = 0
		return
	_calm += dt
	if _calm >= 0.34:
		_finish(FOUND, "它愿意跟你走了。带它过望月湖肩的桥。")


func _finish(flag: String, message: String) -> void:
	GameManager.set_story_flag(flag)
	SoundManager.play_clasp()
	_tell(message)
	SaveSystem.save()


func _tell(message: String) -> void:
	var hud: Node = get_parent().world.get_node_or_null("HUD")
	if hud:
		hud.show_echo(message, "雪中足迹")


func _draw() -> void:
	if not _lit or GameManager.has_story_flag(HOME):
		return
	for toe in _route:
		for side in [-1, 1]:
			var track: Vector2 = toe + Vector2(side * 5, -8 + side * 2)
			draw_circle(track, 7, Color(1, 0.68, 0.13, 0.27))
			draw_line(track, track + Vector2(0, -5), Color("#ffdd94"), 4, true)
