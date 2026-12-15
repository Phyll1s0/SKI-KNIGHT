extends SceneTree

# Mount the pack from an empty directory: files in a checkout can otherwise
# hide omissions in the exported archive.
const REQUIRED := [
	"assets/fonts/LICENSE.MaShanZheng.txt", "assets/fonts/LICENSE.noto-cjk.txt",
	"assets/fonts/MaShanZheng-Chapters.ttf", "assets/generated/animation/alpine_rider_motion.webp",
	"assets/generated/animation/alpine_rider_blonde_motion.webp",
	"assets/generated/foregrounds/mine_beacons.webp", "assets/generated/foregrounds/slate_icewall.webp",
	"assets/generated/foregrounds/pit_thresholds.webp", "assets/generated/foregrounds/west_hoist.webp",
	"scripts/effects/CaveVeil.gdshader",
	"scripts/player/rider_tweens.json", "scripts/enemies/pose_links.json",
	"scripts/patrol/achievement_targets.json", "scenes/ui/MainMenu.tscn",
	"scenes/maps/IntroCabin.tscn", "scenes/maps/EndingVillage.tscn",
]
var failures: Array[String] = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or FileAccess.file_exists("res://project.godot") or DirAccess.dir_exists_absolute("res://assets"):
		printerr("Pass one .pck path and run outside the project from an empty directory.")
		quit(2)
		return
	if not ProjectSettings.load_resource_pack(args[0]):
		printerr("Cannot open ", args[0])
		quit(2)
		return
	for file in REQUIRED:
		var imported := _import_path("res://" + file)
		if not FileAccess.file_exists(imported):
			failures.append("Missing: " + file)
	var icon := load(_import_path("res://image.png")) as Texture2D
	if not icon or icon.get_width() != icon.get_height() or icon.get_width() < 1024:
		failures.append("Expected a square high-resolution app icon")
	for directory in ["tests", "tools", "build", "docs"]:
		if DirAccess.dir_exists_absolute("res://" + directory):
			failures.append("Development directory: " + directory)
	for file in [".trail-lab.cfg", "override.cfg", "AGENTS.md", "todolist.txt"]:
		if FileAccess.file_exists("res://" + file):
			failures.append("Local file: " + file)
	_check_art("res://assets/generated")
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("RELEASE_OK ", args[0])
	quit(0 if failures.is_empty() else 1)

func _import_path(path: String) -> String:
	for ext in [".import", ".remap"]:
		var info := ConfigFile.new()
		if info.load(path + ext) == OK:
			return info.get_value("remap", "path", path)
	return path

func _check_art(path: String) -> void:
	for child in DirAccess.get_directories_at(path):
		_check_art(path.path_join(child))
	for file in DirAccess.get_files_at(path):
		var png := file.trim_suffix(".import")
		if png.ends_with("_chroma.png") or png.ends_with("_reference.png") or png.ends_with("_timeline_4x3_transparent.png") \
				or png.match("*_action_sheet_transparent.png") or png.match("*_sheet_4x2?0.png") or png.match("player_heroine*_sheet_*x144.png") \
				or png in ["boss_elite_reference_transparent.png", "snow_terrain_tileset.png"]:
			failures.append("Source art: " + path.path_join(file))
