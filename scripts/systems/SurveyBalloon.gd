extends "res://scripts/systems/InteractionTarget.gd"

const HighRoad := preload("res://scripts/effects/CloudViaduct.gd")
const Glow := preload("res://scripts/effects/ReflectedLight.gd")
const ART := preload("res://scripts/systems/AlpineStructures.gd")
const TRAVEL := 7.6
const BOARD := 0.38
const SIZE := Vector2(175, 258)
const RIM_HEIGHT := 81.0
const FIRE := "cirque_burner_lit"
var flame := preload("res://scripts/systems/TrailHardware.gd").new()
var rim := Sprite2D.new()
var docks: PackedVector2Array
var rider: CharacterBody2D
var dock := 0
var elapsed := -1.0
var step_from: Vector2
var framing: float
var _bridge: HighRoad
var _heat := 0.0
var _wing := false
var _lamp := Vector2.ONE
@onready var camera: Camera2D = rider.get_node("Camera2D")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	position = docks[0]
	flame.part = flame.Part.FLAME
	flame.position.y = -89
	flame.visible = GameManager.has_story_flag(FIRE)
	add_child(flame)
	flame.scale *= 0.47
	_lamp = flame.scale
	GameManager.story_flag_changed.connect(_on_flag)
	rim.hide()
	rim.texture = ART.WORKS
	rim.region_enabled = true
	var lip := Vector2(0, ART.BALLOON.size.y - RIM_HEIGHT)
	rim.region_rect = Rect2(ART.BALLOON.position + lip, ART.BALLOON.size - lip)
	rim.scale = SIZE / ART.BALLOON.size
	rim.position.y = 3.0 - RIM_HEIGHT*0.5*rim.scale.y
	rim.z_index = 12
	rim.self_modulate = Color("#e7e8ed")
	add_child(rim)
	_update_caption()
	set_physics_process(false)

func _update_caption() -> void:
	approach_name = "测风气球" if dock == 0 else "返航气球"
	if not GameManager.has_story_flag(FIRE):
		prompt_label.text = "点火" if _has_spark() else "察看"
	else:
		prompt_label.text = "登篮" if dock == 0 else "返航"

func _has_spark() -> bool:
	return GameManager.has_story_flag("cirque_matches")

func _on_flag(id: String, lit: bool) -> void:
	if id in [FIRE,"cirque_matches"]:
		if id == FIRE: flame.visible = lit
		_update_caption()

func can_focus() -> bool:
	if elapsed >= 0 or not is_instance_valid(rider) or not rider.is_on_floor() or rider.is_traversing_depth():
		return false
	var gap := rider.global_position-global_position
	return absf(gap.x) < 137 and absf(gap.y+24) < 52

func use_focused() -> void:
	if not can_focus() or SceneManager.is_world_input_blocked(): return
	if not GameManager.has_story_flag(FIRE):
		if not _has_spark():
			read_aloud(rider, "测风气球", "灯芯受潮了。谷底的红帐篷前有一箱火柴。\n往右落到鞍口，再沿谷底向左。取到火柴，借风柱跳回来。")
			return
		GameManager.set_story_flag(FIRE)
		SoundManager.play_narrative_chime()
		SaveSystem.save()
		return
	if not _bridge:
		_bridge = HighRoad.new()
		get_parent().add_child(_bridge)
	framing = camera.position.y
	step_from = rider.global_position
	rider.travel_rescue_passage(step_from)
	rider.aboard_balloon = true
	elapsed = 0.0
	_heat = 0.0
	_wing = HighRoad.has_wing()
	prompt_label.text = ""
	InteractionFocus.carrier = self
	set_physics_process(true)

# The slow ride stays available. Only accelerate the open-air part of
# the trip. Leave time to board, clear the shoulder and step off normally.
func _burn(dt: float) -> float:
	var flying := elapsed >= BOARD and elapsed < TRAVEL - BOARD
	var held := flying and Input.is_action_pressed("interact") and not SceneManager.is_world_input_blocked()
	_heat = move_toward(_heat, 1.0 if held else 0.0, dt * (2.3 if held else 3.4))
	var span := smoothstep(BOARD, 1.17, minf(elapsed, TRAVEL - elapsed))
	var rate := _heat * span
	if elapsed >= BOARD and elapsed < TRAVEL - 1.11 and not held and _heat < 0.12:
		prompt_label.text = "按住加火，乘纸燕的风" if _wing else "按住加火加速"
	else:
		prompt_label.text = ""
	flame.scale = _lamp * Vector2(1.0 + rate * 0.68, 1.0 + rate * 0.94)
	queue_redraw()
	return 1.0 + rate * (1.94 if _wing else 1.36)


func _physics_process(dt: float) -> void:
	elapsed = minf(TRAVEL, elapsed + dt * _burn(dt))
	var t := clampf(inverse_lerp(BOARD, TRAVEL - BOARD, elapsed), 0.0, 1.0)
	var direction := 1.0 if dock == 0 else -1.0
	position = _flight(t if dock == 0 else 1.0-t)
	camera.position.y = framing - 95.0*smoothstep(0.0, 1.38, minf(elapsed, TRAVEL-elapsed))
	rotation = sin(PI*t) * (0.019*sin(elapsed*2.8) - direction*0.026*cos(PI*t))
	flame.modulate.a = 0.85 + 0.15*sin(elapsed*12.0)

	# Step over the near wall before moving the basket. The seat follows its
	# local pivot, keeping both boots above the wicker floor on either heading.
	var leaving := elapsed >= TRAVEL - BOARD
	var seat := smoothstep(0.0, BOARD, minf(elapsed, TRAVEL-elapsed))
	var step_to := global_position + Vector2(direction*36, -29)
	var passenger := step_to if leaving else step_from
	passenger = passenger.lerp(to_global(Vector2(4*direction, -31)), seat)
	passenger += Vector2(-6*direction, -9)*sin(PI*seat)
	rim.visible = seat > 0.32
	rider.ride_basket(passenger, dock == 1, seat, rotation + 0.08*direction*sin(PI*seat))
	_bridge.follow(camera, global_position, t, dock == 1, dt)
	if elapsed >= TRAVEL:
		dock = 1-dock
		elapsed = -1.0
		position = docks[dock]
		rotation = 0.0
		flame.modulate.a = 1.0
		rider.aboard_balloon = false
		InteractionFocus.carrier = null
		_heat = 0.0
		flame.scale = _lamp
		queue_redraw()
		rider.travel_rescue_passage(step_to)
		SoundManager.play_landing_snow(0.23)
		_update_caption()
		set_physics_process(false)

# The western shoulder stands 290 above the station. Crest before it,
# then settle into the bowl; on the way back follow the same path in reverse.
# The map uses the flown path, including the shoulder above the upper dock.
# Sample by position so a faster burner never changes the plotted route.
func remaining_path() -> PackedVector2Array:
	var path := PackedVector2Array()
	if elapsed < 0: return path
	var t := clampf(inverse_lerp(BOARD, TRAVEL - BOARD, elapsed), 0.0, 1.0)
	var home := get_parent() as Node2D
	for i in 41:
		var phase := lerpf(t, 1.0, i / 40.0)
		path.append(home.to_global(_flight(phase if dock == 0 else 1.0 - phase)))
	return path


func _flight(t: float) -> Vector2:
	const CREST := 0.71
	var high := docks[1].y - 438.0
	var rise := smoothstep(0.0, CREST, t)
	var settle := smoothstep(CREST, 1.0, t)
	return Vector2(lerpf(docks[0].x, docks[1].x, smoothstep(0, 1, t)),
		lerpf(lerpf(docks[0].y, high, rise), docks[1].y, settle))

func _draw() -> void:
	ART.stamp(self,ART.BALLOON,Vector2.DOWN*3,SIZE,Color("#e7e8ed"))
	if _heat > 0:
		Glow.glow(self, Vector2(0, -108), Vector2(67, 69), Color(1,0.51,0.14,_heat * 0.55))
