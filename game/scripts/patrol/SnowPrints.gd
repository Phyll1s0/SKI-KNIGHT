extends RefCounted

# These small contact sheets are both landscape and the picture in the
# journal. Only the entry ID lives in a save; the art can change independently.
const PLATES := {
	"rail_letter": ["post",0],
	"cedar_wax": ["post",1],
	"night_baton": ["post",2],
	"blue_harbour": ["rime",0],
	"rill_race": ["rime",1],
	"tidal_clock": ["rime",2],
	"twin_vanes": ["abbey",0],
	"woven_shelter": ["abbey",1],
	"rescue_kite": ["abbey",2],
	"organ_stop": ["fault",0],
	"ore_shift": ["fault",1],
	"bronze_eclipse": ["fault",2],
	"waxing_dial": ["lune",0],
	"old_summit": ["lune",1],
	"earthshine": ["lune",2],
}

static func develop(mark: String) -> Texture2D:
	if not PLATES.has(mark): return null
	var plate: Array = PLATES[mark]
	var strip := AtlasTexture.new()
	strip.atlas = load("res://assets/generated/backgrounds/%s_expeditions.webp" % plate[0])
	var size := strip.atlas.get_size()
	var band := size.y/3.0
	var edge := roundf(band*0.022)
	strip.region = Rect2(0, roundf(band*plate[1])+edge, size.x, floorf(band-edge*2))
	strip.filter_clip = true
	return strip
