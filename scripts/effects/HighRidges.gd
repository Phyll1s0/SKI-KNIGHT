extends RefCounted

# Positions are measured along the run. Leave a window through the
# middle distance at the machinery on the near bank.
const MINE := "res://assets/generated/foregrounds/chime_basalt.png"
const PIPES := Rect2(1, 5, 612, 582)
const BROKEN := Rect2(646, 1, 614, 586)
const MELT := Rect2(1, 607, 617, 626)
const GEODE := Rect2(638, 618, 622, 615)

const LODE := "res://assets/generated/foregrounds/copper_lode.png"
const CHAIN := Rect2(1, 2, 605, 583)
const POOLS := Rect2(637, 78, 616, 506)
const FOSSIL := Rect2(1, 641, 604, 597)
const ADIT := Rect2(621, 647, 632, 591)

# A fallen bell marks the change from the big shaft to the aisles of
# the organ. The copper face becomes visible again on the return line.
const SHAFT := {
	"chime_shore": [[37, PIPES, 383, 642, 0.41], [100, BROKEN, 338, -539, 0.29],
			[153, GEODE, 421, 712, 0.45], [232, ADIT, 384, -571, 0.34]],
	"empty_cage": [[44, CHAIN, 350, -530, 0.39], [138, ADIT, 307, 468, 0.30],
			[174, BROKEN, 409, 646, 0.48]],
	"east_bearings": [[32, ADIT, 291, -457, 0.29], [106, PIPES, 403, 626, 0.51],
			[181, CHAIN, 353, 580, 0.39]],
	"hearth_bend": [[43, FOSSIL, 374, -475, 0.34], [131, MELT, 415, 643, 0.46],
			[187, PIPES, 450, -690, 0.55]],
	"tooth_cut": [[22, CHAIN, 318, -479, 0.33], [69, PIPES, 396, 650, 0.52],
			[140, FOSSIL, 427, -531, 0.44], [211, MELT, 240, 448, 0.27]],
	"ladle_yard": [[47, MELT, 339, 568, 0.38], [84, POOLS, 374, -690, 0.42],
			[179, FOSSIL, 400, -509, 0.39]],
	"gear_fall": [[34, CHAIN, 375, 616, 0.40], [77, ADIT, 299, -475, 0.32],
			[146, MELT, 299, 463, 0.27], [222, POOLS, 414, -741, 0.49]],
	"undertone": [[24, BROKEN, 356, -616, 0.43], [68, POOLS, 398, -725, 0.44],
			[181, GEODE, 324, 526, 0.37]],
	"strike_walk": [[44, FOSSIL, 350, 459, 0.31], [84, BROKEN, 437, 700, 0.56],
			[151, GEODE, 375, -688, 0.46], [204, ADIT, 343, -560, 0.37]],
	"upstroke": [[29, MELT, 276, 443, 0.26], [98, CHAIN, 405, 615, 0.39],
			[153, BROKEN, 338, -538, 0.4], [223, PIPES, 442, -703, 0.53]],
	"drawbar": [[17, GEODE, 358, -606, 0.47], [101, CHAIN, 335, -516, 0.36],
			[173, MELT, 301, -481, 0.34]],
	"lost_headroom": [[46, FOSSIL, 384, 482, 0.41], [91, GEODE, 413, 651, 0.43]],
	# Clear the moving basket at both stations. The fallen bell is now
	# anchored to the hammer in NightShift.
	"hammer_crypt": [[61, CHAIN, 299, -462, 0.28]],
	"organ_loft": [[47, FOSSIL, 371, 490, 0.43], [113, PIPES, 350, -608, 0.37]],
	"market_echo": [[46, ADIT, 320, -489, 0.32], [112, PIPES, 369, 604, 0.44],
			[164, BROKEN, 307, 491, 0.28]],
	"stop_box": [[46, PIPES, 422, 666, 0.54], [105, GEODE, 374, -662, 0.45],
			[141, FOSSIL, 383, -464, 0.39]],
	"prayer_reed": [[22, GEODE, 339, -594, 0.41], [107, PIPES, 436, 690, 0.48],
			[185, ADIT, 291, -476, 0.31]],
	"diapason": [[63, PIPES, 379, -598, 0.43], [111, FOSSIL, 390, 503, 0.38]],
	"sorting_gate": [[67, ADIT, 342, -584, 0.37]],
	"spare_axle": [[25, CHAIN, 309, 496, 0.31], [104, GEODE, 390, 678, 0.44],
			[160, ADIT, 405, -655, 0.40]],
	"cup_ring": [[57, FOSSIL, 397, 519, 0.41], [132, GEODE, 384, 635, 0.46],
			[187, PIPES, 346, -584, 0.35]],
	"blue_log": [[45, FOSSIL, 435, -555, 0.43], [117, PIPES, 350, -565, 0.43]],
	"bone_scale": [[77, CHAIN, 366, -569, 0.35], [157, GEODE, 406, 702, 0.49]],
	"casting_sun": [[45, PIPES, 373, 581, 0.45], [91, MELT, 402, -636, 0.47]],
	"west_heat": [[33, MELT, 334, 528, 0.32], [87, FOSSIL, 381, -482, 0.42]],
	"iris_slit": [[47, GEODE, 417, -683, 0.43], [128, MELT, 265, 438, 0.33]],
	"vesper_dam": [[37, POOLS, 398, -731, 0.48], [75, GEODE, 307, -519, 0.36],
			[156, PIPES, 349, 562, 0.45]],
	"bell_water": [[67, POOLS, 366, 648, 0.37], [136, BROKEN, 399, -642, 0.48],
			[197, ADIT, 374, -588, 0.38]],
	"sun_tapper": [[151, PIPES, 375, -637, 0.51], [184, FOSSIL, 382, 507, 0.43]],
	"melt_nave": [[50, MELT, 353, 618, 0.39], [119, PIPES, 411, -675, 0.46],
			[172, POOLS, 357, 636, 0.36]],
	"hollow_rail": [[36, ADIT, 336, -537, 0.31]],
	"chain_drum": [[18, CHAIN, 366, 552, 0.41], [74, BROKEN, 337, -569, 0.31]],
}

const WATCH := "res://assets/generated/foregrounds/sky_watch.png"
const HORN := Rect2(1, 1, 612, 594)
const ARMILLARY := Rect2(640, 3, 555, 593)
const ARCH := Rect2(1, 630, 615, 606)
const GLASS := Rect2(622, 638, 631, 598)

const CIRQUE := "res://assets/generated/foregrounds/polar_cirque.png"
const SERACS := Rect2(1, 1, 598, 592)
const PINES := Rect2(649, 1, 604, 592)
const STONES := Rect2(1, 639, 606, 607)
const DOMES := Rect2(639, 612, 614, 632)

const BLUE_HOUR := ["eastern_halo", "blue_ladder", "pale_caldera", "last_orbit", "shadow_cup",
		"brass_ridge", "crossbeam", "shadow_box", "moon_eye", "mercury_bowl", "sidereal_stair",
		"two_meridians", "evening_glass", "flag_base", "last_banner", "silver_claw", "lens_cell",
		"snow_glass", "earthrise"]

# The two sides of the polar basin look back at the same telescope.
# Only the open skyline gets another mountain, never the observatory
# interior. Keep a clear field behind the small lenses and the moon lift.
const SKY := {
	"eastern_halo": [[23, SERACS, 366, -540, 0.37], [78, DOMES, 294, 444, 0.31],
			[166, STONES, 406, -666, 0.45]],
	"blue_ladder": [[22, SERACS, 421, 617, 0.46], [78, ARCH, 321, -573, 0.36],
			[174, DOMES, 332, 473, 0.37], [215, HORN, 358, -548, 0.42]],
	"meridian": [[16, DOMES, 347, -506, 0.37], [75, HORN, 335, -577, 0.42],
			[163, STONES, 386, 596, 0.41], [217, ARMILLARY, 378, 552, 0.38]],
	"pale_caldera": [[78, STONES, 419, 664, 0.43], [121, SERACS, 326, 492, 0.33],
			[198, HORN, 413, -677, 0.48]],
	"last_orbit": [[23, ARMILLARY, 315, 424, 0.49], [66, SERACS, 361, -535, 0.36],
			[112, ARCH, 399, 690, 0.46], [202, STONES, 262, -453, 0.29]],
	"dawn_scope": [[42, GLASS, 366, 592, 0.36], [104, STONES, 394, -631, 0.43],
			[179, ARCH, 346, 578, 0.44]],
	"shadow_cup": [[21, SERACS, 327, 466, 0.35], [64, ARCH, 401, -694, 0.49],
			[175, STONES, 347, -551, 0.37], [214, ARMILLARY, 300, 463, 0.33]],
	"brass_ridge": [[29, GLASS, 350, 552, 0.38], [95, SERACS, 340, 538, 0.36],
			[146, STONES, 298, 516, 0.29]],
	"east_eye": [[29, ARMILLARY, 361, 506, 0.38], [77, SERACS, 332, 512, 0.35],
			[164, GLASS, 281, -460, 0.3]],
	"axle_ledge": [[68, SERACS, 305, -485, 0.28], [111, ARMILLARY, 326, 471, 0.35],
			[146, STONES, 386, 635, 0.40], [197, ARCH, 350, 576, 0.41]],
	"crossbeam": [[36, DOMES, 258, 391, 0.28], [89, HORN, 437, 751, 0.51],
			[124, ARMILLARY, 308, -468, 0.35], [188, SERACS, 344, -469, 0.42]],
	"wane_dock": [[22, SERACS, 404, -588, 0.44], [70, ARMILLARY, 276, -421, 0.27],
			[116, STONES, 368, -572, 0.41]],
	"shadow_box": [[22, HORN, 364, 636, 0.35], [90, STONES, 392, 665, 0.45],
			[135, DOMES, 311, 457, 0.35]],
	"moon_eye": [[23, SERACS, 386, -601, 0.43], [110, GLASS, 347, -618, 0.38],
			[141, ARCH, 424, 711, 0.49]],
	"star_lobby": [[38, DOMES, 330, 469, 0.31], [112, ARMILLARY, 307, -426, 0.34]],
	"mercury_bowl": [[25, ARMILLARY, 319, -499, 0.34], [71, SERACS, 384, 584, 0.43],
			[151, GLASS, 338, 576, 0.37]],
	"sidereal_stair": [[48, SERACS, 282, 442, 0.34], [93, DOMES, 382, -564, 0.41],
			[164, ARMILLARY, 370, -545, 0.39]],
	"morning_glass": [[42, GLASS, 338, 565, 0.38], [86, HORN, 315, -561, 0.45],
			[157, STONES, 386, -640, 0.41]],
	"two_meridians": [[23, HORN, 427, 707, 0.53], [72, ARMILLARY, 327, 473, 0.37],
			[150, ARMILLARY, 327, -473, 0.37], [184, STONES, 347, -574, 0.37]],
	"evening_glass": [[54, GLASS, 292, -471, 0.31]],
	"pale_scale": [[61, HORN, 306, 482, 0.32], [103, SERACS, 323, -482, 0.32]],
	"moss_gate": [[46, PINES, 389, -592, 0.41], [96, STONES, 328, 558, 0.37]],
	"flag_base": [[32, PINES, 391, -606, 0.45], [66, ARCH, 395, 687, 0.5],
			[134, ARMILLARY, 292, 419, 0.32], [189, STONES, 435, 679, 0.41]],
	"red_angle": [[51, STONES, 290, -462, 0.32], [101, SERACS, 313, 516, 0.32],
			[173, HORN, 388, -608, 0.46]],
	"long_gaze": [[42, PINES, 351, 566, 0.38], [101, ARCH, 415, 712, 0.43],
			[185, DOMES, 327, -487, 0.35]],
	"blue_rise": [[39, STONES, 340, 566, 0.37], [113, HORN, 412, 687, 0.48]],
	"split_bark": [[46, STONES, 363, -526, 0.40], [82, ARCH, 364, 638, 0.45],
			[132, ARCH, 330, 547, 0.36]],
	"last_banner": [[83, ARCH, 336, -620, 0.46], [107, STONES, 412, -681, 0.45],
			[163, ARMILLARY, 278, 429, 0.34]],
	"old_mark": [[27, HORN, 357, -624, 0.46], [85, STONES, 385, 617, 0.39],
			[169, DOMES, 269, -434, 0.29]],
	"silver_claw": [[74, SERACS, 356, -551, 0.41]],
	"rim_light": [[42, ARCH, 401, 648, 0.47], [113, SERACS, 361, -540, 0.37],
			[168, STONES, 378, -609, 0.44]],
	"lens_cell": [[82, DOMES, 352, 542, 0.37], [110, SERACS, 312, -465, 0.37],
			[201, ARMILLARY, 378, -553, 0.36]],
	"white_bow": [[21, ARCH, 360, 595, 0.47], [111, PINES, 327, -511, 0.39],
			[174, HORN, 370, 587, 0.46]],
	"snow_glass": [[21, GLASS, 334, 535, 0.41], [65, STONES, 420, 667, 0.50]],
	"crossing_ears": [[61, STONES, 383, 615, 0.43], [108, ARCH, 421, 704, 0.5],
			[194, SERACS, 357, -552, 0.43], [231, HORN, 389, -697, 0.5]],
	"earthrise": [[46, PINES, 376, 606, 0.42], [93, ARMILLARY, 279, -458, 0.36],
			[175, STONES, 349, -574, 0.37]],
	"flag_fall": [[29, ARCH, 362, -530, 0.41]],
}
