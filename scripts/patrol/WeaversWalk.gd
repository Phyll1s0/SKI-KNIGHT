extends Node2D

# A loom shows the last row of the next design. Finish the local work
# to let it down, then ski under the hem. An animal seen earlier can
# leave the cloth and break a longer trail through the next drift.
const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Tale := preload("res://scripts/patrol/TrailMotif.gd")
const Chart := preload("res://scripts/effects/StarChart.gd")
const Brocade := preload("res://scripts/effects/WovenPanel.gd")
const Stag := preload("res://scripts/effects/CopperStag.gd")
const Trout := preload("res://scripts/effects/ArcticChar.gd")
const Crane := preload("res://scripts/effects/CraneKite.gd")
const Fox := preload("res://scripts/effects/RedFox.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const LOOMS := {
	"dyer_hall": [12270, Chart.FISH, "red_bobbin"],
	"bright_loom": [13175, Chart.STAG, "ready_loom"],
	"fray_cliff": [11912, Chart.CRANE, "braid_weft"],
	"knot_row": [19285, Tale.FOX, "strung_warp"],
}
const PARADE := [
	[13680, Chart.STAG], [14160, Chart.FISH], [14640, Chart.CRANE], [15120, Tale.FOX]
]
const ENTRY := 288.0
var _rider: CharacterBody2D
var _bed: PackedVector2Array
var _cloth := Brocade.new()
var _at: Vector2
var _pattern: int
var _service: String
var _awake := false
var _seen := false
var _camp := false
var _last := Vector2.INF
var _guest: Node2D
var _time := -1.0
var _side := 1
var _spent := false


static func lay(room: Dictionary) -> void:
	if room.has("embroidery"):
		return
	var posts: Array = []
	if LOOMS.has(room.id):
		posts.append(LOOMS[room.id])
	elif room.id == "camp_cloth":
		for row: Array in PARADE:
			posts.append([row[0], row[1], "woven_shelter"])
	if posts.is_empty():
		return
	var views: PackedVector2Array = room.get("vistas", PackedVector2Array())
	for row: Array in posts:
		views.append(Land.foot(room.ground, row[0]) + Vector2.UP * (ENTRY + 16))
	room.embroidery = posts
	room.vistas = views


static func dress(wing) -> void:
	for row: Array in wing.route.get("embroidery", []):
		var loom := new()
		loom.name = "WeaversWalk" + str(row[1])
		loom.z_index = -5
		loom._bed = wing.ground
		loom._rider = wing.rider
		loom._camp = wing.route.id == "camp_cloth"
		loom.process_physics_priority = wing.rider.process_physics_priority + 3
		wing.add_child(loom)
		loom._hang(row)


func _hang(plan: Array) -> void:
	_at = Land.foot(_bed, plan[0])
	_pattern = plan[1]
	_service = plan[2]
	_read_thread()
	add_child(_cloth)
	_cloth.position = _at + Vector2.UP * ENTRY
	var feet := PackedVector2Array()
	for side in [-1, 1]:
		var x: float = _at.x + (Brocade.WIDTH / 2 + 34) * side
		feet.append(Land.foot(_bed, x) + Vector2.DOWN * 26 - _cloth.position)
	_cloth.hang(_pattern, feet, _length())
	GameManager.story_flag_changed.connect(_retie)


func _length() -> float:
	if _awake:
		return 1.0
	return 0.63 if _seen else 0.32


func _retie(_flag: String, _active: bool) -> void:
	_read_thread()


func _read_thread() -> void:
	_awake = GameManager.has_story_flag(_service)
	_seen = Tale.recalled(_pattern)


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider):
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	var gap := foot - _at
	var moved := foot.distance_squared_to(_last) > 150 * 150
	_last = foot
	visible = absf(gap.x) < 2100 and absf(gap.y) < 1024
	if not visible:
		_spent = false
		if _time >= 0:
			_finish()
		return
	# Pass the nearer upright by a ski length before catching the hem
	# again. The drift can be approached from either side.
	if absf(gap.x) > 358:
		_spent = false
	var glow := _time > 0 and _time < 0.57
	var swing := _side * (1.0 - smoothstep(0, 0.86, _time)) if _time >= 0 else 0.0
	if absf(gap.x) < 1140:
		_cloth.pull(dt, _length(), float(_awake), swing, float(glow))
	var passable := absf(gap.x) < 89 and absf(gap.y) < (205 if _camp else 96)
	if passable and not moved and _awake and not _spent and _rider.can_take_trail_action():
		var direction := Input.get_axis("move_left", "move_right")
		if _rider.velocity.x * direction > 128 and not Input.is_action_pressed("brake"):
			_begin(int(signf(_rider.velocity.x)))
	if _time >= 0:
		_time += dt
		if _time > 2.45 or moved:
			_finish()
			return
		if _seen and _guest:
			_bound(dt)
		queue_redraw()


func _finish() -> void:
	_time = -1
	if _guest:
		_guest.hide()
	queue_redraw()


func _begin(way: int) -> void:
	_side = way
	_spent = true
	_time = 0
	if not _camp:
		_rider.warm_runners()
		SoundManager.play_clasp()
	if not _seen:
		return
	if not _camp:
		var end := _at.x + way * 1360
		Patch.pack_drifts(get_parent(), minf(_at.x, end)-170, maxf(_at.x, end)+170)
	if not _guest:
		match _pattern:
			Chart.STAG:
				_guest = Stag.new()
			Chart.FISH:
				var trout := Trout.new()
				trout.golden = true
				_guest = trout
			Chart.CRANE:
				_guest = Crane.new()
			Tale.FOX:
				_guest = Fox.new()
		_guest.z_index = 4
		add_child(_guest)
	_guest.show()


func _bound(dt: float) -> void:
	var t := _time
	var stretch := 0.36 if _camp else 1.0
	var x := _at.x + _side * t * 633 * stretch
	var p := Land.foot(_bed, x)
	var start := 1.0 - smoothstep(0.0, 0.52, t)
	var shine := smoothstep(0.0, 0.14, t) * (1.0 - smoothstep(1.74, 2.45, t))
	_guest.modulate = Color(1.36, 1.2, 0.97, shine)
	match _pattern:
		Chart.STAG:
			_guest.position = p + Vector2.UP * (152 * start + 87 * absf(sin(t * 5.0)))
			_guest.pose(dt, int(t * 14.0) % 8, _side, 1.0)
		Chart.FISH:
			p.y -= 41 + 107 * start + 143 * absf(sin(t * 4.7))
			_guest.swim(p, _side, t * 29.0, -sin(t * 9.4) * 0.6, 0.0)
		Chart.CRANE:
			p.y -= 138 + 37 * sin(t * 5.2) + 54 * (1.0 - start)
			_guest.glide(p, _side, t * 6.4, -0.06, 1)
		Tale.FOX:
			p.y -= 139 * start + 52 * absf(sin(t * 8.6))
			_guest.pose(p, int(18 * t) % 8, _side, 0.0, 1.35)


func _draw() -> void:
	if _time < 0:
		return
	var centre := _at + Vector2.UP * 82
	var away := _guest.position if _guest and _guest.visible else centre + Vector2(_time * _side * 428, -52)
	for i in 30:
		var t := fposmod(_time * 1.27 + i * 0.618, 1.0)
		var colour := Color(1,0.78,0.24, sin(t * PI) * (1.0 - smoothstep(1.67, 2.45, _time)))
		var p := centre.lerp(away, 1.0 - 0.58 * t)
		p += Vector2(_side * (16 * i - 231) * t, 39 * sin(i * 2.8 + t * 4.5))
		Wash.glow(self, p, Vector2(31, 19), Color(colour, 0.31 * colour.a))
		draw_line(p, p - Vector2(10 * _side, 3 * sin(t * 6)), colour, 2.3, true)
