extends RefCounted

const Skis := preload("res://scripts/player/TwinSkis.gd")
const Timeline := preload("res://scripts/systems/EnemyAnimationTimeline.gd")
const BASE_SCALE := Vector2(0.40, 0.40)
const FROST := "res://assets/generated/animation/alpine_rider_motion.webp"
const DAWN := "res://assets/generated/animation/alpine_rider_blonde_motion.webp"

# Right edge of the collar on each registered motion cel, before reflection.
const COLLAR := [
	Vector2(143,66),Vector2(156,69),Vector2(165,74),Vector2(163,88),Vector2(171,68),Vector2(109,80),
	Vector2(147,81),Vector2(141,86),Vector2(167,72),Vector2(165,75),Vector2(164,72),Vector2(162,75),
	Vector2(154,58),Vector2(151,66),Vector2(162,72),Vector2(160,73),Vector2(171,50),Vector2(163,46),
	Vector2(169,54),Vector2(158,50),Vector2(170,49),Vector2(181,55),Vector2(183,72),Vector2(172,59),
	Vector2(149,64),Vector2(162,58),Vector2(167,50),Vector2(166,53),Vector2(164,53),Vector2(161,60),
	Vector2(160,68),Vector2(160,71),Vector2(166,63),Vector2(171,51),Vector2(165,59),Vector2(175,54),
	Vector2(182,64),Vector2(173,85),Vector2(173,75),Vector2(177,66),Vector2(170,54),Vector2(161,75),
	Vector2(157,79),Vector2(144,84),Vector2(153,86),Vector2(164,79),Vector2(161,71),Vector2(158,67),
	Vector2(167,73),Vector2(166,78),Vector2(155,67),Vector2(124,78),Vector2(119,78),Vector2(163,76),
	Vector2(135,82),Vector2(124,85),Vector2(162,75),Vector2(158,73),Vector2(152,64),Vector2(155,70),
	Vector2(161,76),Vector2(158,77),Vector2(136,79),Vector2(133,76),Vector2(127,80),Vector2(121,78),
	Vector2(166,86),Vector2(159,85),Vector2(156,87),Vector2(159,87),Vector2(151,87),Vector2(159,90),
	Vector2(162,92),Vector2(170,64),Vector2(137,101),Vector2(144,74),Vector2(150,110),Vector2(159,82),
	Vector2(157,84),Vector2(164,86),Vector2(158,85),Vector2(162,84),Vector2(162,84),Vector2(160,84)]

const _ANIM_SEQUENCES := {
	"grip":[7], "jump_edge":[5,52,3,49,4,42,6],
	"jump_idle":[50,4,42,6], "jump_fast":[72,77,73,73,74], "jump_again":[6,43,7,44,3,37,22,37,3,44,7,43,6],
	"fall_fast":[74,72,77,75], "land_fast":[75,77,72,76,76,72,77,3,38,22],
	"idle":[0], "glide":[1,31,2,32,20,33,23,34], "ski":[20,35,21,36,22,37,3,38,22,39,23,40],
	"run":[1,25,16,26,17,27,18,28,19,29,2,30],
	"unbrace":[5,54,1,24,0], "rise":[2,31,1,24,0],
	"sheathe":[47,1,24,0],
	"brake":[2,41,5], "jump":[48,4,42,6], "fall":[6,43,7], "land":[7,51,5,52,3,45,2], "gather":[0,24,1,54,5,55,7,51,5,54,1,24,0],
	"fit":[0,24,5,5,5,5,5,24,0],
	"haul":[0,24,5,51,7,7,55,5,5,24,0],
	"turn":[0,24,5,51,7,7,7,51,5,24,0],
	"attack":[8,9,10,56,11,57,12,58,13,59,14,46,15,47],
	"hurt":[54,5,51,7,51,5,54,1], "dead":[7],
}
const _ANIM_FRAME_SECONDS := {
	"jump_edge":0.033, "jump_idle":0.038,"jump_fast":0.038,"fall_fast":0.054,"land_fast":0.016,
	"rise":0.026,"unbrace":0.035,"sheathe":0.027,
	"idle":0.36,"glide":0.08,"ski":0.0525,"run":0.0475,"brake":0.04,"jump":0.038,
	"fall":0.07,"land":0.021,"gather":0.027,"hurt":0.033,"dead":0.18,
	"fit":0.060, "haul":0.058, "turn":0.060,
}
const _LOOPING_ANIMATIONS: Array[String] = ["idle","glide","ski","run"]

var current := ""
var rest := Vector2(0, -4)
var _cursor := 0
var _elapsed := 0.0
var _swing_keys: Array
var _kick_step: float
var sprite: Sprite2D
var anim: AnimationPlayer
var skis: Skis
var shoulder := Vector2.ZERO
var wrist := Vector2.ZERO
var _previous := -1
var _pivot := -1.0
var _bend := ShaderMaterial.new()

func _init(image: Sprite2D, boards: Skis, player: AnimationPlayer) -> void:
	sprite = image
	skis = boards
	anim = player
	_bend.shader = preload("res://scripts/player/RiderBend.gdshader")
	sprite.material = _bend

func reset() -> void:
	current = ""
	_cursor = 0
	_elapsed = 0.0
	_previous = -1
	_pivot = -1.0
	shoulder = Vector2.ZERO
	_bend.set_shader_parameter("shoulder", shoulder)
	wrist = Vector2.ZERO
	_bend.set_shader_parameter("wrist", wrist)


# Follow the collar across a change of drawing. Don't cross-fade the whole
# silhouette: that would duplicate the sword, boots and scarf for one tick.
func settle(delta: float, work_left: float) -> void:
	if _previous >= 0 and _previous != sprite.frame:
		var step: Vector2 = COLLAR[_previous] - COLLAR[sprite.frame]
		shoulder = (shoulder + step).limit_length(19.0)
	_previous = sprite.frame
	var fast := current in ["attack", "jump_again", "hurt"]
	shoulder *= exp(-(44.0 if fast else 23.0) * delta)
	if shoulder.length_squared() < 0.01:
		shoulder = Vector2.ZERO
	_bend.set_shader_parameter("shoulder", shoulder)
	wrist = Vector2.ZERO
	if work_left > 0.0 and sprite.frame in [5,51,55,7]:
		var t := 1.0 - work_left / gesture_duration(current)
		var grip := smoothstep(0.18, 0.36, t) * (1.0 - smoothstep(0.65, 0.82, t))
		match current:
			"fit": wrist = Vector2(12, -9 + 4*cos(t*TAU)) * grip
			"haul": wrist = Vector2(cos(t*PI)*18, 10) * grip
			"turn": wrist = Vector2(12, 0).rotated(t*TAU-PI) * grip
	_bend.set_shader_parameter("wrist", wrist)


func glove() -> Vector2:
	const GRIP := {5: Vector2(146,108), 51: Vector2(160,111), 55: Vector2(161,112), 7: Vector2(176,121)}
	var palm: Vector2 = GRIP[sprite.frame]
	var point := sprite.get_rect().position + palm + shoulder * 0.8 + wrist * (0.8 if sprite.frame == 5 else 1.0)
	if sprite.flip_h:
		point.x = -point.x
	return sprite.to_global(point)


func gesture_duration(clip: String) -> float:
	return _frame_seconds(clip) * _ANIM_SEQUENCES[clip].size()

func _frame_seconds(clip: String) -> float:
	return _kick_step if clip == "jump_again" else float(_ANIM_FRAME_SECONDS.get(clip, 0.12))

# The rider owns the gameplay windows. Both playback paths use its clock.
func configure(keys: Array, attack_duration: float, kick_duration: float) -> void:
	_swing_keys = keys
	_kick_step = kick_duration / _ANIM_SEQUENCES.jump_again.size()
	if anim == null:
		return
	# Apply the frame before planting the two bindings, including at low render FPS.
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	if anim.has_animation_library(""):
		anim.remove_animation_library("")
	var library := AnimationLibrary.new()
	for animation_name_value in _ANIM_SEQUENCES.keys():
		var animation_name := String(animation_name_value)
		var sequence: Array = _ANIM_SEQUENCES[animation_name]
		var frame_seconds := _frame_seconds(animation_name)
		var generated_animation := Animation.new()
		generated_animation.length = maxf(frame_seconds * float(sequence.size()), 0.05)
		if animation_name == "attack":
			generated_animation.length = attack_duration
		generated_animation.loop_mode = Animation.LOOP_LINEAR if animation_name in _LOOPING_ANIMATIONS else Animation.LOOP_NONE
		var track_index := generated_animation.add_track(Animation.TYPE_VALUE)
		generated_animation.track_set_path(track_index, NodePath("Sprite2D:frame"))
		generated_animation.value_track_set_update_mode(track_index, Animation.UPDATE_DISCRETE)
		for frame_index in range(sequence.size()):
			generated_animation.track_insert_key(
				track_index,
				_swing_keys[frame_index] if animation_name == "attack" else float(frame_index) * frame_seconds,
				int(sequence[frame_index])
			)
		library.add_animation(animation_name, generated_animation)
	anim.add_animation_library("", library)

func play(anim_name: String, delta: float, pace: float, age: float, finish := -1) -> void:
	if anim_name == "attack":
		# The sword and its hitbox share physics time, even when a hit briefly holds the pose.
		if anim and current != anim_name:
			anim.play(anim_name)
			anim.pause()
		current = anim_name
		if finish >= 0:
			sprite.frame = finish
		elif anim:
			anim.seek(age,true)
		else:
			var index := clampi(_swing_keys.bsearch(age,false)-1,0,_swing_keys.size()-1)
			sprite.frame = _ANIM_SEQUENCES.attack[index]
		return
	if not anim:
		_advance_strip(anim_name, delta)
		return
	if not anim.has_animation(anim_name):
		return
	if anim_name == "ski" or anim_name == "run":
		anim.speed_scale = lerpf(0.78, 1.45, pace)
	else:
		anim.speed_scale = 1.0
	if current != anim_name:
		var sync_stride := current in ["glide","run","ski"] and anim_name in ["glide","run","ski"] and anim.is_playing()
		var stride_phase := anim.current_animation_position / maxf(anim.current_animation_length,0.001) if sync_stride else 0.0
		current = anim_name
		anim.play(anim_name)
		if sync_stride:
			anim.seek(stride_phase * anim.get_animation(anim_name).length,true)
		else:
			anim.advance(0.0)
	elif anim.is_playing():
		anim.advance(delta)

func _advance_strip(anim_name: String, delta: float) -> void:
	if sprite == null:
		return
	if not _ANIM_SEQUENCES.has(anim_name):
		return
	var sequence: Array = _ANIM_SEQUENCES[anim_name]
	if sequence.is_empty():
		return
	if current != anim_name:
		current = anim_name
		_cursor = 0
		_elapsed = 0.0
		sprite.frame = int(sequence[_cursor])
		return
	_elapsed += delta
	var frame_seconds: float = _frame_seconds(anim_name)
	while _elapsed >= frame_seconds and sequence.size() > 1:
		_elapsed -= frame_seconds
		_cursor = (_cursor + 1) % sequence.size() if anim_name in _LOOPING_ANIMATIONS else mini(_cursor + 1,sequence.size()-1)
		sprite.frame = int(sequence[_cursor])

func set_skin(use_blonde: bool, collider: CollisionShape2D) -> void:
	var texture_path := DAWN if use_blonde else FROST
	var texture := load(texture_path) as Texture2D
	if texture == null:
		return
	var held := sprite.frame
	sprite.texture = texture
	sprite.hframes = 12
	sprite.vframes = 7
	sprite.frame = held
	sprite.scale = BASE_SCALE
	Timeline.align_soles(sprite, collider, Skis.CONTACT_ROW)
	rest = sprite.position

func face(left: bool) -> void:
	if sprite.flip_h != left:
		sprite.flip_h = left
		skis.refresh()

# Countersteering unwinds the pivot; never delay a hit or a jump to finish it.
func turning(left: bool, allowed: bool, delta: float) -> bool:
	if allowed and _pivot < 0.0 and left != sprite.flip_h and current in ["ski","glide","run"]:
		_pivot = 0.0
	if allowed and _pivot >= 0.0:
		_pivot += delta * (-1.0 if left == sprite.flip_h else 1.0)
		if _pivot >= 0.0 and _pivot < 0.18:
			current = "pivot"
			sprite.frame = 60 + mini(5,int(_pivot / 0.03))
			return true
	_pivot = -1.0
	face(left)
	return false


func plant() -> void:
	skis.pitch = skis.pitch_on(skis.bank_angle)
	var boot := skis.contact()
	sprite.position.y = skis.foot_y + (sprite.position.x + boot.x) * tan(skis.bank_angle) - boot.y
