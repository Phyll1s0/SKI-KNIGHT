extends GPUParticles2D

@onready var ice_slash: Sprite2D = $IceSlash


# Place the contact fleck on the struck side. A hit is not a second swing.
func strike(origin: Vector2, source: Vector2) -> void:
	var side := 1.0 if source.x < origin.x else -1.0
	global_position = origin+Vector2(-side*11,-4)
	ice_slash.flip_h = side > 0
	ice_slash.rotation = -side*0.34
	ice_slash.scale = Vector2(0.085,0.13)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(ice_slash,"scale",Vector2(0.13,0.20),0.095).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(ice_slash,"position",Vector2(side*8,-3),0.12)
	tween.tween_property(ice_slash,"modulate:a",0.0,0.105).set_delay(0.025)
	emitting = true
	finished.connect(queue_free,CONNECT_ONE_SHOT)
