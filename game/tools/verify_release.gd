extends SceneTree

# Run from an empty directory. Enumerate expected resources in the source tree
# beside this script, but resolve imports/remaps only inside the mounted pack.
const EXTENSIONS := [
	"gd", "gdshader", "tscn", "tres", "json", "wav", "ogg", "otf", "ttf",
	"webp", "png", "svg", "jpg", "jpeg",
]
const RETIRED := [
	"*_timeline_12x*.png", "warden_*.webp", "wind_warden.webp", "snow_king_motion.webp",
	"alpine_rider.png", "alpine_rider_blonde.png", "ice_cat_poses.png", "ice_turret_poses.png",
	"pass_mortar.png", "pass_sentry.png", "snowman_guard_poses.png",
	"boss_warning_rune_effect.png", "gameplay_vfx_atlas_transparent.png",
	"region_foreground_atlas_transparent.png", "summit_crown_foreground.png",
	"back_mountain_schist.webp", "cave_entry_frost_surface.png", "cave_white_night_core_surface.png",
	"exposure_timber.webp", "ice_cave_terrain_atlas_v2.png", "outdoor_terrain_atlas_v2.png",
	"cirque_weather_sonde.svg", "glacier_freight_scale.svg", "iceball_sheet.png",
	"snowman_sheet.png", "turret_sheet.png", "player_sheet.png", "exp_icon.png", "hp_icon.png",
	"minimap_icons.png", "skill_cooldown_icon.png", "NotoSansCJKsc-Regular.otf", "image.png",
	"*_chroma.png", "*_reference.png", "*_timeline_4x3_transparent.png",
	"*_action_sheet_transparent.png", "*_sheet_4x2?0.png", "player_heroine*_sheet_*x144.png",
	"boss_elite_reference_transparent.png", "snow_terrain_tileset.png",
]
var failures: Array[String] = []
var counts := {}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var root: String = get_script().resource_path.get_base_dir().get_base_dir()
	if args.size() != 1 or FileAccess.file_exists("res://project.godot") or DirAccess.dir_exists_absolute("res://assets"):
		printerr("Pass one .pck path and run outside the project from an empty directory.")
		quit(2)
		return
	if not FileAccess.file_exists(root.path_join("project.godot")):
		printerr("Run the verifier from the source checkout: ", root)
		quit(2)
		return
	if not ProjectSettings.load_resource_pack(args[0]):
		printerr("Cannot open ", args[0])
		quit(2)
		return
	for folder in ["scripts", "autoload", "scenes", "assets"]:
		_check_sources(root, folder)
	for file in ["project.binary", "assets/fonts/LICENSE.MaShanZheng.txt", "assets/fonts/LICENSE.noto-cjk.txt",
			"assets/fonts/NotoSansSC-Trail.otf", "assets/fonts/MaShanZheng-Chapters.ttf"]:
		_require(file)
	var icon := load(_import_path("res://assets/trail.png")) as Texture2D
	if not icon or icon.get_width() != icon.get_height() or icon.get_width() < 256:
		failures.append("Expected a square runtime icon")
	for directory in ["tests", "tools", "build", "docs"]:
		if DirAccess.dir_exists_absolute("res://" + directory):
			failures.append("Development directory: " + directory)
	for file in [".trail-lab.cfg", "override.cfg", "AGENTS.md", "todolist.txt", "image.png", "image.png.import"]:
		if FileAccess.file_exists("res://" + file):
			failures.append("Unexpected file: " + file)
	_check_art("res://assets")
	# Reject stale imported payloads even if their companion .import is missing.
	for file in DirAccess.get_files_at("res://.godot/imported"):
		if _retired(file.rsplit("-", true, 1)[0]):
			failures.append("Retired import: " + file)
	for failure in failures:
		printerr(failure)
	if failures.is_empty():
		print("RELEASE_OK ", args[0], " ", counts)
	quit(0 if failures.is_empty() else 1)


func _retired(name: String) -> bool:
	for pattern in RETIRED:
		if name.match(pattern): return true
	return false


func _check_sources(root: String, relative: String) -> void:
	var directory := root.path_join(relative)
	if not DirAccess.dir_exists_absolute(directory):
		failures.append("Missing source directory: " + directory)
		return
	for child in DirAccess.get_directories_at(directory):
		_check_sources(root, relative.path_join(child))
	for file in DirAccess.get_files_at(directory):
		var ext := file.get_extension()
		if ext in EXTENSIONS and not _retired(file):
			_require(relative.path_join(file))
			counts[ext] = counts.get(ext, 0) + 1


func _require(file: String) -> void:
	var path := _import_path("res://" + file)
	if not path.begins_with("res://") or not FileAccess.file_exists(path):
		failures.append("Missing: " + file)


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
		if _retired(file.trim_suffix(".import")):
			failures.append("Source art: " + path.path_join(file))
