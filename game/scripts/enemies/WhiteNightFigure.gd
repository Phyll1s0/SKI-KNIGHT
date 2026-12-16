extends Node2D

# The mirror uses the rider's real ski mounts and in-between cels. Its playback
# clock belongs to the move, so a stopped frame can never advance the blade.
const Rider := preload("res://scripts/player/RiderVisuals.gd")
const Boards := preload("res://scripts/player/TwinSkis.gd")
const TEXTURE := preload("res://assets/generated/animation/alpine_rider_motion.webp")
const TINTS := [Color("#79dfff"),Color("#b7a3ff"),Color("#ff957a")]
const RATIO := 0.94
# The skier tucks her chin to her chest in a carve. The visor doesn't follow the collar.
const VISOR := [
	Vector2(141,49),Vector2(159,62),Vector2(169,78),Vector2(164,100),Vector2(173,72),Vector2(109,68),
	Vector2(149,80),Vector2(143,95),Vector2(169,78),Vector2(169,76),Vector2(166,76),Vector2(164,77),
	Vector2(156,66),Vector2(154,76),Vector2(164,79),Vector2(163,78),Vector2(170,44),Vector2(163,42),
	Vector2(170,49),Vector2(158,43),Vector2(170,56),Vector2(181,68),Vector2(185,77),Vector2(173,62),
	Vector2(149,55),Vector2(165,54),Vector2(167,43),Vector2(167,45),Vector2(165,46),Vector2(161,59),
	Vector2(164,70),Vector2(164,70),Vector2(170,68),Vector2(172,60),Vector2(166,62),Vector2(175,63),
	Vector2(183,73),Vector2(176,87),Vector2(174,88),Vector2(180,70),Vector2(172,59),Vector2(165,78),
	Vector2(161,76),Vector2(146,87),Vector2(153,98),Vector2(166,90),Vector2(163,78),Vector2(162,70),
	Vector2(171,76),Vector2(168,87),Vector2(155,60),Vector2(126,83),Vector2(117,63),Vector2(167,79),
	Vector2(136,67),Vector2(125,80),Vector2(165,76),Vector2(160,72),Vector2(154,70),Vector2(159,78)]
var image := Sprite2D.new()
var skis := Boards.new()
var wash := ShaderMaterial.new()
var _last := ""
var _trail_timer := 0.0
var _flash := 0.0
var _kick := 0.0


func _ready() -> void:
	image.texture = TEXTURE
	image.hframes = 12
	image.vframes = 5
	image.texture_filter = TEXTURE_FILTER_LINEAR
	image.scale = Vector2.ONE * RATIO
	wash.shader = preload("res://scripts/effects/WhiteNightSkin.gdshader")
	image.material = wash
	add_child(image)
	image.add_child(skis)
	skis.self_modulate = Color("#afeaff")


func tint(phase: int) -> void:
	wash.set_shader_parameter("frost", TINTS[phase - 1])


func hit(from_left: bool) -> void:
	_flash = 0.095
	_kick = 1.0 if from_left else -1.0


func pose(clip: String, time: float, side: float, delta: float, lean: float, charge: float,
		air: bool, trail: bool) -> void:
	if _last != clip:
		_last = clip
		skis.loaded = clip == "brake"
	var frames: Array = Rider._ANIM_SEQUENCES[clip]
	image.frame = frames[clampi(floori(time * frames.size()), 0, frames.size()-1)]
	wash.set_shader_parameter("visor",VISOR[image.frame])
	var left := side < 0
	if image.flip_h != left:
		image.flip_h = left
		skis.refresh()
	_flash = maxf(0.0, _flash - delta)
	var impact := _flash / 0.095
	wash.set_shader_parameter("focus", charge)
	wash.set_shader_parameter("spark", impact * 0.8)
	image.rotation = lean * side + 0.06 * _kick * impact
	skis.pitch = skis.pitch_on(0.0) if not air else 0.0
	image.scale = Vector2(RATIO+charge*0.03, RATIO-charge*0.075)
	var foot := skis.contact()
	image.position = Vector2(-foot.x * 0.55 + 8 * _kick * impact, -foot.y + 1.0)
	if air and clip == "jump_again":
		# Turn around the hips in flight. The ski edges only anchor take-off and landing.
		var lift := smoothstep(0.0,0.18,time) * smoothstep(0.0,0.18,1.0-time)
		image.position = image.position.lerp(Vector2(0,-80),lift)
	_trail_timer -= delta
	if trail and _trail_timer <= 0:
		_trail_timer = 0.052
		var after := Sprite2D.new()
		after.texture = image.texture
		after.hframes = image.hframes
		after.vframes = image.vframes
		after.frame = image.frame
		after.flip_h = image.flip_h
		after.material = wash
		after.z_index = -1
		after.self_modulate.a = 0.31
		add_child(after)
		after.top_level = true
		after.global_transform = image.global_transform
		var melt := after.create_tween()
		melt.tween_property(after, "self_modulate:a", 0.0, 0.18)
		melt.tween_callback(after.queue_free)
