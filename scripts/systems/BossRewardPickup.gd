extends Sprite2D

# The keeper banks these rewards before the victory save. Only the illustration
# travels: leaving the room mid-flight must never lose or grant an item.
const Pieces := preload("res://scripts/systems/TrailRelics.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")

var _rider: Node2D
var _from: Vector2
var _lift: Vector2
var _age := 0.0
var _size: float


static func emblem(slot: EquipmentManager.Slot) -> AtlasTexture:
	if slot == EquipmentManager.Slot.SUIT:
		return Pieces.icon(Pieces.PATTERN)
	if slot == EquipmentManager.Slot.GOGGLES:
		var art := AtlasTexture.new()
		art.filter_clip = true
		art.atlas = Goods.WIND
		art.region = Goods.DETAIL[Goods.LENS]
		return art
	return EquipmentManager.gear_icon(slot)


static func has_part(slot: EquipmentManager.Slot) -> bool:
	match slot:
		EquipmentManager.Slot.GOGGLES:
			return GameManager.has_goggles_part and not EquipmentManager.has_unlocked(slot, 2)
		EquipmentManager.Slot.SUIT:
			return GameManager.has_suit_fragment and not EquipmentManager.has_unlocked(slot)
	return false


func launch(slot: EquipmentManager.Slot, origin: Vector2) -> void:
	_rider = get_tree().get_first_node_in_group("player")
	global_position = origin
	_from = origin
	_lift = Vector2.UP * 80.0
	if slot == EquipmentManager.Slot.SUIT:
		_lift.x = -48
	elif slot == EquipmentManager.Slot.SNOWBOARD:
		_lift.x = 48
	texture = emblem(slot)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_size = 46.0 / maxf(texture.get_width(), texture.get_height())
	modulate.a = 0.0


func _process(delta: float) -> void:
	if not is_instance_valid(_rider) or _from.distance_to(_rider.global_position) > 1900.0:
		queue_free()
		return
	_age += delta
	var rise := 1.0 - pow(1.0 - minf(_age / 0.45, 1.0), 3.0)
	var gather := smoothstep(0.66, 1.26, _age)
	var target := _rider.global_position + Vector2.UP * 16
	global_position = (_from + _lift * rise).lerp(target, gather)
	global_position.y -= 32.0 * sin(PI * gather)
	rotation = 0.004 * _lift.x * (1.0 - gather)
	scale = Vector2.ONE * _size * lerpf(1.0, 0.4, gather)
	modulate.a = smoothstep(0.0, 0.14, _age) * (1.0 - smoothstep(0.86, 1.0, gather))
	if gather >= 1.0:
		queue_free()
