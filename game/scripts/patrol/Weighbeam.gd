extends Node2D

# The wagon must physically remain on this deck until the beam settles.
# A skater alone, an airborne sleigh, or a fast pass leaves no reading.
const Gear := preload("res://scripts/systems/TrailHardware.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Land := preload("res://scripts/patrol/Relief.gd")
var data: Dictionary
var rider: CharacterBody2D
var platens: Array[Sprite2D] = []
var seats := PackedVector2Array()
var beam: Polygon2D
var balance := 0.0
var load_share := 0.0

func _ready() -> void:
	z_index = -1
	var wing := get_parent()
	beam = Art.plant(wing, wing.ground, position.x, Art.SCALE)
	for side: int in [-1, 1]:
		var deck := Gear.new()
		deck.part = Gear.Part.LIFT
		# Both plates meet on the same pin, even at a change in grade.
		var tip := Land.foot(wing.ground, position.x + side * 200.0)
		var span := transform.affine_inverse() * tip
		seats.append(span * 0.5)
		deck.rotation = (span * side).angle()
		add_child(deck)
		deck.scale.x *= (span.length() + 1.0) / Gear.SIZES[Gear.Part.LIFT].x
		platens.append(deck)
	if GameManager.has_story_flag(data.flag):
		balance = 1.0
		load_share = 1.0
		set_physics_process(false)
	_pose()

func _pose() -> void:
	for i in platens.size():
		platens[i].position = seats[i] + Vector2.DOWN * (16.0 + 3 * load_share + 2 * balance)
	var strain := load_share * 0.47 + balance * 0.53
	beam.material.set_shader_parameter("charge", strain)
	beam.modulate = Color("#8dabc8").lerp(Color("#ffe3b9"), strain)

func _physics_process(dt: float) -> void:
	var rolling := false
	var tow := get_parent().get_node_or_null("Tow"+data.needs)
	if is_instance_valid(tow) and tow.visible and tow.modulate.a>0.4 and rider.is_on_floor() and not rider._is_dead:
		var contact: Vector2 = to_local(tow.vehicle.global_position)
		rolling = absf(contact.y) < 20 and absf(contact.x) < 184
	var signed_in := not data.has("requires") or GameManager.has_story_flag(data.requires)
	var settled := signed_in and rolling and absf(rider.velocity.x) < 64
	var pressure := move_toward(load_share, 1 if rolling else 0, dt * 8)
	var next := move_toward(balance, 1 if settled else 0, dt * 5)
	if next == balance and pressure == load_share:
		return
	load_share = pressure
	balance = next
	_pose()
	if balance==1:
		set_physics_process(false)
		GameManager.set_story_flag(data.flag)
		SoundManager.play_home_bell(true)
		SaveSystem.save()
