extends "res://scripts/ui/TrailGesture.gd"

var outdoors := false
var _elapsed := 0.0
var _tried := {}
@onready var _bench := get_parent().get_node_or_null("LogBench") as Node2D

func _ready() -> void:
	super._ready()
	var atlas := get_parent().get_node_or_null("HUD/Minimap/FullMap") as FullMap
	if atlas:
		atlas.map_opened.connect(func(): _tried.map = true)


func _process(delta: float) -> void:
	if SceneManager.is_world_input_blocked():
		return
	_elapsed += delta
	if absf(rider.velocity.x) > 20.0:
		_tried.move = true
	if Input.is_action_just_pressed("jump") or (not rider.is_on_floor() and rider.velocity.y < -100):
		_tried.jump = true
	if outdoors and Input.is_action_pressed("brake") and absf(rider.velocity.x) > 25.0:
		_tried.brake = true
	_offer(_lesson(rider.position))

func _lesson(at: Vector2) -> String:
	if not rider.is_on_floor():
		return ""
	if not outdoors:
		if not _tried.has("move") and _elapsed >= 1.6:
			return "move"
		if at.y < 560 and absf(at.x - 860) < 154 and not _tried.has("attack"):
			if Input.is_action_just_pressed("attack"):
				_tried.attack = true
				return ""
			return "attack"
		if at.x > 270 and at.x < 579 and not _tried.has("jump") and absf(rider.velocity.x) < 165:
			return "jump"
		if at.x >= 583 and at.y > 694 and not _tried.has("map"):
			return "open_map"
		return ""
	# Leave time to recognise the key before the near edge of the woodpile.
	var takeoff := minf(-85.0, _bench.position.x - 0.9 * rider.velocity.x)
	if at.x < takeoff and rider.velocity.x > 175 and not _tried.has("brake"):
		return "brake"
	if at.x >= takeoff and at.x < 270 and not _tried.has("jump"):
		return "jump"
	if at.x >= 630 and at.x <= 831 and at.y < 515 and not GameManager.has_story_flag("first_village_chime"):
		return "attack"
	if at.x >= 665 and not _tried.has("map"):
		return "open_map"
	return ""
