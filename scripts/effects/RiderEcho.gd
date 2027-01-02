extends Sprite2D

# A short, room-local record of the actual takeoff, cut and landing.
# Only the painting and skis are repeated. No player, inputs or hit areas.
const Skis := preload("res://scripts/player/TwinSkis.gd")
const Shade := preload("res://scripts/effects/RiderEcho.gdshader")

class Pose:
	var time: float
	var at: Transform2D
	var image: Texture2D
	var cel: int
	var left: bool
	var pitch: float
	var bank: float
	var heading: int
	var roll: float
	var pressed: bool


var _skis := Skis.new()
var _past: Array[Pose] = []
var _clock := 0.0


func _init() -> void:
	hframes = 12
	vframes = 7
	visible = false
	texture_filter = TEXTURE_FILTER_LINEAR
	var mist := ShaderMaterial.new()
	mist.shader = Shade
	material = mist
	add_child(_skis)


func clear() -> void:
	visible = false
	_past.clear()
	_clock = 0.0


func trace(rider: CharacterBody2D, dt: float, delay: float, alpha: float) -> void:
	_clock += dt
	var body: Sprite2D = rider.sprite
	var tracks: Skis = rider._skis
	var now := Pose.new()
	now.time = _clock
	now.at = body.global_transform
	now.image = body.texture
	now.cel = body.frame
	now.left = body.flip_h
	now.pitch = tracks.pitch
	now.bank = tracks.bank
	now.heading = tracks.heading
	now.roll = tracks.roll
	now.pressed = tracks.loaded
	_past.append(now)
	var stamp := _clock - delay
	while _past.size() > 1 and _past[1].time <= stamp:
		_past.pop_front()
	var past := _past[0]
	var apart := past.at.origin.distance_to(now.at.origin)
	var light := alpha * smoothstep(23, 123, apart)
	visible = light > 0.01 and past.time <= stamp
	if not visible:
		return
	global_transform = past.at
	if texture != past.image:
		texture = past.image
	frame = past.cel
	flip_h = past.left
	_skis.pitch = past.pitch
	_skis.bank = past.bank
	_skis.steer(past.heading, past.roll)
	_skis.loaded = past.pressed
	modulate.a = light
	_skis.refresh()
