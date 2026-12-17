extends Control

const DAWN := preload("res://assets/generated/cg/final_boss_remnant_cg.png")
const PASS := preload("res://assets/generated/cg/five_station_dawn.webp")
const REUNION := preload("res://assets/generated/backgrounds/foothill_reunion.webp")
const Fate := preload("res://scripts/systems/SummitFate.gd")
const Ink := preload("res://scripts/ui/SummitUI.gd")


func _ready() -> void:
	GameManager.game_completed.connect(_on_game_completed)
	$Dawn.texture = DAWN
	Ink.heading($VBox/Title, 54)
	Ink.style_button($VBox/EpilogueBtn)
	Ink.style_button($VBox/MenuBtn)


func _compose(tier: Fate.Tier) -> void:
	$Dawn.material = null
	match tier:
		Fate.Tier.LAMPS:
			$Dawn.texture = PASS
			Ink.set_title($VBox/Title, "灯火连山")
			$VBox/Sub.text = "五站灯火一路亮到山口，\n两道鞍口同时回了铃。"
			$VBox/EndingText.text = "铁匠铺的小伙计系好了牵绳，\n邮站的姑娘盖下第一枚早戳。\n炉边那根红绳轻轻一抖，\n这回，整条山路都听见了。"
			var dusk := ShaderMaterial.new()
			dusk.shader = preload("res://scripts/effects/PassLights.gdshader")
			$Dawn.material = dusk
			create_tween().tween_method(func(t: float): dusk.set_shader_parameter("reply", t), -0.1, 1.1, 3.2)
		Fate.Tier.AURORA:
			$Dawn.texture = REUNION
			Ink.set_title($VBox/Title, "第六张底片")
			$VBox/Sub.text = "白夜散尽了。极光落进山脚的窗子，\n第一辆药橇滑出了新痕。"
			$VBox/EndingText.text = "五张旧底片并排晾在炉火边。\n我支好木架，给师父留了个位置。\n今晚，整座山都不用再有人独守到天亮。"
		_:
			$Dawn.texture = DAWN
			Ink.set_title($VBox/Title, "第一束晨光")
			$VBox/Sub.text = "霜冠落进了深雪。天刚亮，\n第一辆药橇已经过了山口。"
			$VBox/EndingText.text = "我把岚爪交还的牵绳系上第二辆药橇。\n炉边摆着两只碗。\n这回，师父不用再一个人去顶风口了。"


func _on_game_completed() -> void:
	add_to_group("victory_sequence")
	await get_tree().create_timer(0.45, true).timeout
	get_tree().paused = true
	# The departing map owns this HUD. Cover its room title, snow and gauges
	# until the scene transition replaces it, but stay below the global fade.
	get_parent().layer = 90
	move_to_front()
	_compose(Fate.ending())
	$Dawn.modulate.a = 0.36
	show()
	$VBox/EpilogueBtn.grab_focus()
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(
		$Dawn, "modulate:a", 1.0, 2.2)


func _on_main_menu_pressed() -> void:
	SceneManager.go_to("res://scenes/ui/MainMenu.tscn")


func _on_epilogue_pressed() -> void:
	SceneManager.go_to("res://scenes/maps/EndingVillage.tscn")
