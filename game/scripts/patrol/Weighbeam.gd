extends Node2D

# The wagon must physically remain on this deck until the beam settles.
# A skater alone, an airborne sleigh, or a fast pass leaves no reading.
const Gear := preload("res://scripts/systems/TrailHardware.gd")
var data: Dictionary
var rider: CharacterBody2D
var platens: Array[Sprite2D] = []
var needle: Sprite2D
var balance := 0.0

func _ready() -> void:
	z_index = -1
	for side in [-1,1]:
		var deck := Gear.new()
		deck.part = Gear.Part.LIFT
		deck.position = Vector2(side*100,18)
		add_child(deck)
		platens.append(deck)
	needle = Gear.new()
	needle.part = Gear.Part.GAUGE
	needle.position = Vector2(0,2)
	add_child(needle)
	if GameManager.has_story_flag(data.flag):
		balance=1.0
		set_physics_process(false)
	_pose()

func _pose() -> void:
	for deck in platens:
		deck.position.y = 18 + 5*balance
	needle.rotation = lerpf(-0.14,0.19,balance)
	needle.modulate = Color("#899fbc").lerp(Color("#ffe2a3"),balance)

func _physics_process(dt: float) -> void:
	var stationary := false
	var tow := get_parent().get_node_or_null("Tow"+data.needs)
	if is_instance_valid(tow) and tow.visible and tow.modulate.a>0.4 and rider.is_on_floor() and not rider._is_dead:
		var contact: Vector2 = to_local(tow.vehicle.global_position)
		stationary = absf(contact.y)<20 and absf(contact.x)<184 and absf(rider.velocity.x)<64
	var next := move_toward(balance,1 if stationary else 0,dt*5)
	if next==balance: return
	balance=next
	_pose()
	if balance==1:
		set_physics_process(false)
		GameManager.set_story_flag(data.flag)
		SoundManager.play_home_bell(true)
		SaveSystem.save()
