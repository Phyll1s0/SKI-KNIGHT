extends RefCounted

# The same print is used in the mountain, the drying rack and the album.
# Keys are story flags, not journal entries. This file never awards a find.
const SHEET := preload("res://assets/sprites/afterlight_details.svg")
const FLAGS := ["afterlight_post", "afterlight_ice", "afterlight_wind", "afterlight_forge", "afterlight_lune"]
const TITLES := ["回邮戳", "红绳结", "小风带", "杯底拓片", "背带扣"]
const ROOMS := ["暖灰暗仓", "灯芯井", "叠帆间", "封炉配重窖", "失焦镜室"]
const KEYS := ["pine_cellar", "lamp_well", "fold_closet", "hammer_crypt", "moon_eye"]
# Trim the clear paper below each shape, especially the shallow strap buckle.
const CUTS := [Rect2(10, 23, 271, 264), Rect2(304, 5, 292, 279), Rect2(617, 5, 275, 277),
		Rect2(920, 5, 259, 293), Rect2(1205, 40, 285, 222)]


# Older or interrupted saves can have both ends but no summary flag.
# Read progress without changing the save or awarding a second copy.
static func complete(flag: String) -> bool:
	return GameManager.has_story_flag(flag) or (
			GameManager.has_story_flag(flag + "_set") and GameManager.has_story_flag(flag + "_found"))


static func icon(flag: String) -> AtlasTexture:
	var index := FLAGS.find(flag)
	assert(index >= 0, "Unknown afterlight marking: " + flag)
	var item := AtlasTexture.new()
	item.atlas = SHEET
	item.region = CUTS[index]
	item.filter_clip = true
	return item


static func mount(parent: Node, flag: String, foot: Vector2, height := 52.0, layer := 0) -> Sprite2D:
	var prop := Sprite2D.new()
	prop.name = flag
	prop.texture = icon(flag)
	prop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	prop.position = foot
	prop.offset.y = -prop.texture.get_height() * 0.5
	prop.scale = Vector2.ONE * height / prop.texture.get_height()
	prop.z_index = layer
	parent.add_child(prop)
	return prop
