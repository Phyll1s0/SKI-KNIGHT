extends "res://scripts/systems/BaseMap.gd"

func _ready() -> void:
	super._ready()
	GameManager.enter_room(scene_file_path, "intro_cabin", "山脚小屋")
	# The tabletop is a jumpable prop, not a separate storey.
	$PaperNote.countertop = $Table
	$HUD/TrailGauge.hide()
	$Player/Camera2D.limit_top = 294
	$DoorPortal.hide()
	$SavePointStart/TrailProp.hide()
	$MapLoft.z_index = -2
	$LoftStep.z_index = -2
	var scenery := Node2D.new()
	scenery.z_index = -4
	scenery.draw.connect(_draw_joinery.bind(scenery))
	add_child(scenery)

func _draw_joinery(c: Node2D) -> void:
	const TIMBER := Color("#442c26")
	const LIGHT := Color("#b8764b")
	c.draw_rect(Rect2(-16,818,1310,260),Color("#131822"))
	var timber: Texture2D = $Background.texture
	for x in [240, 400, 473, 551, 627, 946]:
		var y := 710 if x < 451 else (641 if x < 603 else 564)
		c.draw_texture_rect_region(timber, Rect2(x - 6, y, 12, 790 - y), Rect2(197,406,30,350))
		c.draw_line(Vector2(x - 5,y),Vector2(x - 5,789),LIGHT,1.5)
		var dx := 30 if x in [240,473,627] else -30
		c.draw_line(Vector2(x,y + 45),Vector2(x + dx,y + 8),TIMBER,7,true)
	c.draw_texture_rect_region(timber, Rect2(219,710,202,14), Rect2(310,615,552,36))
	c.draw_line(Vector2(1042,790),Vector2(1165,790),Color("#fff2cf"),2,true)
