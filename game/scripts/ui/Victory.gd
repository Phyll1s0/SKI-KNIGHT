extends Control

const DAWN := preload("res://assets/generated/cg/final_boss_remnant_cg.png")
const Ink := preload("res://scripts/ui/SummitUI.gd")


func _ready() -> void:
	GameManager.game_completed.connect(_on_game_completed)
	$Dawn.texture = DAWN
	Ink.heading($VBox/Title, 54)
	Ink.style_button($VBox/EpilogueBtn)
	Ink.style_button($VBox/MenuBtn)


func _on_game_completed() -> void:
	await get_tree().create_timer(0.45, true).timeout
	# The departing map owns this HUD. Cover its room title, snow and gauges
	# until the scene transition replaces it, but stay below the global fade.
	get_parent().layer = 90
	move_to_front()
	$Dawn.modulate.a = 0.36
	show()
	get_tree().paused = true
	$VBox/EpilogueBtn.grab_focus()
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(
		$Dawn, "modulate:a", 1.0, 2.2)


func _on_main_menu_pressed() -> void:
	SceneManager.go_to("res://scenes/ui/MainMenu.tscn")


func _on_epilogue_pressed() -> void:
	SceneManager.go_to("res://scenes/maps/EndingVillage.tscn")
