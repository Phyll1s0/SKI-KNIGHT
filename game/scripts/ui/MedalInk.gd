extends RefCounted

const SHEET := preload("res://assets/generated/foregrounds/summit_medals.webp")
const ENDINGS := preload("res://assets/generated/foregrounds/ending_medals.webp")
const COLUMNS := 5
const X := [151, 426, 701, 975, 1250]
const Y := [163, 429, 696, 962]
const PAGES := [
	{"sheet": SHEET, "x": X, "y": Y, "half":131, "rows":Achievements.ROWS},
	{"sheet": ENDINGS, "x": [417,1084,1752], "y":[354], "half":332, "rows":["归途余韵"]},
]


static func icon(index: int) -> AtlasTexture:
	var medal := AtlasTexture.new()
	medal.filter_clip = true
	for page in PAGES:
		var cols: int = page.x.size()
		var count: int = cols * page.y.size()
		if index < count:
			medal.atlas = page.sheet
			var center := Vector2(page.x[index % cols],page.y[floori(float(index)/cols)])
			var radius := Vector2.ONE * float(page.half)
			medal.region = Rect2(center-radius,2*radius)
			return medal
		index -= count
	return null
