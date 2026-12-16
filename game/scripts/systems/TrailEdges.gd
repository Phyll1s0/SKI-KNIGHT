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
const SHELVES := ["HighStep*", "HighExitStep*", "UpperCorridor*",
	"SortingHatchEast", "MidPlat*", "MidBridge*", "DeepPlat*", "UpperExit*",
	"HighRidge*", "HighCorridor", "HiddenRoomFloor"]

static func piece(parent: Node2D, rect: Rect2, size: Vector2, sheet: Texture2D = SHEET) -> Sprite2D:
	var art := Sprite2D.new()
	art.texture = sheet
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.region_enabled = true
	art.region_filter_clip_enabled = true
	art.region_rect = rect
	art.scale = size / rect.size
	parent.add_child(art)
	return art

static func install(map: Node2D, zone: int, floor_at: Callable) -> void:
	const Span := preload("res://scripts/systems/TrailUnderpass.gd")
	if zone == 2:
		# Two broad openings frame the trench. Leave the vertical wind shaft clear.
		Span.beneath(map.get_node("TrenchGallery"), Span.GRANITE, 1610, 2188, floor_at, -5)
		Span.beneath(map.get_node("TrenchGallery"), Span.COMPASS, 2150, 2916, floor_at, -5)
		Span.beneath(map.get_node("WindShoulder"), Span.GRANITE, 3158, 3576, floor_at, -5, true)
	elif zone == 3:
		Span.beneath(map.get_node("ShelfA"), Span.MASONRY, 4600, 5274, floor_at, -5)
		Span.beneath(map.get_node("ShelfB"), Span.GRANITE, 6250, 6920, floor_at, -5, true)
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
		if zone == 4:
			depth = _dress_ice_shelf(col, shelf, size)
		elif zone != 0:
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
			shelf.self_modulate = [Color.WHITE,Color("#d1f1ff"),Color("#dce5ff"),Color("#ffe3d6")][zone]
		shelf.position.y = (depth - size.y) * 0.5 - 0.8
		shelf.z_index = -1
		var top := map.to_local(col.to_global(Vector2.UP * size.y * 0.5))

		var floor_y: float = floor_at.call(top.x, top.y)
		if is_inf(floor_y) and zone == 3: floor_y = 1100.0
		if is_inf(floor_y) or floor_y - top.y < depth: continue
		_add_spur(col, zone, size, floor_y - top.y)

static func _dress_ice_shelf(col: CollisionShape2D, shelf: Sprite2D, size: Vector2) -> float:
	var depth := clampf(size.x * 0.39, 32.0, 59.0)
	shelf.texture = preload("res://assets/generated/foregrounds/mine_beacons.webp")
	shelf.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shelf.region_rect = Rect2(9, 743, 601, 427)
	shelf.scale = Vector2(size.x, depth) / shelf.region_rect.size
	shelf.flip_h = int(col.global_position.x / 100) % 2 == 0
	shelf.self_modulate = Color("#99bfde")
	# A single continuous cap sits on the collider, not the icicle tips.
	var cap := Node2D.new()
	cap.name = "SnowCap"
	cap.position = -size * 0.5
	col.add_child(cap)
	var edge := PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0)])
	cap.draw.connect(func() -> void:
		preload("res://scripts/systems/Firn.gd").crest(cap, edge, 17.0, Color("#e7f5ff"), true)
	)
	return depth

static func _add_spur(col: CollisionShape2D, zone: int, size: Vector2, drop: float) -> void:
	# Recessed behind all routes; the white shelf alone carries the rider.
	if zone == 1: return # The patrol steps share the continuous western cirque wall.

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
	rock.position = Vector2(width * (0.064 if rock.flip_h else -0.064), (height - size.y) * 0.5 + 7)
	rock.z_index = -10
	rock.self_modulate = Color("#a4b9ce") if frame == 1 else Color("#acbccf")
	var veil := ShaderMaterial.new()
	veil.shader = preload("res://scripts/effects/SpurMist.gdshader")
	rock.material = veil
	col.add_child(rock)
