extends Node2D

const FIXTURES := preload("res://assets/generated/foregrounds/pass_fixtures.webp")
var station := ""
var phase := 0.0
var _satchels: Array[Sprite2D] = []


static func hang_mail(parent: Node2D, foot: Vector2) -> Array[Sprite2D]:
	const Wing := preload("res://scripts/systems/SurveyWing.gd")
	const SIZE := 0.16
	var stand := Sprite2D.new()
	stand.name = "DispatchRack"
	stand.texture = preload("res://assets/generated/foregrounds/postal_rack.webp")
	stand.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	stand.offset.y = 512 - 947
	stand.scale = Vector2.ONE * SIZE
	stand.position = foot + Vector2.DOWN * 4
	stand.z_index = -1
	parent.add_child(stand)
	var bags: Array[Sprite2D] = []
	for hook in [320, 607, 928, 1218]:
		var bag := Sprite2D.new()
		bag.texture = Wing.PARTS
		bag.texture_filter = stand.texture_filter
		bag.region_enabled = true
		bag.region_filter_clip_enabled = true
		bag.region_rect = Wing.PIECES[Wing.BAG]
		bag.centered = false
		bag.offset = Vector2(-144, -23)
		bag.position = Vector2(hook - 768, 425 - 947)
		stand.add_child(bag)
		bags.append(bag)
	return bags


static func fixture(canvas: Node2D, type: String, foot: Vector2) -> void:
	var source := Rect2(384 if type == "thaw" else 0,0,384,320)
	var size := Vector2(165,137.5)
	canvas.draw_texture_rect_region(FIXTURES,Rect2(foot-Vector2(size.x/2,size.y*315/320),size),source)

func _ready() -> void:
	if station == "mail":
		_satchels = hang_mail(self, Vector2.ZERO)
	set_process(station in ["mail","echo"])

func _process(delta: float) -> void:
	if not get_viewport_rect().grow(240).has_point(get_global_transform_with_canvas().origin):
		return
	phase = fmod(phase+delta,TAU*4)
	if station == "mail":
		for i in _satchels.size():
			_satchels[i].rotation = sin(phase + i) * 0.05
	else:
		queue_redraw()

func _draw() -> void:
	const Art := preload("res://scripts/systems/AlpineStructures.gd")
	const Bell := preload("res://scripts/systems/RescueBell.gd")
	match station:
		"echo":
			for x in [-78,78]:
				draw_texture_rect_region(Art.PIERS,Rect2(x-21,-117,42,121),Art.TIMBER_PIER)
			draw_texture_rect_region(Art.SHEET,Rect2(-100,-132,200,22),Art.PLANK)
			for i in 3:
				var pin := Vector2(-51+i*51,-111)
				var drop := 23.0 + i*11
				var angle := sin(phase*4-i)*0.14
				draw_set_transform(pin,angle)
				draw_line(Vector2.ZERO,Vector2(0,drop+2),Color("#a48964"),2.5,true)
				var size := Vector2(22,39)*(1+i*0.14)
				draw_texture_rect_region(Bell.WOOD,Rect2(-size.x/2,drop,size.x,size.y),Bell.BELL)
			draw_set_transform(Vector2.ZERO)
		"thaw","sail":
			fixture(self,station,Vector2.ZERO)
		"crown":
			Art.stamp(self,Art.HUT,Vector2(0,6),Vector2(145,165),Color("#c4d5e4"))
