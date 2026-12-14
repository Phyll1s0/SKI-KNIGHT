extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/summit_medals.webp")
const COLUMNS := 5
const X := [151, 426, 701, 975, 1250]
const Y := [163, 429, 696, 962]


static func icon(index: int) -> AtlasTexture:
	var medal := AtlasTexture.new()
	medal.atlas = SHEET
	medal.filter_clip = true
	medal.region = Rect2(X[index % COLUMNS] - 131, Y[floori(float(index) / COLUMNS)] - 131, 262, 262)
	return medal
