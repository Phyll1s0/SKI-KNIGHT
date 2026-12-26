extends Sprite2D

# Bearings in painted pixels, independent of scale or the slope of the bench.
const SHEET := preload("res://assets/generated/foregrounds/alpine_instruments.webp")
const Lantern := preload("res://scripts/patrol/LastLantern.gd")
const WINDOWS := [Lantern.MILE, Lantern.LAKE, Lantern.HOME]
const FIRST_LIGHT := 0.84
const LIGHT_STEP := 0.32
const LIGHT_FADE := 0.36
const REPLY_END := FIRST_LIGHT + LIGHT_STEP * 2.0 + LIGHT_FADE
const CLOCKS := ["fast_catch", "slow_catch", "clock_hour", "tidal_clock", "summit_ore_clock"]
const CLASPS := ["twin_vanes", "summit_post_wind", "waxing_dial", "earthshine"]
const COPPER := Rect2(135, 522, 106, 470)
const BLUE := Rect2(275, 522, 106, 470)
const SAIL := Rect2(525, 530, 475, 455)
const LUNAR := Rect2(1037, 523, 466, 470)
const COLD := Color("#68778d")
const WARM := Color(1.27, 1.15, 0.98)

var key: String
var pieces: Array[Sprite2D] = []
var weights: Array[Sprite2D] = []
var drive := Vector2.ZERO
var engaged := Vector2.ZERO
var phase := Vector2.ZERO
var focus := 0.0
var pulse := 0.0
var finished := false
var optical: ShaderMaterial
var _lamps := Vector3.ZERO
var _reply := 0.0


static func accepts(flag: String) -> bool:
	return flag in CLOCKS or flag in CLASPS


func _cut(piece: Sprite2D, box: Rect2, pivot: Vector2, ratio: float) -> void:
	piece.texture = SHEET
	piece.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	piece.centered = false
	piece.region_enabled = true
	piece.region_filter_clip_enabled = true
	piece.region_rect = box
	piece.offset = box.position - pivot
	piece.scale = Vector2.ONE * ratio


func _part(box: Rect2, pivot: Vector2, axle: Vector2, ratio: float) -> Sprite2D:
	var part := Sprite2D.new()
	_cut(part, box, pivot, ratio)
	part.position = axle
	add_child(part)
	return part


func _ready() -> void:
	key = get_parent().data.flag
	if key in CLOCKS:
		var alone := key in ["fast_catch", "slow_catch"]
		_cut(self, Rect2(24, 0, 464, 490), Vector2(258, 474), 0.29 if alone else 0.41)
		for i in 2:
			var at := 187 if i == 0 else 327
			var hand := _part(COPPER if i == 0 else BLUE, Vector2(at, 898), Vector2(0, -261), 0.313 if i == 0 else 0.238)
			var bob := _part(Rect2(at - 50, 739, 100, 245), Vector2(at, 739), Vector2(-38 + 76 * i, -98), 0.342)
			hand.visible = not alone or key == CLOCKS[i]
			bob.visible = hand.visible
			pieces.append(hand)
			weights.append(bob)
	elif key in ["twin_vanes", "summit_post_wind"]:
		_cut(self, Rect2(517, 53, 501, 424), Vector2(768, 459), 0.439)
		for side in [-1, 1]:
			var rotor := _part(SAIL, Vector2(762, 754), Vector2(117 * side, -322), 0.447)
			pieces.append(rotor)
	else:
		_cut(self, Rect2(1040, 5, 461, 489), Vector2(1269, 475), 0.437)
		var moon := _part(LUNAR, Vector2(1270, 755), Vector2(14, -278), 0.636)
		optical = ShaderMaterial.new()
		optical.shader = preload("res://scripts/effects/MoonGlass.gdshader")
		optical.set_shader_parameter("earthshine", key == "earthshine")
		optical.set_shader_parameter("valley", preload("res://assets/generated/backgrounds/foothill_homes.webp"))
		moon.material = optical
		pieces.append(moon)
	refresh(true)


func refresh(initial := false) -> void:
	finished = GameManager.has_story_flag(key)
	var sources := ["fast_catch", "slow_catch"]
	match key:
		"twin_vanes": sources = ["west_wheel", "east_wheel"]
		"summit_post_wind", "summit_ore_clock": sources = get_parent().data.requires
		"waxing_dial": sources = ["dawn_light", "dusk_light"]
		"earthshine": sources = ["sky_east", "sky_west"]
	for i in 2:
		engaged[i] = 1.0 if GameManager.has_story_flag(sources[i]) else 0.0
	if key == "earthshine":
		# The post lamps are memories, never additional lens requirements.
		for i in WINDOWS.size():
			_lamps[i] = float(GameManager.has_story_flag(WINDOWS[i]))
		if initial or not finished:
			_reply = REPLY_END if finished else 0.0
	if initial:
		drive = engaged
		focus = 1.0 if finished else 0.0
	if optical:
		var aligned := GameManager.has_story_flag("starlight") if key == "waxing_dial" else (
			GameManager.has_story_flag("night_arc") and GameManager.has_story_flag("night_lap")
		)
		optical.set_shader_parameter("alignment", 1.0 if aligned else 0.0)
	set_process(true)
	_process(0.0)


func strike() -> void:
	if pulse > 0.25:
		return
	pulse = 1.0
	set_process(true)
	if finished:
		SoundManager.play_pipe(4 if optical else 2)
		var answer := create_tween()
		answer.tween_interval(0.39)
		answer.tween_callback(SoundManager.play_home_bell.bind(true))
	else:
		SoundManager.play_pipe(1 if engaged.x > 0 else 0)


func _process(delta: float) -> void:
	pulse = move_toward(pulse, 0.0, delta * 1.13)
	focus = move_toward(focus, float(finished), delta * 0.9)
	drive = drive.move_toward(engaged, delta * 1.35)
	var settle := smoothstep(0.0, 1.0, focus)
	var kick := sin(pulse * TAU * 2.0) * pulse * 0.14
	self_modulate = Color("#cedae5").lerp(Color.WHITE, 0.36 * (drive.x + drive.y) + 0.28 * settle)
	if optical:
		optical.set_shader_parameter("lenses", drive)
		optical.set_shader_parameter("exposure", settle)
		optical.set_shader_parameter("flash", pulse)
		if key == "earthshine":
			# The village comes into focus before the three houses answer.
			if finished:
				_reply = minf(_reply + delta, REPLY_END)
			var windows := _lamps
			for i in WINDOWS.size():
				var start := FIRST_LIGHT + LIGHT_STEP * i
				windows[i] *= smoothstep(start, start + LIGHT_FADE, _reply)
			optical.set_shader_parameter("lamplight", windows)
			if finished and _lamps != Vector3.ZERO and _reply < REPLY_END:
				return
	elif key in ["twin_vanes", "summit_post_wind"]:
		for i in 2:
			phase[i] = fposmod(phase[i] + delta * drive[i] * (0.93 + 1.26 * settle), TAU)
			pieces[i].rotation = (phase[i] + kick) * (1 - 2 * i) + i * PI / 6
			pieces[i].modulate = COLD.lerp(WARM, drive[i])
	else:
		for i in 2:
			var side := -1 if i == 0 else 1
			var power := smoothstep(0.0, 1.0, drive[i])
			phase[i] = fposmod(phase[i] + delta * (5.1 if i == 0 else 3.4), TAU)
			var angle := lerpf(2.19, 0.97, power)
			if key in ["clock_hour", "tidal_clock", "summit_ore_clock"]:
				angle = lerpf(angle, 0.11, settle)
			pieces[i].rotation = side * (angle + kick + 0.023 * sin(phase[i]) * power)
			weights[i].rotation = side * (0.19 * sin(phase[i]) * power + kick)
			pieces[i].modulate = COLD.lerp(WARM, power)
			weights[i].modulate = pieces[i].modulate
	if pulse == 0.0 and drive == engaged and focus == float(finished) and (optical or drive == Vector2.ZERO):
		set_process(false)
