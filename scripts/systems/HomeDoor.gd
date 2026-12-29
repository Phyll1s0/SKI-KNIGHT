extends "res://scripts/systems/InteractionTarget.gd"

func can_focus() -> bool:
	var rider := SceneManager.current_rider()
	return rider != null and within_reach(rider, 85.0)

func use_focused() -> void:
	SceneManager.go_to("res://scenes/maps/IntroCabin.tscn", "FromVillage")
