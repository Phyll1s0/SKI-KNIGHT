extends RefCounted

const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const Art := preload("res://scripts/patrol/SpurLandmark.gd")
const Patch := preload("res://scripts/patrol/SnowPatch.gd")
const Wake := preload("res://scripts/patrol/TrailWake.gd")
const Goods := preload("res://scripts/patrol/SideGoods.gd")
const Gifts := preload("res://scripts/patrol/ParcelGifts.gd")
const Timber := preload("res://scripts/patrol/Timber.gd")
const Works := preload("res://scripts/patrol/MountainWorks.gd")
const Seed := preload("res://scripts/patrol/SaplingPass.gd")
const SignalLake := preload("res://scripts/patrol/LakeSignal.gd")
const Express := preload("res://scripts/patrol/MailTrain.gd")
const Owl := preload("res://scripts/patrol/OwlBalance.gd")
const Skiff := preload("res://scripts/patrol/SkiffRun.gd")

# On a spur, step off the low run to send a part down to the village.
# Each bundle travels with the local service. Finding the bundle and
# bringing that service back can happen in either order. Each leg gives
# two local x positions along a bay, from landing to takeoff or rack.
# Entry is the first takeoff from the valley. Order lists the bays in
# riding order. Short is the receiving bay of a low, running jump.
const PARCELS := {
	"lamp_oil": {
		"entry":1150,
		"legs":[[1260, 2720], [2620, 1780], [1890, 2490]],
		"gift":Gifts.LAMP, "part":Gifts.LAMP.part, "service":Gifts.LAMP.service,
		"art":Goods.LAMP, "verb":"寄灯",
		"waiting":"空灯挂上邮钩了。等灯油坡上的火亮起来。", "sent":"那盏小灯，给村口的孩子留着。",
		"tile":Span.TIMBER, "seat":2490, "crest":2,
		# Climb east on the sawmill roof, back over the hollow, then
		# east again. The pause at the knot and the receiving shoulder
		# are cut into the old grades, keeping saved boots above the snow.
		"bays":[
			[1170,874, 1510,858, 1830,828, 2130,808, 2500,708, 2660,678, 2780,678, 3150,653],
			[1020,649, 1490,565, 1790,547, 2090,544, 2540,554, 2720,554, 2950,525, 3320,587, 3560,651],
			[1650,436, 1910,426, 2290,352, 2390,345, 2590,345, 2760,363]],
	},
	"signal_hill": {
		"entry":14250, "short":2,
		"legs":[[14140, 12320], [12430, 12780], [13230, 13630], [13520, 12500]],
		"gift":Gifts.FLOAT_RING, "part":Gifts.FLOAT_RING.part, "service":Gifts.FLOAT_RING.service,
		"art":Goods.BUOY, "verb":"系浮圈",
		"waiting":"绳结冻在浮圈上。烟柱坡的炭火还没红。", "sent":"系在橇边。过水的时候，小手也好抓。",
		"tile":Span.ICE, "seat":12500, "crest":3,
		# Leave the moraine to the west. The ice above the trough is
		# split where the meltwater escapes. The far lip is snow.
		"bays":[
			[11970,759, 12380,767, 12830,823, 13240,856, 13950,803, 14380,797],
			[11660,649, 12180,650, 12510,644, 12920,654],
			[13100,652, 13470,612, 13800,590, 14110,598, 14560,634],
			[12330,424, 12640,424, 12950,442, 13210,458, 13600,481, 13950,470]],
	},
	"cloud_spokes": {
		"entry":18630,
		"legs":[[18770, 20630], [20540, 19250], [19370, 19620], [20210, 20640]],
		"gift":Gifts.KITE, "part":Gifts.KITE.part, "service":Gifts.KITE.service,
		"art":Goods.FLIER, "verb":"放纸鸢",
		"waiting":"线还垂着。要借西翼风轮一口气。", "sent":"鸢尾往山下去了。风绳正好牵小橇。",
		"tile":Span.MASONRY, "seat":20640, "crest":3,
		# Approach from the lee side, turn west at the vane, then
		# cross a notch at roof level on the rising wind. Let the first
		# turn settle on the flat before the long approach to the notch.
		"bays":[
			[18680,693, 18930,700, 19430,766, 19890,795, 20350,784, 20540,794, 20700,794, 20850,798, 21380,776],
			[18430,547, 18900,517, 19230,531, 19600,540, 20030,577, 20480,670, 20620,670, 20860,630, 21290,600, 21500,611, 21970,747],
			[19080,418, 19450,409, 19710,403],
			[19900,367, 20240,334, 20430,326, 20780,326, 20940,347]],
	},
	"heel_brake": {
		"entry":6740,
		"legs":[[6620, 4920], [4610, 5530], [5890, 5080]],
		"gift":Gifts.WHEEL, "part":Gifts.WHEEL.part, "service":Gifts.WHEEL.service,
		"art":Goods.GEAR, "verb":"送铜轮",
		"waiting":"轮子滚到秤边就停了。等旧磅道上的矿车过磅。", "sent":"磅房留了只铜轮。转一圈，正好松一尺绳。",
		"tile":Span.FOUNDRY, "seat":5080, "crest":2, "drum":5260,
		# Follow the descending ore tram. Leave the lip over the first
		# basin, reverse on the short shelf and land under the weighbeam.
		"bays":[
			[4920,509, 5500,509, 5800,580, 6290,684, 6490,702, 6860,712],
			[4160,651, 4590,636, 4820,639, 5190,672, 5530,687],
			[3690,867, 4150,834, 4470,822, 5530,822, 6060,875, 6280,878]],
	},
	"fire_slope": {
		"entry":2220, "order":[0, 2, 1, 3, 4], "short":1,
		"legs":[[2370, 4600], [3190, 2800], [4470, 3640], [2900, 3420], [3990, 4320]],
		"gift":Gifts.FLAG, "part":Gifts.FLAG.part, "service":Gifts.FLAG.service,
		"art":Goods.PENNANT, "verb":"寄小旗",
		"waiting":"小旗压在雪下。等折返火线的旗子接上。", "sent":"旧旗角剪了一面小的。村口的雪橇有旗了。",
		"tile":Span.MOON, "seat":4320, "crest":4,
		# Two exposed ridges with a lee landing below each one.
		"bays":[
			[2230,738, 2520,767, 2860,768, 3340,793, 3810,781, 4330,728, 4750,668, 5140,665],
			[2030,604, 2480,565, 2790,571, 3140,580, 3380,579],
			[3560,591, 3890,570, 4070,560, 4930,560, 5290,592],
			[2620,465, 2890,439, 3290,428, 3510,425],
			[3700,371, 3940,343, 4190,330, 4450,330, 4640,349]],
	},
}
const PASSES := {
	1: [preload("res://scripts/patrol/LastLantern.gd")],
	2: [preload("res://scripts/patrol/WaterSteps.gd")],
	3: [preload("res://scripts/patrol/KiteLofts.gd")],
	5: [preload("res://scripts/patrol/StarReflections.gd"),
			preload("res://scripts/patrol/WindWall.gd")],
}
const CROSSINGS := {
	1: [Seed, Express, preload("res://scripts/patrol/SwallowPost.gd"),
			preload("res://scripts/patrol/FoxGrove.gd"),
			preload("res://scripts/patrol/SawWheel.gd"),
			preload("res://scripts/patrol/OrchardDraft.gd"),
			preload("res://scripts/patrol/ResinRun.gd"),
			preload("res://scripts/patrol/WoodSled.gd"),
			preload("res://scripts/patrol/PineMedicine.gd"),
			preload("res://scripts/patrol/HareTrail.gd")],
	2: [Seed, Skiff, SignalLake, preload("res://scripts/patrol/CharRun.gd"),
			preload("res://scripts/patrol/TideBalance.gd"),
			preload("res://scripts/patrol/GlassRun.gd"),
			preload("res://scripts/patrol/FloatRun.gd"),
			preload("res://scripts/patrol/TideLatch.gd"),
			preload("res://scripts/patrol/NeedleLight.gd")],
	3: [Seed, Express, preload("res://scripts/patrol/WindTrain.gd"),
			preload("res://scripts/patrol/RoofDuet.gd"),
			preload("res://scripts/patrol/WeaversWalk.gd"),
			preload("res://scripts/patrol/ThreadShuttle.gd"),
			preload("res://scripts/patrol/CrosswindMill.gd"),
			preload("res://scripts/patrol/WindShutters.gd"),
			preload("res://scripts/patrol/KiteHome.gd"),
			preload("res://scripts/patrol/WindRig.gd"),
			preload("res://scripts/patrol/TwinSails.gd"),
			preload("res://scripts/patrol/PaperCrossing.gd"),
			preload("res://scripts/patrol/AbbeyGlass.gd"),
			preload("res://scripts/patrol/PrismWalk.gd"),
			preload("res://scripts/patrol/SpringSilk.gd")],
	4: [Seed, Owl, Express, SignalLake, preload("res://scripts/patrol/InclineCart.gd"),
			preload("res://scripts/patrol/LotusLift.gd"),
			preload("res://scripts/patrol/HammerRide.gd"),
			preload("res://scripts/patrol/DawnSkip.gd"),
			preload("res://scripts/patrol/SpillChain.gd"),
			preload("res://scripts/patrol/SplitChimes.gd"),
			preload("res://scripts/patrol/VesperLift.gd"),
			preload("res://scripts/patrol/ReedBreath.gd"),
			preload("res://scripts/patrol/AfterimagePool.gd")],
	5: [Seed, Skiff, Owl, Express, SignalLake, preload("res://scripts/patrol/MoonSteps.gd"),
			preload("res://scripts/patrol/MoonBridge.gd"),
			preload("res://scripts/patrol/StarVault.gd"),
			preload("res://scripts/patrol/WhaleWake.gd"),
			preload("res://scripts/patrol/MoonTheatre.gd"),
			preload("res://scripts/patrol/FieldCamera.gd"),
			preload("res://scripts/patrol/LightRun.gd"),
			preload("res://scripts/patrol/MoonSleigh.gd"),
			preload("res://scripts/patrol/SilkRelay.gd"),
			preload("res://scripts/patrol/LanternRiver.gd"),
			preload("res://scripts/patrol/WindTrain.gd")],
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
	preload("res://scripts/patrol/HighLines.gd").fit_snow_fan(room)
	for craft in PASSES.get(room.chapter, []) + CROSSINGS.get(room.chapter, []):
		craft.lay(room)
	if PARCELS.has(room.id):
		var post: Dictionary = PARCELS[room.id]
		var shelves: Array[PackedVector2Array] = []
		for bay in post.bays:
			shelves.append(Land.shelf_at(room, post.tile, bay))
		var seat := Land.foot(shelves[post.crest], post.seat)
		# Survey the first landing from the valley. The higher courses
		# are revealed on the climb, without pulling the skier off screen.
		var lowest := shelves[2 if room.id == "heel_brake" else 0]
		var saddle := Land.foot(lowest, (lowest[0].x + lowest[-1].x) * 0.5)
		var lifts := PackedVector2Array([seat])
		for high: PackedVector2Array in shelves:
			var n := ceili((high[-1].x - high[0].x) / 430.0)
			for k in n + 1:
				lifts.append(Land.foot(high, lerpf(high[0].x, high[-1].x, float(k) / n)))
		var ways := []
		for leg: Array in post.legs:
			ways.append(signi(leg[1] - leg[0]))
		room.parcel = {"runs":shelves, "seat":seat, "rims":lifts, "post":post, "ways":ways}
		if post.has("drum"):
			room.parcel.brake = Land.foot(shelves[0], post.drum)
		if not room.has("vistas"):
			room.vistas = []
		room.vistas.append(saddle)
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
	if wing.route.has("snow_fan"):
		_dress_fan(wing, wing.route.snow_fan)
	var chapter: int = wing.route.chapter
	for craft in PASSES.get(chapter, []) + CROSSINGS.get(chapter, []):
		craft.dress(wing)
	if chapter == 1:
		preload("res://scripts/patrol/LanternFlight.gd").dress(wing)
		preload("res://scripts/patrol/HareRace.gd").dress(wing)
		preload("res://scripts/patrol/PineFall.gd").dress(wing)
		preload("res://scripts/patrol/TimberLatch.gd").dress(wing)
		preload("res://scripts/patrol/SortingPress.gd").dress(wing)
		preload("res://scripts/patrol/SwallowHoist.gd").dress(wing)
	if chapter == 1 or chapter == 5:
		preload("res://scripts/patrol/DeerCrossing.gd").dress(wing)
	if chapter == 2:
		preload("res://scripts/patrol/OtterVolley.gd").dress(wing)
	if chapter == 2 or chapter == 4:
		preload("res://scripts/patrol/QuartzStair.gd").dress(wing)
		preload("res://scripts/patrol/Backwash.gd").dress(wing)
	if chapter == 1 or chapter == 4:
		preload("res://scripts/patrol/CoalFlight.gd").dress(wing)
	if chapter == 3:
		preload("res://scripts/patrol/SilkSwing.gd").dress(wing)
	if chapter >= 3:
		preload("res://scripts/patrol/RescueLead.gd").dress(wing)
	if chapter == 4:
		preload("res://scripts/patrol/BellCasting.gd").dress(wing)
		preload("res://scripts/patrol/GongEcho.gd").dress(wing)
		preload("res://scripts/patrol/NightShift.gd").dress(wing)
	if chapter == 5:
		preload("res://scripts/patrol/PollenRun.gd").dress(wing)
		preload("res://scripts/patrol/VillageSignal.gd").dress(wing)
		preload("res://scripts/patrol/MoonPortrait.gd").dress(wing)
	if wing.route.id == "fold_closet":
		preload("res://scripts/patrol/BellFlight.gd").hang(wing)
	if wing.route.has("parcel"):
		_fit_parcel(wing, PARCELS[wing.route.id])
	if wing.route.id == "lantern_crane":
		Art.plant(wing, wing.route.crane_run, 15190, Art.CAR)
	elif wing.route.id == "mail_pit":
		_strip(wing, wing.route.siding, Patch.TRACK, 182, 385)
	if not wing.route.has("fold"):
		return
	var plan: Dictionary = wing.route.fold
	var runs: Array[PackedVector2Array] = plan.runs
	var bed := Art.footing(plan)
	if not bed.is_empty():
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


static func _fit_parcel(wing, post: Dictionary) -> void:
	preload("res://scripts/patrol/PrintTracks.gd").lay(wing)
	var site: Dictionary = wing.route.parcel
	var beds: Array[PackedVector2Array] = site.runs
	match wing.route.id:
		"lamp_oil":
			_strip(wing, beds[0], Patch.TRACK, 160, 403)
		"signal_hill":
			_strip(wing, beds[1], Patch.ICE, 720, 85)
			_strip(wing, beds[2], Patch.POWDER, 172, 694)
		"cloud_spokes":
			Wake.fit(wing, wing.rider, beds[2], 19520, Wake.SAIL, 1.0)
		"heel_brake":
			_strip(wing, beds[0], Patch.SCREE, 340, 296)
		"fire_slope":
			_strip(wing, beds[2], Patch.POWDER, 560, 764)
			_strip(wing, beds[3], Patch.TRACK, 153, 152)
	# Leave a trace of the local craft after the load has gone. These
	# objects have no interaction of their own and never hide the parcel.
	var surface: PackedVector2Array = beds[post.crest]
	var rest := Land.foot(surface, site.seat.x - 85)
	var mount: Sprite2D
	match post.art:
		Goods.BUOY:
			mount = Goods.at(wing, Goods.REEL, rest + Vector2.DOWN * 5, 57, -2)
		Goods.FLIER:
			mount = Goods.at(wing, Goods.SPOOL, rest + Vector2.DOWN * 3, 55, -2)
		Goods.GEAR:
			mount = Timber.plant(wing, Timber.BUFFER, rest + Vector2.DOWN * 4, 56, -2)
		Goods.PENNANT:
			mount = Goods.at(wing, Goods.SPYGLASS, rest + Vector2.DOWN * 3, 44, -2)
		_:
			mount = Timber.plant(wing, Timber.RACK, rest + Vector2.DOWN * 4, 80, -2)
	mount.name = "ParcelRack"
	var bench := Works.new()
	bench.name = post.part
	bench.data = {"kind":"relay", "flag":post.part, "object":post.art, "verb":post.verb,
		"take":true, "label":"", "parcel":post}
	if wing.route.id == "heel_brake":
		# The drum must be released from above. Arriving from the west
		# under the scale lets a rider inspect the rope, never take the load.
		var winch := Works.new()
		winch.name = "ParcelBrake"
		winch.rider = wing.rider
		winch.position = site.brake
		winch.data = {"kind":"brake", "flag":"sled_drum_free", "verb":"松闸", "label":""}
		wing.add_child(winch)
		wing.marks[winch.data.flag] = winch
		bench.data.needs = winch.data.flag
		bench.data.hint = "铜轮还吊在头顶。上面的手闸压着绳。"
		var crown := Land.foot(beds[0], site.seat.x)
		bench.data.pulley = crown - site.seat
		bench.data.drum = winch.position - site.seat + Vector2(0, -36)
		var frame := Goods.at(wing, Goods.MAST, crown + Vector2.DOWN * 6, 116, -3)
		frame.name = "WheelTower"
		Goods.at(wing, Goods.REEL, crown + Vector2.UP * 79, 49, -2)
	bench.rider = wing.rider
	bench.position = site.seat
	bench.place = wing.route.name
	wing.add_child(bench)
	wing.marks[post.part] = bench
	# Hang a cloth tag at the matching service only after the bundle
	# reaches it. The tag leaves as soon as that service is running.
	var stations := {}
	var station = wing.marks.get(post.service)
	if is_instance_valid(station):
		stations[post.service] = station.position
	else:
		for mark in wing.activities:
			if mark.get("signal_id", "") == post.service:
				stations[mark.stamp] = mark.pos
	for key: String in stations:
		var spot: Vector2 = stations[key]
		var snow: PackedVector2Array = wing._support(spot)
		var offset := 127.0 if post.service == "cross_slope" else 97.0
		var foot := Land.foot(snow, clampf(spot.x - offset, snow[0].x + 24, snow[-1].x - 24))
		bench.sack_stops[key] = foot + Vector2.DOWN * 3
	if not stations.is_empty():
		bench.sack = Goods.at(wing, Goods.BAG, Vector2.ZERO, 42, -1)
		bench.sack.name = "WaitingParcel"
		bench.place_sack()


# The letter at Star Station mentions a child's little skid marks.
# Cut the same three bars into the two approaches. Only the outer bank
# carries powder. A turn on the bars still leads to the original step.
static func _dress_fan(wing, fan: Dictionary) -> void:
	var bank: PackedVector2Array = fan.outer
	_strip(wing, bank, Patch.POWDER, 22, 22)
	var marks := Node2D.new()
	marks.name = "BrakeMarks"
	marks.position = Land.foot(fan.shelf, fan.lip.x - 128.0 * fan.way)
	marks.z_index = -2
	marks.draw.connect(func() -> void:
		for i in 3:
			var cut := PackedVector2Array()
			var span := 8.0 + 1.6 * i
			var center: float = marks.position.x - fan.way * (2 - i) * 30.0
			for j in 5:
				var t := j * 0.25
				var x: float = center + fan.way * (2.0 * t - 1.0) * span
				var snow := Land.foot(fan.shelf, x) - marks.position
				cut.append(snow + Vector2.DOWN * (1.0 + 6.5 * t + sin(PI * t) * 1.8))
			marks.draw_polyline(cut, Color("#345172dc"), 3.4, true)
			marks.draw_polyline(Transform2D(0, Vector2.DOWN * 2) * cut, Color("#f5ffff"), 1.9, true)
	)
	wing.add_child(marks)
