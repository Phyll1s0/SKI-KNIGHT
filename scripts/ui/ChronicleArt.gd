extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/chronicle_ink.webp")
const TALK := Rect2(8, 69, 1237, 298)
const STONE := Rect2(3, 388, 1248, 412)
const THREAD := Rect2(26, 846, 386, 370)
const BOOK := Rect2(451, 842, 352, 394)
const LETTER := Rect2(836, 842, 401, 338)


static func piece(region: Rect2) -> AtlasTexture:
	var crop := AtlasTexture.new()
	crop.atlas = SHEET
	crop.region = region
	crop.filter_clip = true
	return crop
