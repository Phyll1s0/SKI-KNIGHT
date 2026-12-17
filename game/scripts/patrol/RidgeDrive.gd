extends Sprite2D

# Each assembly has one fixed bearing and one painted moving part.
enum { WATER, WIND, BELL, ORBIT }
const STATIONS := ["rime_raised", "abbey_veered", "fault_reversed", "lunar_drive"]
const ATLAS := preload("res://assets/generated/foregrounds/ridge_drives.webp")
const Land := preload("res://scripts/patrol/Relief.gd")
const Gear := preload("res://scripts/systems/TrailRelics.gd")
const MASONRY := [
	Rect2(0, 48, 397, 454), Rect2(425, 0, 303, 502),
	Rect2(762, 36, 388, 466), Rect2(1154, 33, 378, 469)
]
const MOVER := [
	Rect2(0, 554, 393, 414), Rect2(396, 560, 363, 383),
	Rect2(791, 568, 323, 393), Rect2(1128, 552, 408, 413)
]
const BEARING := [Vector2(200,301), Vector2(577,174), Vector2(959,259), Vector2(1343,282)]
const PIN := [Vector2(194,757), Vector2(577,752), Vector2(953,614), Vector2(1335,756)]
const HEIGHT := [185.0, 183.0, 197.0, 180.0]
const RATIO := [0.67, 0.94, 0.48, 0.715]
const SWING := 3.8

var assembly: int
var plinth: Polygon2D
var gear: Sprite2D
var socket: Sprite2D
var flow: ShaderMaterial
var running := false
var supplied := false
var initialized := false
var elapsed := 0.0
var phase := 0.0
var resistance := 0.0


func _ready() -> void:
	var bench = get_parent()
	var hillside = bench.get_parent()
	assembly = STATIONS.find(bench.data.flag)
	var stone: Rect2 = MASONRY[assembly]
	var ratio: float = HEIGHT[assembly] / stone.size.y
	plinth = Polygon2D.new()
	plinth.name = "Mount"
	plinth.texture = ATLAS
	plinth.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(plinth)
	Land.fit_stonework(plinth, bench.position, hillside._support(bench.position), stone, HEIGHT[assembly])
	if assembly == WATER:
		flow = ShaderMaterial.new()
		flow.shader = preload("res://scripts/effects/SluiceRun.gdshader")
		plinth.material = flow
	gear = Sprite2D.new()
	gear.name = "Movement"
	gear.texture = ATLAS
	gear.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	gear.centered = false
	gear.region_enabled = true
	gear.region_filter_clip_enabled = true
	gear.region_rect = MOVER[assembly]
	gear.offset = gear.region_rect.position - PIN[assembly]
	gear.position = (BEARING[assembly] - Vector2(stone.get_center().x, stone.end.y)) * ratio + Vector2.DOWN * Land.SINK
	gear.scale = Vector2.ONE * ratio * RATIO[assembly]
	add_child(gear)
	# Only the upstream column takes the dial. This wheel needs water.
	if assembly != WATER:
		socket = Gear.mount(self, bench.data.part, _seat(), 31.0)


func _seat() -> Vector2:
	return gear.position + (Vector2(0, 52) if assembly == BELL else Vector2.ZERO)


func refresh(fitted: bool, active: bool) -> void:
	supplied = fitted
	if not initialized or active != running:
		running = active
		phase = 0.0
		elapsed = SWING if active and not initialized else 0.0
		resistance = 0.0
		initialized = true
	set_process(true)
	_process(0.0)


func touch() -> void:
	if not running:
		if resistance < 0.05:
			resistance = 1.0
			set_process(true)
		return
	match assembly:
		WATER: SoundManager.play_pipe(0)
		WIND: SoundManager.play_pipe(3)
		BELL:
			var echoes := create_tween()
			echoes.tween_interval(0.24)
			echoes.tween_callback(SoundManager.play_home_bell.bind(false))
			echoes.tween_interval(0.64)
			echoes.tween_callback(SoundManager.play_home_bell.bind(true))
		ORBIT: SoundManager.play_narrative_chime()


func _process(delta: float) -> void:
	if running:
		elapsed = minf(SWING, elapsed + delta)
	resistance = move_toward(resistance, 0.0, delta * 1.66)
	var ease := smoothstep(0.0, 1.28, elapsed)
	var jolt := sin(resistance * TAU) * resistance
	var brass := 0.48 if supplied else 0.0
	var power := lerpf(brass, 1.0, ease)
	plinth.modulate = Color("#a0b3c3").lerp(Color.WHITE, power)
	gear.modulate = Color("#566578").lerp(Color(1.18, 1.11, 0.98), power)
	if socket:
		socket.visible = elapsed < 0.53
		if socket.visible:
			var seat := smoothstep(0.04, 0.53, elapsed)
			socket.position = _seat() + Vector2(0, -sin(PI * seat) * 10)
			socket.rotation = 0.14 * jolt
			socket.modulate = Color("#ffedba") if supplied else Color("#b2c8dc")
			socket.modulate.a = (1.0 - seat) * (1.0 if supplied else 0.69 + 0.31 * resistance)
	match assembly:
		WATER, WIND:
			var speed := 1.07 if assembly == WATER else -1.91
			phase = fposmod(phase + speed * delta * ease, TAU)
			gear.rotation = phase + 0.085 * jolt
			if flow:
				flow.set_shader_parameter("primed", supplied)
				flow.set_shader_parameter("pressure", ease)
				flow.set_shader_parameter("phase", phase * 3.0)
		BELL:
			var decay := exp(-0.93 * elapsed) * (1.0 - smoothstep(3.2, SWING, elapsed))
			gear.rotation = -0.37 * sin(6.35 * elapsed) * decay + 0.076 * jolt
		ORBIT:
			var latch := sin(PI * ease) * 0.23
			gear.rotation = lerpf(-2.49, 0.0, ease) + latch + jolt * 0.054
	if (not running and resistance == 0.0) or (assembly in [BELL, ORBIT] and elapsed >= SWING):
		set_process(false)
