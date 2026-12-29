extends Sprite2D

# Bearings in painted pixels, independent of scale or the slope of the bench.
const SHEET := preload("res://assets/generated/foregrounds/alpine_instruments.webp")
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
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
# Give a place its name only when the player could point to it on the map.
# Each line follows the same input as its moving sail or clock hand.
const ORIGINS := {
	"night_baton": ["ForestPost", "racer_gate", "听铃屋系铃", "邮路的铃", "邮铃"],
	"twin_vanes": ["WindAbbey", "wind_mill", "风门阶合帆", "修院的风", "两股风"],
	"tidal_clock": ["RimeWorks", "hour_house", "落砂站调钟", "冰川的潮钟", "潮钟"],
	"ore_shift": ["ChimeFault", "last_cart", "末班车台卸车", "井下的矿车", "矿车"],
}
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
	if key in ["summit_post_wind", "summit_ore_clock"]:
		_fit_pier()
	refresh(true)


# The wide twin rotors and the clock need a level axle on a steep bank.
# Keep the original interaction point. Cut the pier along the occupied
# surface, including the grade breaks under the machine's full footprint.
func _fit_pier() -> void:
	var bench := get_parent() as Node2D
	var bed: PackedVector2Array = bench.get_parent()._support(bench.position)
	var half := ceilf(region_rect.size.x * scale.x * 0.5)
	var left := bench.position.x - half
	var right := bench.position.x + half
	var rim := PackedVector2Array([Land.foot(bed, left)])
	for p in bed:
		if p.x > left and p.x < right:
			rim.append(p)
	rim.append(Land.foot(bed, right))
	var top := rim[0].y
	for p in rim:
		top = minf(top, p.y)
	top -= 14.0
	rotation = -bench.rotation
	position = bench.transform.affine_inverse() * Vector2(bench.position.x, top)
	var pier := Polygon2D.new()
	pier.name = "Pier"
	pier.texture = Span.PIERS
	pier.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pier.z_index = -1
	pier.scale = Vector2.ONE / scale
	# The moon gallery has a stone cornice. The ore clock keeps its rivets.
	var origin := Vector2(1227, 750) if key == "summit_post_wind" else Vector2(842, 669)
	var ratio := 228.0 / (2.0 * half)
	var points := PackedVector2Array([Vector2(-half, 0)])
	for p in rim:
		points.append(p - Vector2(bench.position.x, top - Land.SINK))
	points.append(Vector2(half, 0))
	var pixels := PackedVector2Array()
	for p in points:
		pixels.append(origin + (p + Vector2(half, 0)) * ratio)
	pier.polygon = points
	pier.uv = pixels
	add_child(pier)


func waiting_for() -> String:
	if key == "tidal_clock":
		# Both catches can move the hands before the rider visits the dial.
		if finished or engaged != Vector2.ONE or GameManager.has_story_flag("clock_hour"):
			return ""
		if GameManager.can_mark("RimeWorks", "tide_face"):
			return "两针都动了，半潮钟盘还没合上。"
		if GameManager.can_mark("RimeWorks", "high_tide"):
			return "两针都动了。过了满潮口，还得合钟盘。"
		return "两针都动了，钟面还没合拢。"
	if key not in ["summit_post_wind", "summit_ore_clock"]:
		return ""
	var parts := ["左帆", "右帆"] if key == "summit_post_wind" else ["铜针", "蓝针"]
	var missing := PackedStringArray()
	for i in 2:
		var flag: String = get_parent().data.requires[i]
		if GameManager.has_story_flag(flag):
			continue
		var source: Array = ORIGINS[flag]
		var clue: String = source[4]
		if GameManager.can_mark(source[0], source[1]):
			clue = source[2]
		elif GameManager.can_mark(source[0]):
			clue = source[3]
		missing.append(parts[i] + "等" + clue)
	return "" if missing.is_empty() else "，".join(missing) + "。"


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
