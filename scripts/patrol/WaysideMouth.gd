extends "res://scripts/systems/TrailProp.gd"

const Prints := preload("res://scripts/patrol/SnowPrints.gd")
const Arch := preload("res://scripts/patrol/Timber.gd").Arch
const CEDAR := preload("res://assets/generated/foregrounds/post_passages.webp")
const HIGHROAD := preload("res://assets/generated/foregrounds/post_highroad.webp")
const VALLEYS := preload("res://assets/generated/foregrounds/wayside_valleys.webp")
const HEIGHTS := preload("res://assets/generated/foregrounds/wayside_heights.webp")
const SKY := preload("res://assets/generated/foregrounds/wayside_sky.webp")
const WORKS := preload("res://assets/generated/foregrounds/wayside_works.webp")
const SKYLIGHTS := preload("res://assets/generated/foregrounds/skylight_returns.webp")
const ABBEY := preload("res://assets/generated/foregrounds/abbey_passages.png")
const ABBEY_MOUTHS := [Rect2(1, 1, 622, 562), Rect2(627, 104, 626, 459),
	Rect2(1, 660, 622, 531), Rect2(627, 599, 626, 592)]
const FOUNDRY := preload("res://assets/generated/foregrounds/foundry_passages.webp")
const LUNAR := preload("res://assets/generated/foregrounds/lunar_passages.webp")
const MINE_MOUTHS := [Rect2(9, 23, 623, 532), Rect2(643, 8, 628, 547),
	Rect2(10, 626, 622, 519), Rect2(643, 600, 628, 545)]
const PEAK_MOUTHS := [Rect2(10, 29, 627, 555), Rect2(643, 11, 626, 573),
	Rect2(10, 640, 626, 536), Rect2(643, 627, 628, 549)]
const HOLLOWS := preload("res://assets/generated/foregrounds/quiet_hollows.webp")
const RECESSES := [Rect2(3, 51, 761, 421), Rect2(772, 49, 760, 423),
	Rect2(3, 566, 761, 390), Rect2(771, 682, 762, 274)]
const LIGHT := preload("res://scripts/effects/WaysideLight.gdshader")
const TINT := [Color("#dbd9d9"), Color("#bee1f2"), Color("#ddd9e3"), Color("#a9c3d7"), Color("#e6e2ed")]
const PASS := [
	Rect2(0, 516, 512, 462), Rect2(1, 0, 615, 573), Rect2(512, 516, 512, 462),
	Rect2(1024, 516, 512, 462), Rect2(622, 0, 623, 573)
]
const ROW := [Vector2(0, 486), Vector2(500, 496), Vector2(0, 488), Vector2(494, 486), Vector2(0, 494)]
const POST_ATLAS := [CEDAR, CEDAR, CEDAR, CEDAR, HIGHROAD, HIGHROAD, HIGHROAD, HIGHROAD, VALLEYS, WORKS]
const POST_MOUTHS := [Rect2(12, 16, 620, 581), Rect2(645, 37, 618, 560),
	Rect2(7, 611, 623, 574), Rect2(643, 611, 621, 574),
	Rect2(10, 6, 622, 594), Rect2(640, 40, 626, 560),
	Rect2(10, 610, 625, 575), Rect2(641, 611, 624, 574),
	Rect2(0, 0, 512, 486), PASS[1]]

const WAY_LAMPS := preload("res://assets/generated/foregrounds/way_lamps.png")
const ARCHES := [Rect2(4, 225, 504, 645), Rect2(514, 267, 500, 603), Rect2(1019, 91, 516, 779)]
var plate := ""
var unmarked := false
var wick := Vector2(0, -56)
var light: ShaderMaterial
var arch: Polygon2D
var _shutter: Tween
var _reflection: PointLight2D
var leads_uphill := false


func _ready() -> void:
	set_physics_process(false)
	var door := get_parent()
	var side := door.get_parent()
	var chapter: int = side.book.chapter - 1
	if not unmarked:
		plate = door.connection.get("trailhead", door.connection.get("return_line", door.connection.get("spur", "")))
	var section: Rect2 = PASS[chapter]
	arch = Polygon2D.new()
	arch.name = "Lintel"
	arch.texture = WORKS if chapter in [1, 4] else SKY
	if door.connection.has("lamp") or door.connection.has("lantern"):
		arch.texture = WAY_LAMPS
		_fit(chapter, side._support(door.position), ARCHES[chapter], [212, 206, 246][chapter], false)
		wick = Vector2(0, -129)
		_reflection = Lantern.spill(self, wick, Vector2(191, 179), Lantern.AMBER, 0.37, -3, -3)
		return
	if unmarked:
		_hollow(chapter, side, door)
		return
	if door.connection.has("skylight"):
		arch.texture = SKYLIGHTS
		section = Rect2(1 if chapter == 2 else 888, 0, 885, 873)
	elif not plate.is_empty():
		var col: int = Prints.PLATES[plate][1]
		var band: Vector2 = ROW[chapter]
		section = Rect2(col * 512, band.x, 512, band.y)
		arch.texture = [VALLEYS, VALLEYS, HEIGHTS, HEIGHTS, SKY][chapter]
		GameManager.story_flag_changed.connect(_reply)
	elif chapter == 0 and door.connection.target in ["west", "east"]:
		section = _post_arch(Arch.POST if door.connection.target == "west" else Arch.FROST)
	elif door.connection.has("landmark"):
		section = _landmark(chapter, door.connection.landmark)
	elif door.connection.has("facade"):
		section = _landmark(chapter, door.connection.facade)
	var height := 219.0 if plate.is_empty() else 202.0
	var back: bool = door.connection.returning
	if door.connection.has("facade"):
		height = 174.0
		var from: String = door.circuit.arrived_from
		back = door.connection.target == from if not from.is_empty() else back
	_fit(chapter, side._support(door.position), section, height, back)
	if door.connection.has("facade"):
		_post_view(side.book.routes, door.connection.target)
		light.set_shader_parameter("returning", back)
		if back:
			arch.self_modulate *= Color(0.72, 0.82, 0.94)
	elif door.connection.has("spur") or (chapter == 0 and door.connection.get("spine", false)) or arch.texture == ABBEY \
			or (Prints.VISTAS.has(door.connection.target) and not door.connection.deep):
		_post_view(side.book.routes, door.connection.target)
	if chapter == 3:
		side.lamps.append(self)


# A side turn is lower than a named pass. A secret keeps its bare stone
# silhouette even before its expedition gets a portrait on the map.
func _hollow(chapter: int, side: Node2D, door: Node2D) -> void:
	var hidden: bool = door.connection.deep
	var mine := chapter == 3
	var slot := (0 if mine else 2) + int(hidden)
	var section: Rect2 = RECESSES[slot]
	var height: float = [158, 116, 148, 106][slot]
	var axis: float = [0.566, 0.504, 0.532, 0.514][slot]
	arch.texture = HOLLOWS
	_fit(chapter, side._support(door.position), section, height, door.connection.returning, axis)
	if hidden:
		arch.self_modulate *= Color("#a1b6cb")
		return
	var glass := Vector2(334, 386) if mine else Vector2(295, 826)
	wick = (glass - section.position - section.size * Vector2(axis, 1)) * height / section.size.y
	Lantern.spill(self, wick, Vector2(104, 91), Lantern.AMBER, 0.25, -3, -3)
	if mine:
		side.lamps.append(self)


func _post_arch(index: int) -> Rect2:
	arch.texture = POST_ATLAS[index]
	return POST_MOUTHS[index]


func _post_view(routes: Dictionary, target: String) -> void:
	var horizon := Vector2(0.5, 0.5)
	var view: Texture2D
	if target == "west":
		view = load("res://assets/generated/backgrounds/snow_mountain_parallax_dawn.png")
	elif target == "east":
		view = load("res://assets/generated/backgrounds/glacier_gorge.webp")
		horizon = Vector2(0.62, 0.28)
	else:
		var far: Dictionary = routes[target]
		view = Prints.develop(far.print) if far.has("print") else Prints.panorama(far)
		# Shader samplers see the whole sheet, not AtlasTexture.region.
		if view is AtlasTexture:
			horizon = view.region.get_center() / view.atlas.get_size()
			if Prints.VISTAS.has(target):
				horizon.x = Prints.VISTAS[target][2]
			light.set_shader_parameter("view_span", view.region.size / view.atlas.get_size())
			view = view.atlas
	light.set_shader_parameter("destination", view)
	light.set_shader_parameter("sight", horizon)


func _landmark(chapter: int, index: int) -> Rect2:
	if chapter == 0:
		return _post_arch(index)
	if chapter == 1:
		if index < 3:
			arch.texture = VALLEYS
			return Rect2(index * 512, ROW[1].x, 512, ROW[1].y)
		arch.texture = WORKS
		return PASS[1]
	if chapter == 2:
		arch.texture = ABBEY
		return ABBEY_MOUTHS[index]
	var mine := chapter == 3
	arch.texture = FOUNDRY if mine else LUNAR
	# Two lamps flank one opening; light the snow, not the sky behind it.
	Lantern.spill(self, Vector2(0, -35), Vector2(245, 135), Lantern.AMBER, 0.26, -3, -3)
	return (MINE_MOUTHS if mine else PEAK_MOUTHS)[index]


func _fit(chapter: int, deck: PackedVector2Array, section: Rect2, height: float,
		returning: bool, axis := 0.5) -> void:
	arch.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	arch.self_modulate = TINT[chapter]
	add_child(arch)
	const Land := preload("res://scripts/patrol/Relief.gd")
	Land.fit_stonework(arch, get_parent().position, deck, section, height, axis)
	light = ShaderMaterial.new()
	light.shader = LIGHT
	light.set_shader_parameter("base_uv", section.position / arch.texture.get_size())
	light.set_shader_parameter("span_uv", section.size / arch.texture.get_size())
	light.set_shader_parameter("main_pass", plate.is_empty())
	light.set_shader_parameter("back", returning)
	arch.material = light
	_install_barrier(false)
	barrier.scale = Vector2(0.48, 0.37) * minf(height / 202.0, 1.0)
	if chapter in [0, 2, 3, 4] and arch.texture != SKYLIGHTS:
		# Shear the rails between the two feet. Rotating the whole piece
		# would tip both posts uphill and leave the lower one in the air.
		var sill: Vector2 = get_parent().position
		var dx := 107.0 * barrier.scale.x
		var left := Land.foot(deck, sill.x - dx).y
		var right := Land.foot(deck, sill.x + dx).y
		var pitch := (right - left) / (2.0 * dx)
		var toe := Vector2(0, (left + right) * 0.5 - sill.y + 3.0)
		barrier.transform = Transform2D(Vector2(1, pitch) * barrier.scale.x,
				Vector2.DOWN * barrier.scale.y, toe)


func _reply(key: String, done: bool) -> void:
	if key == plate:
		light.set_shader_parameter("lit", done)


func guide_rider(toward: bool) -> void:
	if not _reflection:
		return
	leads_uphill = toward and not get_parent().locked()
	light.set_shader_parameter("cool_ribbon", not leads_uphill)
	light.set_shader_parameter("back", not leads_uphill)
	var flag := get_parent().get_node_or_null("RidgeStandard") as Sprite2D
	if flag:
		flag.material.set_shader_parameter("cool_ribbon", not leads_uphill)
	_reflection.enabled = leads_uphill
	_reflection.energy = 0.64
	arch.self_modulate = Color("#fffbf1") if leads_uphill else (
		Color("#728398") if get_parent().locked() else Color("#bfcde1")
	)


func set_barred(closed: bool) -> void:
	var hidden: bool = unmarked and get_parent().connection.deep
	light.set_shader_parameter("lit", not closed and not hidden if plate.is_empty() else GameManager.has_story_flag(plate))
	if arch.texture == WAY_LAMPS:
		guide_rider(leads_uphill and not closed)
	if arch.texture != SKYLIGHTS:
		super.set_barred(closed)
		return
	# A return visit loads the open arch directly; only the pickup moves the shutter.
	if _shutter and _shutter.is_running():
		if not closed:
			return
		_shutter.kill()
	if closed or not barrier.visible:
		barrier.visible = closed
		barrier.position.y = 0
		barrier.modulate.a = 1.0
		light.set_shader_parameter("opening", 0.0 if closed else 1.0)
		return
	_shutter = create_tween().set_parallel()
	_shutter.tween_method(_open_glass, 0.0, 1.0, 0.85)
	_shutter.tween_property(barrier, "position:y", 72.0, 0.46).set_delay(0.21).set_trans(Tween.TRANS_CUBIC)
	_shutter.tween_property(barrier, "modulate:a", 0.0, 0.25).set_delay(0.42)
	_shutter.chain().tween_callback(barrier.hide)


func _open_glass(progress: float) -> void:
	light.set_shader_parameter("opening", progress)
