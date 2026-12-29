extends Node2D

# These are distant sightings, never actors: they cannot trip a lift, an
# interaction or a checkpoint. Their snow line comes from the playable bed.
const Mentor := preload("res://scripts/systems/HomewardMentor.gd")
const Contour := preload("res://scripts/systems/RidgeContour.gd")
const Powder := preload("res://scripts/player/RiderVfx.gd")
const Hem := preload("res://scripts/player/NorthScarf.gd")
enum Pass { POST, CAMP, SADDLE, WELL }
const MEMORY := ["post_departure", "melt_ski_tracks", "wind_look_back", "well_red_thread"]
const DURATION := [1.52, 2.76, 1.72, 4.8]

var _pass: Pass
var _rider: CharacterBody2D
var _edge := PackedVector2Array()
var _landing := PackedVector2Array()
var _skier: Mentor
var _start := 0.0
var _age := -1.0
var _spray := 0.0

static func install(map: Node2D, location: Pass) -> void:
	if GameManager.has_story_flag("final_boss_defeated") or GameManager.has_story_flag("mentor_unmasked") \
			or GameManager.has_story_flag(MEMORY[location]):
		return
	var trace := new()
	trace.name = "EarlyTracks"
	trace._pass = location
	trace._rider = map.get_node("Player")
	map.add_child(trace)

func _physics_process(delta: float) -> void:
	if _age < 0:
		if not is_instance_valid(_rider) or _rider._is_dead or _rider.is_traversing_depth():
			return
		if not _in_sight(_rider.position):
			return
		_begin()
	_age += delta
	var life: float = DURATION[_pass]
	if _age >= life:
		queue_free()
		return
	modulate.a = smoothstep(0.0, 0.16, _age) * (1.0 - smoothstep(life * 0.64, life, _age))
	match _pass:
		Pass.POST, Pass.SADDLE: _glide(delta)
		Pass.CAMP: _powder(delta)
		Pass.WELL: queue_redraw()

func _in_sight(at: Vector2) -> bool:
	match _pass:
		Pass.POST:
			# Wait until she has actually disembarked from the western hoist.
			return at.x >= 5832 and at.x <= 6080 and (at.y < 440 or (at.y > 632 and at.y < 928))
		Pass.CAMP: return at.x >= 602 and at.x <= 845 and at.y > 648 and at.y < 918
		Pass.SADDLE: return at.x >= 1150 and at.x <= 1350 and at.y > 90 and at.y < 848
		Pass.WELL: return absf(at.x - 3378) < 155 and absf(at.y - 766) < 68
	return false

func _begin() -> void:
	_age = 0
	GameManager.set_story_flag(MEMORY[_pass])
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _pass == Pass.WELL:
		# The headframe stays still even while the cage is down the shaft.
		position = Vector2(3387, 715)
		z_index = 1
		var answer := create_tween()
		answer.tween_interval(0.32)
		answer.tween_callback(SoundManager.play_pipe_note.bind(60))
		answer.tween_interval(0.23)
		answer.tween_callback(SoundManager.play_pipe_note.bind(55))
		return
	if _pass == Pass.CAMP:
		_survey($"../GlacierMoraine/Col")
		return
	_skier = Mentor.new()
	_skier.red_scarf = true
	_skier._wear_skis = true
	_skier.scale = Vector2.ONE * 0.75
	_skier.modulate = Color(0.79, 0.86, 0.96, 0.88)
	add_child(_skier)
	if _pass == Pass.POST:
		_start = _rider.position.x + 158
		if _rider.position.y < 440:
			var deck: Rect2 = $"../PostViaduct".DECKS[0]
			_edge = PackedVector2Array([$"../PostViaduct".position + deck.position,
				$"../PostViaduct".position + Vector2(deck.end.x, deck.position.y)])
		else:
			_survey($"../EntryValleyTerrain/PostRoadSnowBed/Collision")
	else:
		_start = 1410
		if _rider.position.y < 450:
			var upper := $"../HighCorridor"
			_edge = upper.transform * upper.profile
			_landing = _edge
		else:
			_survey($"../WindSaddle/Col")
			var gallery := $"../TrenchGallery"
			_landing = gallery.transform * gallery.profile

func _survey(col: CollisionPolygon2D) -> void:
	_edge = col.global_transform * col.polygon.slice(0, -2)

func _height(x: float) -> float:
	return Contour.height_at(_edge, x)

func _glide_x(t: float) -> float:
	var travel := t * (124 + 150 * t) if _pass == Pass.SADDLE else t * (178 + 52 * t)
	return minf(_edge[-1].x - 15, _start + travel)

func _glide(delta: float) -> void:
	const LOOK := 0.42
	const PUSH := 0.28
	var crest := _pass == Pass.SADDLE
	var run := maxf(0.0, _age - LOOK) if crest else _age
	var x := _glide_x(run)
	var pitch := atan2(_height(x + 12) - _height(x - 12), 24)
	_skier.position = Vector2(x, _height(x))
	_skier.rotation = pitch
	if crest:
		_skier.scale.x = 0.75 - 0.32 * (1.0 - smoothstep(0, 0.14, absf(_age - LOOK)))
		if run == 0:
			_skier.facing = -1.0
			_skier.pose = Mentor.Pose.GOGGLES
			return
	_skier.facing = 1.0
	_skier.pose = Mentor.Pose.PUSH if run < 0.22 else Mentor.Pose.GLIDE
	if crest and run > PUSH:
		# Once airborne, follow the chord to the gallery, not the gully underneath it.
		var end: float = DURATION[Pass.SADDLE] - LOOK
		var air := inverse_lerp(PUSH, end, run)
		var lip := _height(_glide_x(PUSH))
		var landing := Contour.height_at(_landing, _glide_x(end))
		_skier.pose = Mentor.Pose.LEAP
		_skier.position.y = lerpf(lip, landing, air) - 260 * air * (1.0 - air)
		_skier.rotation = lerpf(-0.18, 0.12, air)
		return
	if run > 0.65:
		_skier.pose = Mentor.Pose.TUCK
	_mist(delta, x, -1.0, pitch)

func _mist(delta: float, x: float, drift: float, pitch: float) -> void:
	_spray -= delta
	if _spray <= 0.0 and TrailOptions.values.snow and modulate.a > 0.3:
		_spray = 0.095
		Powder.snow_plume(self, Vector2(x, _height(x)), 0.57 if _pass == Pass.CAMP else 0.36,
				false, drift, pitch, _pass == Pass.CAMP, true)

func _powder(delta: float) -> void:
	# The second spray moves back up the very same grooves, with no skier.
	var reverse := _age > 1.05
	var t := (_age - 1.05) / 0.62 if reverse else _age / 0.84
	if t < 1:
		var x := lerpf(1050, 774, t) if reverse else lerpf(704, 1050, t)
		_mist(delta, x, 1.0 if reverse else -1.0, atan2(_height(x + 12) - _height(x - 12), 24))
	queue_redraw()

func _draw() -> void:
	if _age < 0:
		return
	if _pass == Pass.WELL:
		draw_set_transform(Vector2.ZERO, 1.25 + 0.18 * sin(_age * 4.8), Vector2.ONE * 0.43)
		Hem.paint_hem(self, Vector2.ZERO, _age * 6, 0.58, 0.46)
	elif _pass == Pass.CAMP:
		var reach := lerpf(704, 1050, minf(1.0, _age / 0.84))
		for lane in [3.0, 8.0]:
			var cut := PackedVector2Array()
			var shade := PackedColorArray()
			var light := PackedColorArray()
			for x in range(704, int(reach), 8):
				var alpha := smoothstep(704, 772, x) * (1.0 - smoothstep(reach - 50, reach, x))
				cut.append(Vector2(x, _height(x) + lane + sin(x * 0.041) * 0.85))
				shade.append(Color(0.14, 0.28, 0.48, 0.52 * alpha))
				light.append(Color(0.96, 1, 1, 0.8 * alpha))
			if cut.size() < 2: return
			draw_polyline_colors(cut, shade, 1.8, true)
			draw_polyline_colors(Transform2D(0, Vector2.DOWN * 1.3) * cut, light, 1.2, true)
