extends Node2D

const Hare := preload("res://scripts/effects/AlpineHare.gd")
const Wash := preload("res://scripts/effects/ReflectedLight.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Lights := preload("res://scripts/patrol/LanternFlight.gd")
# The kit takes the arch. The doe cuts a path in the loose snow below it.
const LOWER := [18190, 18478, 18742, 19065, 19320, 19624, 19902, 20270, 20600]
const UPPER := [18111, 18469, 18788, 19104, 19433, 19779, 20172, 20411, 20671]

var _rider: CharacterBody2D
var _hares: Array[Hare] = []
var _tracks: Array[PackedVector2Array] = []
var _step := Vector2i.ZERO
var _phase := Vector2.ZERO
var _bright := false
var _won := false


static func dress(wing) -> void:
	if wing.route.id != "lantern_tarn":
		return
	var family := new()
	family._rider = wing.rider
	family.z_index = -1
	family.name = "HareRace"
	wing.add_child(family)
	for path in [LOWER, UPPER]:
		var stops := PackedVector2Array()
		for x in path:
			var bed: PackedVector2Array = wing.route.sections[5].bridge \
					if path == UPPER and x > 18400 and x < 20240 else wing.ground
			stops.append(Land.foot(bed, x))
		family._tracks.append(stops)
		var hare := Hare.new()
		hare.position = stops[0]
		hare.scale = Vector2.ONE * (0.88 if path == UPPER else 1.15)
		family._hares.append(hare)
		family.add_child(hare)
	family.hide()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(_rider) or not _rider.can_take_trail_action():
		return
	var foot := to_local(_rider.global_position) + Vector2.DOWN * 24
	visible = foot.x > 17040 and foot.x < 21880 and GameManager.has_story_flag(Gifts.HARE_HOME)
	if not visible:
		return
	_bright = GameManager.has_story_flag(Lights.LAKE)
	for i in 2:
		var lane := _tracks[i]
		var next := _step[i] + 1
		var from := lane[_step[i]]
		if next == lane.size() or (_phase[i] == 0.0 and from.x > foot.x + 283):
			_hares[i].pose(dt, signf(foot.x - from.x) if foot.x != from.x else 1.0, -1, true)
			continue
		var to := lane[next]
		var height := (83 if i else 52) + 0.31 * absf(to.y - from.y)
		_phase[i] = minf(1, _phase[i] + dt * (2.04 if i else 1.81))
		var t := _phase[i]
		_hares[i].position = from.lerp(to, t) + Vector2.UP * (4 * height * t * (1 - t))
		_hares[i].pose(dt, 1, t)
		if t >= 1:
			_phase[i] = 0
			_step[i] += 1
			if i == 0 and next == 1:
				Patch.pack_drifts(get_parent(), 18800, 19400)
	if not _won and _rider.is_on_floor() and foot.x >= 18750 and foot.x <= 19960:
		var bridge: PackedVector2Array = get_parent().route.sections[5].bridge
		if absf(foot.y - Land.foot(bridge, foot.x).y) < 8 and _rider.velocity.x > 270:
			_won = true
			_rider.warm_runners()
			SoundManager.play_clasp()
	queue_redraw()


func _draw() -> void:
	for i in 2:
		if _bright or (i == 1 and _won):
			Wash.glow(self, _hares[i].position + Vector2.UP * 16, Vector2(65, 54), Color(1, 0.69, 0.18, 0.52))
		for j in _step[i]:
			var at := _tracks[i][j]
			for side in [-1, 1]:
				var p := at + Vector2(4 * side, 1 - 2 * side)
				draw_line(p, p + Vector2(-3, -2), Color("#ffe79c") if _bright else Color("#7e8cb7"), 3.4, true)
