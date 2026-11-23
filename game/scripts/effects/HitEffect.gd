extends GPUParticles2D

@onready var ice_slash: Sprite2D = $IceSlash


func _ready() -> void:
	if ice_slash == null:
		return
	ice_slash.rotation = randf_range(-0.30, 0.30)
	ice_slash.scale = Vector2.ONE * randf_range(0.30, 0.38)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(ice_slash, "scale", ice_slash.scale * 1.24, 0.30)
	tween.tween_property(ice_slash, "modulate:a", 0.0, 0.30)
