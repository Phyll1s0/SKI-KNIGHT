extends "res://scripts/systems/InteractionTarget.gd"

func can_focus() -> bool:
	var rider := get_tree().get_first_node_in_group("player") as Node2D
	return rider != null and within_reach(rider, 85.0)

func use_focused() -> void:
	SceneManager.go_to("res://scenes/maps/IntroCabin.tscn", "FromVillage")
