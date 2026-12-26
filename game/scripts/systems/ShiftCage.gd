extends "res://scripts/systems/InteractionTarget.gd"

# The red pennant belongs to a working cage below. Its reverse station
# appears only when the rider has actually brought that cage to the ridge.
const Rider := preload("res://scripts/player/RiderVisuals.gd")
const Light := preload("res://scripts/systems/PassLantern.gd")
const CAB := preload("res://assets/generated/foregrounds/shift_cage.webp")
const RATE := 0.34
const HEIGHT := 158.0

var key: String
var rising: bool
var rider: CharacterBody2D
var other: Area2D
var cabin: Sprite2D


static func install(map: Node2D, rooms: Array[Dictionary], lower: String, bottom: Vector2,
		upper: String, top: Vector2) -> void:
	var flag := "cage_" + lower
	var up = _station(map, bottom, flag, true)
	var down = _station(map, top, flag, false)
	up.other = down
	down.other = up
	for room in rooms:
		if room.id == lower:
			var exit: Dictionary = map.make_room_exit(flag + "_up", bottom, "up", upper, "shortcut")
			exit.passage_peer = top
			exit.survey_at_mouth = true
			room.exits.append(exit)
		elif room.id == upper:
			var entry: Dictionary = map.make_room_exit(flag + "_down", top, "down", lower, "shortcut", "", flag)
			entry.passage_peer = bottom
			entry.earned_descent = true
			room.exits.append(entry)


static func _station(map: Node2D, foot: Vector2, flag: String, upwards: bool) -> Area2D:
	var lift = new()
	lift.name = flag + ("_up" if upwards else "_down")
	lift.key = flag
	lift.rising = upwards
	lift.rider = map.get_node("Player")
	lift.collision_layer = 0
	lift.collision_mask = 0
	lift.monitoring = false
	lift.monitorable = false
	lift.position = map.to_local(foot)
	var label := Label.new()
	label.name = "PromptLabel"
	lift.add_child(label)
	map.add_child(lift)
	return lift


func _ready() -> void:
	add_to_group("chart_gate")
	visible = rising or GameManager.has_story_flag(key)
	z_index = -1
	prompt_label.text = "升井" if rising else "下井"
	cabin = Sprite2D.new()
	cabin.name = "Cab"
	cabin.centered = false
	cabin.texture = CAB
	cabin.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cabin.offset = -CAB.get_size() * Vector2(0.49, 0.962)
	cabin.scale = Vector2.ONE * (HEIGHT / CAB.get_height())
	add_child(cabin)
	Light.spill(cabin, Vector2(-43, -72) / cabin.scale, Vector2(112, 108), Light.AMBER, 0.55)


func _draw() -> void:
	# Anchor the moving eye to the shaft. The cable recedes into the dark
	# rather than ending in mid-air when a wider lantern is equipped.
	var eye := cabin.position + Vector2(0.0, -148.0)
	var wire := PackedVector2Array([eye, eye + Vector2.UP * 124, eye + Vector2.UP * 338])
	var steel := Color("#202739")
	var brass := Color("#a69176")
	draw_polyline_colors(wire, PackedColorArray([steel, steel, Color(steel, 0.0)]), 4.5, true)
	for i in wire.size():
		wire[i].x += 1.0
	draw_polyline_colors(wire, PackedColorArray([brass, brass, Color(brass, 0.0)]), 1.1, true)


func can_focus() -> bool:
	return visible and is_instance_valid(rider) and rider.is_on_floor() and not rider.is_traversing_depth() \
		and not rider._is_dead and not rider.aboard_balloon and within_reach(rider, 76)


func use_focused() -> void:
	if can_focus() and not get_tree().paused and not SceneManager.is_world_input_blocked():
		rider.enter_depth_passage(global_position, other.global_position + Vector2.UP * 24.5, self, true)


func board(_skier: CharacterBody2D, _start: Vector2, _destination: Vector2) -> void:
	SoundManager.play_pipe(0 if rising else 3)
	cabin.z_index = 2
	other.cabin.z_index = 2


func advance(entering: bool, depth: float, sprite: Sprite2D) -> void:
	var dock = self if entering else other
	dock.visible = true
	var sign_y := -1.0 if entering == rising else 1.0
	var step := smoothstep(0.0, 0.25, depth)
	dock.cabin.position.y = sign_y * smoothstep(0.25, 1.0, depth) * 106.0
	dock.queue_redraw()
	var sole: float = rider.get_node("CollisionShape2D").shape.get_rect().end.y
	var foot := Vector2.DOWN * sole
	var deck: Vector2 = dock.cabin.global_position + Vector2.UP * 19
	foot = foot.lerp(rider.to_local(deck), step)
	foot.y -= sin(step * PI) * 9
	sprite.scale = Rider.BASE_SCALE * (1.0 - 0.10 * step)
	sprite.position = foot - Vector2.DOWN * (sprite.get_rect().position.y + Rider.Skis.CONTACT_ROW) * sprite.scale.y
	sprite.rotation = 0.0
	sprite.modulate.a = 1.0
	sprite.frame = [0, 24, 1, 50, 4, 42, 6, 7, 51, 5, 54, 1, 24, 0][roundi(step * 13)]
	sprite.get_node("TwinSkis").visible = step < 0.32


func release(arrived: bool) -> void:
	cabin.z_index = 0
	other.cabin.z_index = 0
	cabin.position = Vector2.ZERO
	other.cabin.position = Vector2.ZERO
	queue_redraw()
	other.queue_redraw()
	rider.get_node("Sprite2D/TwinSkis").show()
	if arrived:
		SoundManager.play_pipe(3 if rising else 0)
		if rising and not GameManager.has_story_flag(key):
			GameManager.set_story_flag(key)
			SaveSystem.save()
	other.visible = not rising or GameManager.has_story_flag(key)
