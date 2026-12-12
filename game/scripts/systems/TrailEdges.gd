extends RefCounted

const SHEET := preload("res://assets/generated/terrain/track_edges.webp")
const SPURS := preload("res://assets/generated/animation/guardian_spurs.webp")
const SLATE := Rect2(28, 144, 726, 118)
const ICE := Rect2(784, 141, 724, 139)
const SUNSET := Rect2(25, 387, 732, 125)
const CAVE := Rect2(783, 388, 729, 128)
const PULLEY := Rect2(223, 628, 375, 332)
const POST := Rect2(1006, 562, 353, 424)
const REGIONS := [SLATE, ICE, SLATE, SUNSET, CAVE]
# Never dress invisible walls, shutters or the underside of a room as snow.
const SHELVES := ["HighStep*", "HighExitStep*", "UpperCorridor*", "RightClimbLanding",
	"SortingHatchEast", "MidPlat*", "MidBridge*", "DeepPlat*", "UpperExit*",
	"HighRidge*", "HighCorridor", "HighExitPlatform", "HiddenRoomFloor", "ShelfA", "ShelfB"]

static func piece(parent: Node2D, rect: Rect2, size: Vector2) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = SHEET
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = rect
	art.scale = size / rect.size
	parent.add_child(art)
	return art

static func install(map: Node2D, zone: int, floor_at: Callable) -> void:
	for body in map.get_children():
		if not body is StaticBody2D or body is AnimatableBody2D: continue
		if not SHELVES.any(func(pattern): return String(body.name).match(pattern)): continue
		var col := body.get_node_or_null("Col") as CollisionShape2D
		if not col or col.disabled or not col.shape is RectangleShape2D: continue
		for skin in body.get_children():
			if skin is Polygon2D or String(skin.name).ends_with("SurfaceSnow"):
				skin.hide()
		var size: Vector2 = col.shape.size
		var depth := clampf(size.x * 0.19, 20.0, size.y + 14.0)
		var shelf := piece(col, REGIONS[zone], Vector2(size.x, depth))
		shelf.name = "SnowShelf"
		if zone!=0:
			shelf.texture = preload("res://assets/generated/terrain/firn_section.webp")
			var span := minf(1490,size.x*3.3)
			shelf.region_rect = Rect2(fposmod(col.global_position.x*1.8,1536-span),12,span,370)
			shelf.scale = Vector2(size.x,depth+7) / shelf.region_rect.size
			depth += 7
			var rind := ShaderMaterial.new()
			rind.shader = preload("res://scripts/effects/ShelfRind.gdshader")
			rind.set_shader_parameter("cells",shelf.region_rect.size)
			rind.set_shader_parameter("seed_phase",col.global_position.x)
			shelf.material = rind
			shelf.self_modulate = [Color.WHITE,Color("#d1f1ff"),Color("#dce5ff"),Color("#ffe3d6"),Color("#9cbddc")][zone]
		shelf.position.y = (depth - size.y) * 0.5 - 0.8
		shelf.z_index = -1
		var top := map.to_local(col.to_global(Vector2.UP * size.y * 0.5))
		# The watchtower landing already sits on a timber trestle.
		if zone == 2 and body.name in [&"MidPlatC", &"HiddenRoomFloor", &"HighRidgeA"]: continue
		var dx := 0.0
		if body.name == &"ShelfA": dx = -172.0
		if body.name == &"ShelfB": dx = -135.0
		var floor_y: float = floor_at.call(top.x + dx, top.y)
		if is_inf(floor_y) and zone == 3: floor_y = 1100.0
		if is_inf(floor_y) or floor_y - top.y < depth: continue
		_add_spur(col, zone, size, floor_y - top.y, dx)

static func _add_spur(col: CollisionShape2D, zone: int, size: Vector2, drop: float, dx: float) -> void:
	# Recessed behind all routes; the white shelf alone carries the rider.
	if zone == 1: return # The patrol steps share the continuous western cirque wall.
	if zone == 2 and col.get_parent().name == &"MidPlatF":
		const ART := preload("res://scripts/systems/AlpineStructures.gd")
		var foot := Vector2(0, drop-size.y*0.5+100)
		ART.place(col,"WatchPier",ART.STONE_PIER,foot,Vector2(145,drop+93),Color("#a1b3c9"),-9)
		ART.place(col,"WatchSill",ART.PLANK,Vector2(0,22),Vector2(size.x*0.88,24),Color("#c1d2e0"),-8)
		return
	var frame := 1 if zone == 4 else (2 if zone == 3 else 0)
	var rock := Sprite2D.new()
	rock.name = "Buttress"
	rock.texture = SPURS
	rock.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rock.region_enabled = true
	rock.region_filter_clip_enabled = true
	rock.region_rect = Rect2(frame * 512, 532, 512, 466)
	var width := clampf(drop * 1.1, minf(180, size.x * 2.0), minf(650, size.x * 3.7))
	var height := drop + minf(width * 0.38, 105.0)
	rock.scale = Vector2(width, height) / rock.region_rect.size
	rock.flip_h = int(col.global_position.x / 100) % 2 == 0
	rock.position = Vector2(dx + width * (0.064 if rock.flip_h else -0.064), (height - size.y) * 0.5 + 7)
	rock.z_index = -10
	rock.self_modulate = Color("#a4b9ce") if frame == 1 else Color("#acbccf")
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://scripts/effects/SpurMist.gdshader")
	rock.material = veil
	col.add_child(rock)
