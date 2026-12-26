extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const PASSES := {
	1: [preload("res://scripts/patrol/LastLantern.gd")],
	2: [preload("res://scripts/patrol/WaterSteps.gd")],
	3: [preload("res://scripts/patrol/KiteLofts.gd")],
	5: [preload("res://scripts/patrol/StarReflections.gd"),
			preload("res://scripts/patrol/WindWall.gd")],
}
const CROSSINGS := {
	1: [preload("res://scripts/patrol/OrchardDraft.gd")],
	2: [preload("res://scripts/patrol/TideBalance.gd"),
			preload("res://scripts/patrol/GlassRun.gd")],
	3: [preload("res://scripts/patrol/ThreadShuttle.gd"),
			preload("res://scripts/patrol/CrosswindMill.gd")],
	4: [preload("res://scripts/patrol/ReedBreath.gd"),
			preload("res://scripts/patrol/AfterimagePool.gd")],
}

# These are shelves in the room's existing survey, not an extension at its
# east end. Coordinates are absolute: the roofs are independent of the valley
# contours and the original low road, stations and saves stay where they were.
# Each entry: local landmark, its bearing, structure, then left-to-right bays.
const LINES := {
	# A continuous mail chute, the cut above the mill, a short fork through
	# the resin yard and the gap between the two legs of the lantern run.
	"siding": [Art.POST, 2440, Span.POST, [
		[865,861, 1050,832, 1450,627, 1600,558, 2080,430, 2430,416, 2820,456, 3520,671, 4000,811, 4370,859]]],
	"saw_cradle": [Art.MILL, 3680, Span.TRESTLE, [
		[3060,815, 3490,799, 4130,781, 4580,853, 5020,957, 5360,956],
		[5690,961, 6220,930, 6640,823, 7060,791, 7610,862]]],
	"sap_kiln": [Art.SAP, 2190, Span.TIMBER, [
		[820,854, 1260,844, 1770,792, 2230,813, 2520,856],
		[2700,888, 3030,886, 3440,847, 3920,853]]],
	"night_green": [Art.BEACON, 6050, Span.POST, [
		[4470,802, 4860,745, 5200,680, 5560,698],
		[5665,707, 6230,785, 6540,776, 6900,803, 7170,856]]],
	# Harbour quay, twin millraces and two counter-moving arms of the clock.
	"narrows": [Art.BOAT, 4880, Span.TRESTLE, [
		[3930,858, 4400,831, 4910,807, 5320,828],
		[5490,851, 5800,858, 6350,727, 6770,716, 7130,769, 7460,842]]],
	"sluice_house": [Art.WHEEL, 2840, Span.ICE, [
		[820,847, 1240,835, 1640,774, 2010,711, 2200,710],
		[2450,678, 2890,630, 3170,660, 3670,814, 3990,851]]],
	"hour_house": [Art.CLOCK, 1370, Span.PRISM, [
		[870,860, 1260,870, 1690,827, 1970,825],
		[2110,772, 2400,768, 2650,781],
		[2790,842, 3200,831, 3640,797, 3980,855]]],
	# The upwind step, descending sailcloth and a long jump on a gust.
	"wind_mill": [Art.MAST, 2460, Span.MASONRY, [
		[880,847, 1180,795, 1520,678, 1850,654],
		[2080,695, 2570,712, 2880,681, 3160,705, 3640,808, 3970,858]]],
	"dyer_hall": [Art.LOOM, 1520, Span.TIMBER, [
		[810,863, 1070,797, 1420,669, 1640,651, 2060,716, 2310,719],
		[2470,678, 2730,610, 3070,605, 3310,686, 3610,804, 3820,851]]],
	"kite_yard": [Art.KITE, 1620, Span.MASONRY, [
		[820,853, 1090,789, 1430,698, 1790,657, 2030,627],
		[2350,625, 2610,568, 2990,563, 3240,619, 3610,747, 3950,847]]],
	# The organ loft descends through the pipes; an ore train carries speed
	# over a bowl. The foundry has three staggered lips over the intake.
	"organ_loft": [Art.PIPES, 4490, Span.FOUNDRY, [
		[3380,783, 3690,749, 4020,671, 4310,673, 4670,753, 5030,884, 5370,927],
		[5590,901, 6030,868, 6490,989, 6820,1068]]],
	"sorting_gate": [Art.ORE, 2540, Span.TRESTLE, [
		[835,857, 1220,887, 1480,877, 2090,701, 2390,646, 2770,662,
		 3000,645, 3340,650, 3750,741, 4210,853]]],
	"casting_sun": [Art.BELL, 3650, Span.FOUNDRY, [
		[2950,867, 3300,863, 3580,766, 3820,769],
		[4020,718, 4400,684, 4640,702],
		[4830,743, 5230,788, 5630,909, 5990,1032]]],
	# A split meridian, the broken summit and the two sides of the lens.
	"star_lobby": [Art.DIAL, 1890, Span.COMPASS, [
		[820,854, 1070,812, 1590,580, 1860,476, 2170,488],
		[2340,461, 2680,508, 3010,601, 3430,756, 3760,848]]],
	"moss_gate": [Art.CAIRN, 3220, Span.MOON, [
		[850,860, 1070,815, 1450,646, 1750,579, 2040,558],
		[2160,560, 2520,486, 2710,482],
		[2930,492, 3220,513, 3500,564, 4040,776, 4330,856]]],
	"return_glow": [Art.SCOPE, 2560, Span.COMPASS, [
		[810,858, 1080,797, 1530,665, 1850,656],
		[2110,703, 2470,743, 2750,765],
		[2970,770, 3250,720, 3570,676, 4040,751, 4390,851]]],
}


static func lay(room: Dictionary) -> void:
	for craft in PASSES.get(room.chapter, []) + CROSSINGS.get(room.chapter, []):
		craft.lay(room)
	if not LINES.has(room.id):
		return
	var plan: Array = LINES[room.id]
	var runs: Array[PackedVector2Array] = []
	for points in plan[3]:
		runs.append(Land.shelf_at(room, plan[2], points))
	room.fold = {"runs": runs, "tile": plan[0], "bearing": plan[1]}


static func weave(book) -> void:
	for craft in PASSES.get(book.chapter, []):
		craft.weave(book)


static func dress(wing) -> void:
	var chapter: int = wing.route.chapter
	for craft in PASSES.get(chapter, []) + CROSSINGS.get(chapter, []):
		craft.dress(wing)
	if wing.route.id == "lantern_crane":
		Art.plant(wing, wing.route.crane_run, 15190, Art.CAR)
	elif wing.route.id == "mail_pit":
		_strip(wing, wing.route.siding, Patch.TRACK, 182, 385)
	if not wing.route.has("fold"):
		return
	var plan: Dictionary = wing.route.fold
	var runs: Array[PackedVector2Array] = plan.runs
	for bed in runs:
		if plan.bearing >= bed[0].x and plan.bearing <= bed[-1].x:
			Art.plant(wing, bed, plan.bearing, plan.tile)
	var first := runs.front() as PackedVector2Array
	var last := runs.back() as PackedVector2Array
	match plan.tile:
		Art.POST:
			_strip(wing, first, Patch.TRACK, 350, 210)
		Art.MILL:
			_strip(wing, first, Patch.TRACK, 275, 140)
			wing._takeoff(first, first[-1].x - 45, 1.0)
			wing._takeoff(last, last[0].x + 45, -1.0)
		Art.SAP:
			_strip(wing, last, Patch.POWDER, 165, 575)
		Art.BEACON:
			_strike(wing, first, 5260, 1)
			_strike(wing, last, 6400, -1)
		Art.BOAT:
			_strip(wing, first, Patch.ICE, 300, 135)
			_strip(wing, last, Patch.SLUSH, 485, 415)
		Art.WHEEL:
			_strip(wing, last, Patch.ICE, 250, 155)
			var jet := Wake.fit(wing, wing.rider, first, first[-1].x - 65, Wake.VENT)
			wing.activities.append({"kind": "vent", "pos": jet.position, "obj": jet})
		Art.CLOCK:
			_strip(wing, runs[1], Patch.ICE, 20, 20)
			_strike(wing, last, 3040, -1)
		Art.MAST:
			Wake.fit(wing, wing.rider, first, 1630, Wake.SAIL)
		Art.LOOM:
			wing._takeoff(first, 2235, 1.0)
			_strip(wing, last, Patch.POWDER, 364, 480)
		Art.KITE:
			Wake.fit(wing, wing.rider, first, 1930, Wake.SAIL)
			Wake.fit(wing, wing.rider, last, 2530, Wake.SAIL, -1.0)
		Art.PIPES:
			_strike(wing, first, 3910, 1)
			_strike(wing, last, 5860, -1)
		Art.ORE:
			_strip(wing, first, Patch.TRACK, 520, 470)
		Art.BELL:
			_strike(wing, runs[1], 4280, 1)
			_strip(wing, last, Patch.TRACK, 40, 190)
		Art.DIAL:
			_strip(wing, first, Patch.ICE, 380, 110)
			_strip(wing, last, Patch.ICE, 125, 300)
		Art.CAIRN:
			_strip(wing, first, Patch.SCREE, 320, 320)
			_strip(wing, last, Patch.SCREE, 380, 310)
		Art.SCOPE:
			wing._takeoff(first, 1800, 1.0)
			wing._takeoff(last, 3020, -1.0)
			_strip(wing, runs[1], Patch.ICE, 65, 80)


static func _strip(wing, bed: PackedVector2Array, kind: int, left: float, right: float) -> void:
	var start := bed[0].x + left
	var width := bed[-1].x - right - start
	Patch.place(wing, wing.rider, bed, start + width * 0.5, width, kind, true)


static func _strike(wing, bed: PackedVector2Array, x: float, direction: int) -> void:
	var bell: Dictionary = wing._trail_bell(Land.foot(bed, x))
	bell.carry = direction
	bell.obj.scale.x = direction
