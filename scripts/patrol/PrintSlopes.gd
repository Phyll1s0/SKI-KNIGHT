extends RefCounted

# Additional walks above five hidden-room floors. Land.shelf_at adds the
# actual one-way Sills, snow skin and span profiles to the existing route.
# All coordinates are local ski contacts. Keep the old ground, ports,
# pickups, patrols and their order unchanged. Bays run from left to right,
# ways is the intended travel direction on each bay. Each turn is
# [current bay, start x]. A third entry means slide off the rim.
# From the find, each return leg is [landing bay, direction]. A third
# entry is the takeoff x for a jump instead of a drop over the lip.
const Land := preload("res://scripts/patrol/Relief.gd")
const Span := preload("res://scripts/systems/TrailUnderpass.gd")
const PLANS := {
	# Go west across the old bridge first. The short timber steps sit
	# inside its shoulders. Leave enough room on the return to brake
	# on the middle beam before dropping to the ink on the long one.
	"pine_cellar": {
		"plate":"plate_post", "tile":Span.LATTICE, "entry":8500, "bridge":6470,
		"anchor":[0,7940], "seat":[2,7250], "vista":[0,6650],
		"ways":[1,-1,1], "turns":[[0,7690],[1,6890]],
		"back":[[1,1],[0,1]],
		"bays":[
			[5780,856, 5950,798, 6170,786, 6360,788, 6600,755, 6940,740, 7400,733, 7740,732, 8140,732, 8360,804],
			[6480,635, 6720,615, 6970,610, 7240,597, 7520,616, 7780,624, 7930,611],
			[6850,511, 7030,502, 7140,502, 7370,502, 7460,511]],
	},
	# The western rim turns down into a sheltered basin. One short slot
	# divides the ice shelves. A flatter stretch of quay receives the
	# drop from the knot so the basic skis can turn back to the reel.
	"lamp_well": {
		"plate":"plate_ice", "tile":Span.ICE, "entry":7560,
		"anchor":[0,9980], "seat":[3,9530], "vista":[1,8700],
		"ways":[1,-1,1,1], "turns":[[0,9660],[1,8420],[2,9110]],
		"back":[[0,1]],
		"bays":[
			[7450,841, 7780,816, 8180,805, 8510,778, 8850,789, 9300,757, 9740,737, 10070,737, 10280,766, 10490,768, 10610,778, 10930,847],
			[8170,689, 8500,657, 8780,643, 9110,671, 9460,647, 9740,632],
			[8370,556, 8610,533, 8880,534, 9160,548],
			[9230,540, 9370,541, 9680,541, 9820,566]],
	},
	# Enter from the east and climb twice into the wind before reversing.
	# Stagger the two west ends of the bowed gallery. The lower eave
	# catches a late stop on the way back to the wind wheel.
	"fold_closet": {
		"plate":"plate_wind", "tile":Span.MASONRY, "entry":7560,
		"anchor":[1,5020], "seat":[3,5920], "vista":[1,6730],
		"ways":[-1,-1,1,-1], "turns":[[0,6990],[1,5330],[2,6490]],
		"back":[[2,-1],[1,-1]],
		"bays":[
			[4140,803, 4590,814, 4700,777, 5080,735, 5500,729, 5910,743, 6280,787, 6650,778, 6970,752, 7310,795, 7710,836],
			[4730,657, 4820,654, 4920,627, 5280,627, 5630,608, 6010,636, 6420,668, 6760,646, 7090,629, 7310,663],
			[5120,529, 5400,529, 5680,499, 6030,492, 6400,527, 6710,516, 6950,557],
			[5640,429, 5760,411, 6060,411, 6260,404, 6540,418]],
	},
	# A continuous climb from the west puts the lever on the roof.
	# Leave the east lip without jumping. Reverse on the ore chute, then
	# leave its west lip onto the low gallery. In reverse, the dip below
	# the press and the west shoulder give two single jumps back up.
	"hammer_crypt": {
		"plate":"plate_forge", "tile":Span.FOUNDRY, "entry":8270,
		"anchor":[0,10020], "seat":[2,10460], "vista":[0,9810],
		"ways":[1,-1,1], "turns":[[0,10328,true],[1,9560,true]],
		"back":[[1,-1,10300],[0,1,9660]],
		"bays":[
			[8260,731, 8470,686, 8770,571, 9100,501, 9500,485, 9750,477, 9910,453, 10260,453, 10400,461],
			[9460,605, 9580,600, 9790,600, 10050,652, 10360,657, 10580,619, 10770,607, 10990,657, 11170,744, 11360,845],
			[8750,683, 8960,692, 9270,741, 9640,755, 9930,754, 10240,776, 10680,776, 10880,804]],
	},
	# A high western mirror looks across a gap. Dip onto the middle rib
	# again, then climb the eastern prong to return along the high rim.
	"moon_eye": {
		"plate":"plate_lune", "tile":Span.MOON, "entry":14540,
		"anchor":[2,15580], "seat":[4,16400], "vista":[1,16420],
		# On the way back to the mirror the skis can dip past the
		# shallow joins at the crest, even before reaching the lip.
		"margins":{2:5.0},
		"ways":[1,-1,1,1,-1],
		"turns":[[0,17420],[1,15330],[2,16500,true],[1,17140],[3,17230]],
		"back":[[2,-1]],
		"bays":[
			[14450,846, 14800,785, 15200,770, 15500,775, 15830,752, 16250,759, 16650,789, 17060,772, 17410,749, 17860,799, 18290,805, 18420,820],
			[14960,662, 15280,615, 15710,620, 16020,639, 16340,631, 16670,647, 17030,620, 17470,636, 17760,679],
			[15320,519, 15420,506, 15750,506, 16070,498, 16370,528, 16630,536],
			[16940,514, 17135,505, 17280,505, 17530,523, 17710,550],
			[16060,435, 16200,408, 16580,408, 16870,396, 17200,411]],
	},
}


static func _mark(runs: Array[PackedVector2Array], point: Array) -> Vector2:
	return Land.foot(runs[point[0]], point[1])


static func lay(room: Dictionary) -> void:
	if not PLANS.has(room.id) or room.has("exposure"):
		return
	var plan: Dictionary = PLANS[room.id]
	var runs: Array[PackedVector2Array] = []
	var banks: Array[PackedVector2Array] = []
	var rims := PackedVector2Array()
	var turns := PackedVector2Array()
	# Include the old bridge only as a support, never build a duplicate.
	if room.id == "pine_cellar":
		for deck in room.decks:
			var span: PackedVector2Array = deck.surface
			if span[0].x < 6500 and span[-1].x > 8100:
				banks.append(span)
	for bay in plan.bays:
		var rail := Land.shelf_at(room, plan.tile, bay)
		room.decks[-1].exposure = runs.size()
		if room.id == "fold_closet" and runs.is_empty():
			# Bank the return just west of the first bell. The old snow
			# ended in a downhill lip; lift saved boots onto the new one.
			var knots := PackedVector2Array([Vector2(4330, 850)])
			for i in range(4, bay.size(), 2):
				knots.append(Vector2(bay[i], bay[i + 1]))
			var old := PackedVector2Array([knots[0]])
			Land.append_grade(old, knots)
			room.decks[-1].former_surface = old
		if plan.has("margins") and plan.margins.has(runs.size()):
			room.decks[-1].min_margin = plan.margins[runs.size()]
		runs.append(rail)
		banks.append(rail)
		var n := ceili((rail[-1].x - rail[0].x) / 390.0)
		for step in n + 1:
			rims.append(Land.foot(rail, lerpf(rail[0].x, rail[-1].x, float(step) / n)))
	for point in plan.turns:
		turns.append(_mark(runs, point))
	if not room.has("vistas"):
		room.vistas = PackedVector2Array()
	room.vistas.append(_mark(runs, plan.vista))
	var anchor := _mark(runs, plan.anchor)
	var seat := _mark(runs, plan.seat)
	rims.append(anchor)
	rims.append(seat)
	room.exposure = {"plate":plan.plate, "entry":Land.foot(room.ground, plan.entry),
			"anchor":anchor, "seat":seat, "runs":runs, "banks":banks,
			"rims":rims, "turns":turns, "ways":plan.ways}
