extends Sprite2D

enum Region { CABIN, TIMBER, GLACIER, SUMMIT }
enum Kind { LETTER, SUPPLIES, STELE, REST, ENTRANCE, SIGN, OUTFITTER }

const Contact := preload("res://scripts/systems/SnowContact.gd")
const POWDER_FOOT := preload("res://scripts/effects/PowderFoot.gdshader")
const WAYMARKS := preload("res://assets/generated/foregrounds/alpine_waymarks.webp")
const OUTFITTERS := preload("res://assets/generated/foregrounds/trail_outfitters.webp")
const ROCK_MOUTHS := preload("res://assets/generated/terrain/recessed_mouths.webp")
const PIT_MOUTHS := preload("res://assets/generated/foregrounds/pit_thresholds.webp")
const Lantern := preload("res://scripts/systems/PassLantern.gd")

@export var kind: Kind = Kind.LETTER
var region: Region = Region.TIMBER
var sign_kind := 0
var _bank_props := false
var _indoors := false
var compact := false
var wayfinder := false
var keeper_index := -1
var timbered := false
var barrier: Sprite2D
var rock: Polygon2D
var _window: ShaderMaterial
var _unread_light: PointLight2D
var _breath := 0.0

func _ready() -> void:
	var ancestor := get_parent()
	var highlands := false
	var mine := false
	while ancestor != null:
		if ancestor.scene_file_path.begins_with("res://scenes/maps/"):
			var map_name := ancestor.scene_file_path.get_file().get_basename()
			region = _region_for_map(map_name)
			_indoors = map_name == "IntroCabin"
			const Clearing := preload("res://scripts/systems/BellClearing.gd")
			if map_name == "BlizzardHighlands" and kind == Kind.ENTRANCE and get_parent().name in [&"TrailMouth", &"Shutter"]:
				_fit_sail_loft()
				return
			if map_name == "GlacierMaze" and kind == Kind.ENTRANCE and get_parent().name in [&"TrailMouth", &"Shutter", &"SledHatch"]:
				_fit_ice_house(get_parent().name == &"SledHatch")
				return
			if map_name in ["TestMap", "PackTraverse"] and Clearing.SIGNS.has(get_parent().name):
				Clearing.set_mark(self, get_parent().name)
				_bank_props = true
				return
			if map_name == "TestMap" and kind == Kind.ENTRANCE:
				if get_parent().name == &"PortalToGlacier":
					_fit_post_gate()
					return
				if Clearing.DOORS.has(get_parent().name):
					_fit_post_hut(Clearing.DOORS[get_parent().name])
					return
			if map_name == "SnowyPeak" and kind == Kind.ENTRANCE and get_parent().name == &"PortalExit":
				# The village arch IS the exit. Pin its threshold to the trigger
				# rather than crossfading two opaque skies behind a third cave.
				texture = load("res://assets/generated/foregrounds/bellward.webp")
				texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				centered = false
				offset = Vector2(-1232, -683)
				scale = Vector2.ONE * 0.69
				z_index = -12
				_install_barrier(true)
				Lantern.spill(self, Vector2(0,-30), Vector2(175, 105), Lantern.AMBER, 0.5)
				return
			if region == Region.SUMMIT and _dress_summit():
				_bank_props = true
				return
			mine = map_name in ["IceCave", "UnderIceWorks", "ChainFoundry"]
			if mine and kind == Kind.STELE:
				texture = load("res://assets/generated/foregrounds/slate_icewall.webp")
				region_enabled = true
				region_filter_clip_enabled = true
				region_rect = Rect2(22, 130, 487, 853)
				offset.y = -region_rect.size.y * 0.5 + 62.0
				scale = Vector2.ONE * 0.115
				z_index = -2
				texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
				return
			_bank_props = map_name in ["TestMap","GlacierMaze"]
			highlands = map_name == "BlizzardHighlands"
			break
		ancestor = ancestor.get_parent()
	hframes = 4
	var factor := 1.0
	var natural := kind == Kind.ENTRANCE and not timbered and (region in [Region.GLACIER, Region.SUMMIT] or highlands)
	if keeper_index >= 0:
		texture = preload("res://assets/generated/foregrounds/keeper_thresholds.webp")
		hframes = 2
		vframes = 2
		frame = keeper_index
		factor = [0.38, 0.42, 0.44, 0.49][frame]
		self_modulate = [Color("#cfedff"), Color("#d1dfed"), Color("#99c0dd"), Color("#fff2e8")][frame]
		natural = true
	elif kind <= Kind.SUPPLIES:
		texture = preload("res://assets/generated/foregrounds/trail_stations.png")
		vframes = 2
		frame = int(kind) * hframes + int(region)
		factor = 0.325 if kind == Kind.SUPPLIES else 0.29
		if kind == Kind.SUPPLIES and _bank_props and region == Region.TIMBER:
			# Keep the interaction point on the piste; the kit sits beside it.
			position.x += 38.0 if get_parent().name == &"SupplyPointBellShelter" else -42.0
	elif kind == Kind.OUTFITTER:
		texture = OUTFITTERS
		hframes = 2
		frame = 0 if get_parent().shop_role == 1 else 1
		factor = 0.204 if frame == 0 else 0.184
		self_modulate = Color("#cad2d8") if highlands else Color("#dae4ed")
	elif kind == Kind.SIGN and sign_kind == 1 and (region == Region.GLACIER or highlands):
		texture = preload("res://assets/generated/foregrounds/pass_fixtures.webp")
		hframes = 2
		vframes = 2
		frame = 2 if highlands else 3
		factor = 0.27
	elif wayfinder:
		texture = load("res://assets/generated/foregrounds/wayfinder_arches.webp")
		hframes = 2
		frame = 1 if region == Region.SUMMIT else 0
		factor = 0.26
		natural = true
		self_modulate = Color("#ebdcdd") if frame == 1 else Color("#c8d4ec")
	elif natural and mine:
		texture = PIT_MOUTHS
		hframes = 2
		frame = 1 if compact else 0
		factor = 0.283 if compact else 0.34
		self_modulate = Color("#bed5eb")
	elif natural:
		texture = ROCK_MOUTHS
		hframes = 2
		frame = 1 if region == Region.SUMMIT else 0
		factor = 0.43 if compact else 0.62
		self_modulate = Color("#d2d6dc") if highlands else Color.WHITE
	else:
		texture = WAYMARKS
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
	offset = Vector2(-float(texture.get_width()) / (2 * hframes), -float(texture.get_height()) / vframes)
	if keeper_index >= 0:
		# The arched lintels are asymmetric. Pin their openings, not the enclosing rocks.
		offset += [Vector2(-4,63), Vector2(14,59), Vector2(-4,51), Vector2(6,51)][frame]
	elif wayfinder:
		offset.y = -771
	elif texture == PIT_MOUTHS:
		# Both adits share the same sill, above the transparent atlas margin.
		offset.y = -644
	elif natural:
		offset.y += 10.0
	elif kind == Kind.OUTFITTER:
		offset.y = -677
	scale = Vector2.ONE * factor
	if natural:
		if texture == ROCK_MOUTHS: scale.y *= 1.12
		if get_parent().name == &"PortalBack":
			scale.x *= -1.0
		rock = preload("res://scripts/effects/RecessedRock.gd").new()
		rock.name = "BankedRock"
		rock.self_modulate = self_modulate
		add_child(rock)
	elif kind == Kind.OUTFITTER:
		if frame == 1: scale.x *= -1.0
		var glass := Vector2(427,270) if frame == 0 else Vector2(248,340)
		Lantern.spill(self, offset + glass, Vector2(113, 92), Lantern.AMBER, 0.42, -5, -1)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS if texture == PIT_MOUTHS else CanvasItem.TEXTURE_FILTER_LINEAR
	if kind == Kind.ENTRANCE:
		if not natural:
			if region != Region.CABIN and not compact:
				_embed_in_ridge()
			var shoulders := ShaderMaterial.new()
			shoulders.shader = preload("res://scripts/effects/CaveShoulders.gdshader")
			material = shoulders
		_install_barrier(natural)

func _fit_post_hut(cell: int) -> void:
	get_parent().get_node("Bell").hide()
	centered = false
	texture = preload("res://scripts/systems/BellClearing.gd").HUTS
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hframes = 2
	vframes = 2
	frame = cell
	offset = Vector2(-319, -601 if cell < 2 else -569)
	scale = Vector2.ONE * [0.34, 0.276, 0.255, 0.272][cell]
	self_modulate = Color("#e2e6ec")
	_install_barrier(false)
	if cell == 3:
		_fit_grille(Vector2(0.41, 0.46))
	else:
		barrier.scale = Vector2(0.49, 0.42)
	var view := "snow_mountain_parallax_dawn.png"
	var sky := Vector2(0.52, 0.53)
	var span := Vector2(0.35, 0.37)
	match get_parent().name:
		&"PostArch", &"RoofDispatch":
			view = "postal_sunrise.webp"
		&"TrailMouth", &"Shutter", &"RearEntry", &"RearExit":
			view = "postal_vaults.webp"
			sky = Vector2(0.5, 0.78)
			span.y = 0.235
		&"DeepMouth", &"LoftMouth":
			view = "back_mountain_galleries.webp"
			sky.y = 0.1
			span.y = 0.155
	glimpse(load("res://assets/generated/backgrounds/" + view), sky, span)
	_window.set_shader_parameter("center", Vector2(0.50, 0.80 if cell < 2 else 0.73))
	_window.set_shader_parameter("aperture", Vector2(0.224, 0.37))
	_window.set_shader_parameter("tuck_sides", false)


func _fit_sail_loft() -> void:
	get_parent().get_node("Bell").hide()
	texture = load("res://assets/generated/foregrounds/sailmakers_loft.png")
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	offset = Vector2(-630, -1196)
	scale = Vector2.ONE * 0.145
	self_modulate = Color("#d6e2fa")
	_install_barrier(false)
	_fit_grille(Vector2(1.20, 0.83))


func _fit_grille(sizing: Vector2) -> void:
	const Poles := preload("res://scripts/systems/AlpineStructures.gd")
	barrier.hframes = 1
	barrier.vframes = 1
	barrier.texture = Poles.GATES
	barrier.region_enabled = true
	barrier.region_rect = Poles.GRILLE
	barrier.region_filter_clip_enabled = true
	barrier.offset = Vector2(-Poles.GRILLE.size.x / 2.0, -Poles.GRILLE.size.y)
	barrier.scale = sizing


func _fit_ice_house(haul: bool) -> void:
	# A short arch under the west trestle and a full lintel at the sled pass.
	# The hanging lamps are already painted into both frames.
	get_parent().get_node("Bell").hide()
	texture = preload("res://assets/generated/foregrounds/wayside_works.webp")
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vframes = 2
	hframes = 2
	frame = 0 if haul else 1
	# The downhill foot of the camp arch rests on the flat below the lip.
	offset = Vector2(-309, -566 if haul else -496)
	scale = Vector2.ONE * (0.29 if haul else 0.185)
	_install_barrier(false)
	barrier.scale = Vector2(1.14, 0.88)
	var view := "glacier_gorge.webp" if haul else "ice_aqueduct.webp"
	glimpse(load("res://assets/generated/backgrounds/" + view), Vector2(0.55, 0.56), Vector2(0.23, 0.36))


func _fit_post_gate() -> void:
	# Match the same fork as Portal._enter_pass, including pre-patrol saves.
	var forest := preload("res://scripts/patrol/PatrolLinks.gd").needs_pass("ForestPost")
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	vframes = 2
	if forest:
		texture = load("res://assets/generated/foregrounds/wayside_valleys.webp")
		hframes = 3
		offset = Vector2(-257, -484)
		scale = Vector2.ONE * 0.39
		Lantern.spill(self, Vector2(-103, -112), Vector2(166, 126), Lantern.AMBER, 0.38)
	else:
		texture = load("res://assets/generated/foregrounds/wayside_works.webp")
		hframes = 2
		offset = Vector2(-309, -567)
		scale = Vector2.ONE * 0.35
		Lantern.spill(self, Vector2(0, -117), Vector2(182, 127), Lantern.BLUE, 0.42)
	_install_barrier(false)
	barrier.scale = Vector2(0.39, 0.34)
	var view := "fir_hospice.webp" if forest else "glacier_gorge.webp"
	glimpse(load("res://assets/generated/backgrounds/" + view),
		Vector2(0.20, 0.55) if forest else Vector2(0.62, 0.28), Vector2(0.22, 0.42))

func _dress_summit() -> bool:
	if kind == Kind.SIGN and sign_kind == 1:
		Lantern.fit(self, Lantern.ARROW, 63, Vector2(196, 571))
		return true
	if kind not in [Kind.STELE, Kind.REST]: return false
	texture = load("res://assets/generated/foregrounds/summit_relics.webp")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	region_enabled = true
	region_filter_clip_enabled = true
	centered = false
	if kind == Kind.REST:
		region_rect = Rect2(760, 559, 753, 449)
		offset = Vector2(-374, -428)
		scale = Vector2.ONE * 0.145
	else:
		match get_parent().entry_id:
			"king_is_last_gate":
				region_rect = Rect2(807, 144, 643, 358)
				offset = Vector2(-314, -341)
				scale = Vector2.ONE * 0.145
			"new_road_marker":
				region_rect = Rect2(14, 640, 683, 362)
				offset = Vector2(-304, -339)
				scale = Vector2.ONE * 0.174
			_:
				region_rect = Rect2(155, 3, 458, 504)
				offset = Vector2(-212, -493)
				scale = Vector2.ONE * 0.151
	return true

func _install_barrier(natural: bool) -> void:
	barrier = Sprite2D.new()
	barrier.name = "TimberBarrier"
	barrier.texture = WAYMARKS
	barrier.hframes = 4
	barrier.vframes = 3
	barrier.frame = 7
	barrier.centered = false
	barrier.offset = Vector2(-160, -240)
	barrier.scale = Vector2(0.71, 0.39) if natural else Vector2(0.64, 0.57)
	if texture == PIT_MOUTHS:
		barrier.scale = Vector2(1.03, 0.62)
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

# Project the other side onto the hollow, including when a banked portal
# replaces its sprite with a fitted polygon on the first physics frame.
func glimpse(view: Texture2D, sight: Vector2, field: Vector2) -> void:
	_window = ShaderMaterial.new()
	_window.shader = preload("res://scripts/effects/WellThreshold.gdshader")
	_window.set_shader_parameter("destination", view)
	_window.set_shader_parameter("grid", Vector2(hframes, vframes))
	_window.set_shader_parameter("sight", sight)
	_window.set_shader_parameter("field", field)
	_window.set_shader_parameter("focus", 0.52)
	_window.set_shader_parameter("boarded", barrier.visible)
	if wayfinder:
		_window.set_shader_parameter("aperture", Vector2(0.46,0.42))
	elif timbered:
		_window.set_shader_parameter("aperture", Vector2(0.28,0.53))
		_window.set_shader_parameter("tuck_sides", true)
	else:
		_window.set_shader_parameter("center", Vector2(0.50,0.69))
		_window.set_shader_parameter("aperture", Vector2(0.33,0.49))
	if rock != null:
		rock.material = _window
	else:
		material = _window

func set_barred(closed: bool) -> void:
	if barrier != null:
		barrier.visible = closed
	if _window:
		_window.set_shader_parameter("boarded", closed)

func fit_rock_to_floor() -> void:
	if rock != null:
		rock.fit(self)
		self_modulate.a = 0.0

func warm_corner(rider: Node2D, unread: bool, delta: float) -> void:
	if not unread:
		if _unread_light:
			_unread_light.queue_free()
			_unread_light = null
		return
	var near := rider and absf(rider.global_position.x - global_position.x) < 730
	if not _unread_light:
		if not near or not is_visible_in_tree(): return
		var corner := get_rect().position + get_rect().size * (Vector2(0.63,0.33) if kind == Kind.LETTER else Vector2(0.5,0.46))
		var span := Vector2(53,41) if kind == Kind.LETTER else Vector2(74,86)
		if kind == Kind.SUPPLIES:
			corner = get_rect().position + get_rect().size * Vector2(0.87, 0.43)
			span = Vector2(54, 48)
		_unread_light = Lantern.spill(self, corner, span, Lantern.AMBER, 0, -4, 1)
	_unread_light.enabled = near
	if near:
		_breath = fmod(_breath + delta * 2.35, TAU)
		_unread_light.energy = 0.37 - 0.26 * cos(_breath)

func _physics_process(_delta: float) -> void:
	# Anchor the illustration, not the authored interaction area or map marker.
	var width := [40, 58, 68, 62, 112, 32, 114][kind] as int
	var high := region == Region.SUMMIT and _bank_props
	if high: width = roundi(region_rect.size.x * scale.x * 0.88)
	var follow_slope := kind in [Kind.SUPPLIES, Kind.LETTER] or (high and kind == Kind.REST)
	Contact.seat(self, width, follow_slope, 2.0, not _indoors)
	fit_rock_to_floor()
	var contact := get_node_or_null("SnowContact") as Node2D
	if high and kind == Kind.REST and contact:
		Lantern.spill(self, offset + Vector2(195, 222), Vector2(148, 106), Lantern.AMBER, 0.42)
	if _bank_props and contact != null and (high or kind in [Kind.SUPPLIES,Kind.REST,Kind.OUTFITTER,Kind.STELE]):
		var edge := contact.global_transform.x.normalized()*width*0.5
		var left := to_local(contact.global_position-edge)
		var right := to_local(contact.global_position+edge)
		if left.x>right.x:
			var swap := left
			left = right
			right = swap
		var foot := ShaderMaterial.new()
		foot.shader = POWDER_FOOT
		foot.set_shader_parameter("left_foot",left)
		foot.set_shader_parameter("right_foot",right)
		foot.set_shader_parameter("snow",Color("#cee6f4") if region==Region.GLACIER else Color("#f2e6db"))
		material = foot
	set_physics_process(false)

func _region_for_map(map_name: String) -> Region:
	match map_name:
		"IntroCabin", "EndingVillage": return Region.CABIN
		"GlacierMaze", "RimeWorks", "GlacierWeighhouse", "IceCave", "UnderIceWorks", "ChainFoundry", "SurveyLake", "EastCirque": return Region.GLACIER
		"SnowyPeak", "NorthTraverse", "MoonTraverse": return Region.SUMMIT
		_: return Region.TIMBER

func set_depleted(depleted: bool) -> void:
	self_modulate = Color(0.55, 0.65, 0.72) if depleted else Color.WHITE
