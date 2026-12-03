extends Node2D

# Paint on a timber fingerpost: shelter, fast piste, archived mail.
var kind := 0

func _ready() -> void:
	var sign := preload("res://scripts/systems/TrailProp.gd").new()
	sign.kind = sign.Kind.SIGN
	sign.sign_kind = kind
	add_child(sign)
	z_as_relative = false
	z_index = -1
