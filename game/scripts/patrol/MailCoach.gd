extends Sprite2D

const COACH := preload("res://assets/generated/foregrounds/post_runner.webp")
const Contact := preload("res://scripts/systems/SnowContact.gd")


static func park(stop: Node2D) -> void:
	var carrier := new()
	carrier.name = "MailCoach"
	carrier.texture = COACH
	carrier.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	carrier.offset = Vector2(0, -177)
	carrier.scale = Vector2.ONE * 0.208
	carrier.z_as_relative = false
	carrier.z_index = -2
	carrier.self_modulate = Color("#cdd9df")
	stop.add_child(carrier)


func _physics_process(_delta: float) -> void:
	Contact.seat(self, 118, true, 4)
	set_physics_process(false)
