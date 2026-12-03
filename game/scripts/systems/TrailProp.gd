extends Sprite2D

enum Region { CABIN, TIMBER, GLACIER, SUMMIT }
enum Kind { LETTER, SUPPLIES, STELE, REST, ENTRANCE, SIGN }

@export var kind: Kind = Kind.LETTER
var region: Region = Region.TIMBER
var sign_kind := 0
var compact := false
var timbered := false
var barrier: Sprite2D

func _ready() -> void:
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor.scene_file_path.begins_with("res://scenes/maps/"):
			region = _region_for_map(ancestor.scene_file_path.get_file().get_basename())
			break
		ancestor = ancestor.get_parent()
	hframes = 4
	var factor := 1.0
	if kind <= Kind.SUPPLIES:
		texture = preload("res://assets/generated/foregrounds/trail_stations.png")
		vframes = 2
		frame = int(kind) * hframes + int(region)
		factor = 0.37 if kind == Kind.SUPPLIES else 0.29
	else:
		texture = preload("res://assets/generated/foregrounds/alpine_waymarks.webp")
		vframes = 3
		match kind:
			Kind.STELE:
				frame = maxi(0, int(region) - 1)
				factor = 0.31 if region == Region.TIMBER else 0.38
			Kind.REST:
				frame = 3
				factor = 0.31
			Kind.ENTRANCE:
				frame = 8 if timbered else 8 + [3,0,1,2][region]
				factor = 0.52 if compact else 0.68
			Kind.SIGN:
				frame = 4 + clampi(sign_kind, 0, 2)
				factor = 0.29
	centered = false
	offset = Vector2(-texture.get_width() / 8.0, -float(texture.get_height()) / vframes)
	scale = Vector2.ONE * factor
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if kind == Kind.ENTRANCE:
		if region != Region.CABIN and not compact:
			_embed_in_ridge()
		var shoulders := ShaderMaterial.new()
		shoulders.shader = preload("res://scripts/effects/CaveShoulders.gdshader")
		material = shoulders
		barrier = Sprite2D.new()
		barrier.name = "TimberBarrier"
		barrier.texture = texture
		barrier.hframes = hframes
		barrier.vframes = vframes
		barrier.frame = 7
		barrier.centered = false
		barrier.offset = offset
		barrier.scale = Vector2(0.64, 0.57)
		barrier.hide()
		add_child(barrier)

func _embed_in_ridge() -> void:
	var ridge := Sprite2D.new()
	ridge.name = "RockShoulder"
	ridge.texture = preload("res://assets/generated/foregrounds/alpine_treeline.webp")
	ridge.hframes = 3
	ridge.vframes = 2
	ridge.frame = 4 if region == Region.GLACIER else 5
	ridge.centered = false
	ridge.offset = Vector2(-220,-410)
	ridge.scale = Vector2(1.12,0.88)
	var west := get_parent().name == &"PortalBack" or global_position.x < 60
	ridge.position = Vector2(-145 if west else 145, 19)
	ridge.flip_h = west
	ridge.self_modulate = Color("#a6b7c7") if region == Region.GLACIER else Color("#bdc4ca")
	ridge.show_behind_parent = true
	add_child(ridge)

func set_barred(closed: bool) -> void:
	if barrier != null:
		barrier.visible = closed

func _physics_process(_delta: float) -> void:
	# Anchor the illustration, not the authored interaction area or map marker.
	var query := PhysicsRayQueryParameters2D.create(global_position + Vector2.UP * 20.0,
			global_position + Vector2.DOWN * 72.0, 1)
	var floor_hit := get_world_2d().direct_space_state.intersect_ray(query)
	if not floor_hit.is_empty() and floor_hit.normal.y < -0.45:
		global_position.y = floor_hit.position.y + 2.0
	set_physics_process(false)

func _region_for_map(map_name: String) -> Region:
	match map_name:
		"IntroCabin", "EndingVillage": return Region.CABIN
		"GlacierMaze", "GlacierWeighhouse", "IceCave", "UnderIceWorks", "ChainFoundry", "SurveyLake", "EastCirque": return Region.GLACIER
		"SnowyPeak", "NorthTraverse": return Region.SUMMIT
		_: return Region.TIMBER

func set_depleted(depleted: bool) -> void:
	self_modulate = Color(0.55, 0.65, 0.72) if depleted else Color.WHITE
