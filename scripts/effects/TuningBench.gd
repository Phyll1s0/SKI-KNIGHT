extends Sprite2D

# The left-hand vise and blue saddle stay at the find. The same loose
# tool taps both prongs or aligns two stars, then leaves with the skier.
const SHEET := preload("res://assets/generated/foregrounds/tuning_tools.png")
const Relics := preload("res://scripts/systems/TrailRelics.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const FORKS := Rect2(78, 1, 466, 705)
const SIGHT := Rect2(670, 1, 584, 706)
const VISE := Rect2(15, 815, 572, 411)
const SADDLE := Rect2(643, 798, 589, 427)
const HEIGHTS := {"foundry_test_note": 136.0, "focus_halo": 151.0}
const MOUNTS := {"chime_tongue": 105.0, "moon_vernier": 99.0}
const STRIKE := 0.32

var _bell: bool
var _fixture: Sprite2D
var _tested := false
var _elapsed := 2.0
var _point: Vector2
var _hand: Vector2
var _rider: CharacterBody2D
var _piece: Sprite2D


static func _art(host: Node2D, cut: Rect2, foot: Vector2, height: float) -> Sprite2D:
	var figure := Sprite2D.new()
	figure.texture = SHEET
	figure.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	figure.centered = false
	figure.region_enabled = true
	figure.region_filter_clip_enabled = true
	figure.region_rect = cut
	figure.offset = cut.position - foot
	figure.scale = Vector2.ONE * height / cut.size.y
	figure.position.y = 3.0
	host.add_child(figure)
	return figure


static func cradle(cache: Area2D, icon: Sprite2D, bell: bool) -> void:
	var bed := _art(cache, VISE, Vector2(275, 1209), 71) if bell else _art(cache, SADDLE, Vector2(916, 1206), 67)
	bed.name = "Cradle"
	bed.position.y += 23
	bed.z_index = -1
	icon.offset = Vector2.ZERO
	icon.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.scale = Vector2.ONE * (54 if bell else 58) / icon.region_rect.size.y
	icon.position = bed.position + Vector2.UP * (65 if bell else 57)


func mount(bench) -> void:
	_bell = bench.data.part == Relics.TONGUE
	_rider = bench.rider
	var height: float = HEIGHTS[bench.data.flag]
	if _bell:
		_fixture = _art(self, FORKS, Vector2(311, 698), height)
		_point = Vector2(0, -86)
	else:
		_fixture = _art(self, SIGHT, Vector2(937, 698), height)
		_point = Vector2(0, -90)
	_fixture.show_behind_parent = true
	bench.socket = _point
	_piece = Relics.mount(bench, bench.data.part, _point, 39 if _bell else 48)
	_piece.z_index = 3
	bench.fitting = _piece


func refresh(ready: bool, fitted: bool) -> void:
	_tested = fitted
	_fixture.self_modulate = Color.WHITE if ready or fitted else Color("#879bac")
	if not fitted or _elapsed >= 1.6:
		_rest()
	queue_redraw()


func _rest() -> void:
	_elapsed = 2.0
	_piece.hide()
	_fixture.rotation = 0
	set_physics_process(false)


func test() -> void:
	_elapsed = 0.0
	_hand = to_local(_rider.global_position) + Vector2.UP * 10
	_piece.hide()
	set_physics_process(true)
	queue_redraw()


func _physics_process(dt: float) -> void:
	var last := _elapsed
	_elapsed += dt
	if last < STRIKE and _elapsed >= STRIKE:
		if _bell:
			SoundManager.play_home_bell(false)
		else:
			SoundManager.play_narrative_chime()
	if _elapsed < 0.62:
		_return_tool()
	else:
		_piece.hide()
	if _bell and _elapsed > STRIKE:
		var beat := _elapsed - STRIKE
		_fixture.rotation = 0.029 * sin(beat * 69) * exp(-5.0 * beat)
	if _elapsed >= 1.6:
		_rest()
	queue_redraw()


func _return_tool() -> void:
	if is_instance_valid(_rider):
		var palm: Vector2 = _rider.work_grip("fit")
		if palm.is_finite() and palm.distance_to(global_position) < 140:
			_hand = to_local(palm)
	var t := smoothstep(0.162, STRIKE, _elapsed) - smoothstep(0.40, 0.567, _elapsed)
	_piece.visible = _elapsed >= 0.134
	_piece.position = _hand.lerp(_point, t) + Vector2.UP * sin(PI * t) * 11
	_piece.rotation = (t - 1) * 0.54
	if _bell and _elapsed >= STRIKE:
		_piece.rotation += 0.31 * sin((_elapsed - STRIKE) * 38) * t
	_piece.self_modulate.a = 1.0 - smoothstep(0.49, 0.615, _elapsed)


func _draw() -> void:
	var age := _elapsed - STRIKE
	var live := _tested and age >= 0
	if _bell:
		if live:
			for i in 2:
				var center := _point + Vector2(19, 5) if i else _point + Vector2(-19, -19)
				Glow.glow(self, center, Vector2(25, 52), Color(1.0, 0.69, 0.22, 0.42))
				var echo := age - i * 0.14
				if echo > 0 and echo < 0.84:
					draw_arc(center, 5 + echo * 88, 0, TAU, 56,
							Color(1.0, 0.86, 0.48, (0.84 - echo) * 0.83), 1.6, true)
		return
	var offset := 0.0 if live else 1.0
	if _tested:
		offset = 1.0 - smoothstep(0.13, STRIKE, _elapsed)
	for mirror in [-1, 1]:
		var at: Vector2 = _point + Vector2(15, -6) * mirror * offset
		var color := Color("#ffde8a") if mirror < 0 else Color("#9ce5ff")
		if live:
			color = Color("#fff0ae")
		Glow.glow(self, at, Vector2.ONE * (32 if live else 20), Color(color, 0.45))
		for axis in [Vector2.RIGHT, Vector2.DOWN]:
			var arm: Vector2 = axis * (12.0 - 6.0 * offset)
			draw_line(at - arm, at + arm, color, 1.45, true)
		draw_circle(at, 2, Color.WHITE)
		if live:
			break
