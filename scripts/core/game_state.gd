extends Node
## Status global Tiny Haven, didaftarkan sebagai autoload bernama GameState.
##
## Tugasnya:
##   1. menyimpan dan memuat pengaturan grafis (user://settings.cfg),
##   2. menyimpan dan memuat dunia buatan pemain (user://tiny_haven_world.json),
##   3. membawa pesan dari menu utama ke dunia: mode apa (Mode Bebas atau
##      level tertentu) dan dunia baru atau lanjutkan.
##
## Iterasi 6: setiap mode punya file simpanan sendiri, misalnya
## user://world_level_01.json. Mode Bebas tetap memakai nama lama.

const SETTINGS_PATH := "user://settings.cfg"
const SAVE_PATH := "user://tiny_haven_world.json"
## Bisa diganti oleh skrip tes supaya simpanan pemain tidak tertimpa.
var save_path := SAVE_PATH
## "free" = Mode Bebas, selain itu id level (misalnya "level_01").
var mode := "free"
## Mode terakhir yang dimainkan, untuk tombol Lanjutkan.
var last_mode := ""
const SAVE_VERSION := 1

const MENU_SCENE := "res://scenes/ui/main_menu.tscn"
const WORLD_SCENE := "res://scenes/world/main.tscn"

## Pilihan kualitas bayangan: ukuran atlas bayangan matahari/bulan dan
## kualitas filter bayangan lembut (PCF). Makin tinggi makin halus tepinya.
const SHADOW_LABELS: Array[String] = ["Rendah", "Sedang", "Tinggi"]
const SHADOW_ATLAS: Array[int] = [2048, 4096, 4096]
const SHADOW_FILTER: Array[int] = [
	RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
]
## Pilihan anti-aliasing MSAA untuk tepi model 3D.
const MSAA_LABELS: Array[String] = ["Mati", "2x", "4x"]
const MSAA_VALUES: Array[int] = [
	Viewport.MSAA_DISABLED,
	Viewport.MSAA_2X,
	Viewport.MSAA_4X,
]

## Iterasi 7: volume suara keseluruhan (bus Master), dalam persen.
const VOLUME_LEVELS: Array[int] = [0, 25, 50, 75, 100]

var fullscreen := false
var vsync := true
var shadow_quality := 2
var msaa := 1
var volume := 3

## true kalau pemain menekan Lanjutkan di menu utama.
var continue_requested := false
## Dipakai alat tangkapan layar (--time=, --weather=). -1 = tidak diubah.
var debug_time: float = -1.0
var debug_weather: int = -1

func _ready() -> void:
	load_settings()
	apply_settings()
	_handle_capture_args()

## Alat bantu dokumentasi: ambil tangkapan layar otomatis lalu keluar.
## Contoh (jalankan dari folder proyek):
##   godot --path . -- --shot=user://menu.png
##   godot --path . -- --world --shot=user://dunia.png --frames=90
## Tambahkan --continue untuk membuka dunia tersimpan, --time=12 untuk
## mengatur jam, --weather=0/1/2 (cerah/berangin/hujan), dan --level=level_02
## untuk membuka level tertentu.
func _handle_capture_args() -> void:
	var shot := ""
	var frames := 60
	var open_world := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shot="):
			shot = arg.trim_prefix("--shot=")
		elif arg.begins_with("--frames="):
			frames = maxi(1, arg.trim_prefix("--frames=").to_int())
		elif arg.begins_with("--time="):
			debug_time = arg.trim_prefix("--time=").to_float()
			open_world = true
		elif arg.begins_with("--weather="):
			debug_weather = arg.trim_prefix("--weather=").to_int()
			open_world = true
		elif arg.begins_with("--level="):
			mode = arg.trim_prefix("--level=")
			save_path = save_path_for(mode)
			open_world = true
		elif arg == "--world":
			open_world = true
		elif arg == "--continue":
			continue_requested = true
			open_world = true
	if shot != "":
		# Mode tangkapan layar tidak boleh mengubah kemajuan level pemain.
		var level_manager := get_node_or_null("/root/LevelManager")
		if level_manager:
			level_manager.progress_path = "user://capture_progress.json"
	if open_world:
		get_tree().change_scene_to_file.call_deferred(WORLD_SCENE)
	if shot == "":
		return
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_png(shot)
	print("Tangkapan layar disimpan: ", ProjectSettings.globalize_path(shot))
	get_tree().quit()

# --- Pengaturan -------------------------------------------------------------

func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SETTINGS_PATH) != OK:
		return
	fullscreen = config.get_value("display", "fullscreen", fullscreen)
	vsync = config.get_value("display", "vsync", vsync)
	shadow_quality = clampi(config.get_value("graphics", "shadow_quality", shadow_quality), 0, SHADOW_LABELS.size() - 1)
	msaa = clampi(config.get_value("graphics", "msaa", msaa), 0, MSAA_LABELS.size() - 1)
	volume = clampi(config.get_value("audio", "volume", volume), 0, VOLUME_LEVELS.size() - 1)
	last_mode = config.get_value("game", "last_mode", last_mode)

func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("display", "vsync", vsync)
	config.set_value("graphics", "shadow_quality", shadow_quality)
	config.set_value("graphics", "msaa", msaa)
	config.set_value("audio", "volume", volume)
	config.set_value("game", "last_mode", last_mode)
	config.save(SETTINGS_PATH)

func apply_settings() -> void:
	RenderingServer.directional_shadow_atlas_set_size(SHADOW_ATLAS[shadow_quality], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTER[shadow_quality])
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTER[shadow_quality])
	get_viewport().msaa_3d = MSAA_VALUES[msaa]
	var level: float = VOLUME_LEVELS[volume] / 100.0
	AudioServer.set_bus_mute(0, level <= 0.0)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(level, 0.001)))

	# Mode jendela dan VSync tidak berlaku tanpa layar (headless) atau di browser.
	if DisplayServer.get_name() == "headless" or OS.has_feature("web"):
		return
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)

func set_and_apply(key: String, value: Variant) -> void:
	set(key, value)
	apply_settings()
	save_settings()

# --- Simpan dunia -----------------------------------------------------------

func has_save() -> bool:
	return FileAccess.file_exists(save_path)

static func save_path_for(mode_id: String) -> String:
	return SAVE_PATH if mode_id == "free" else "user://world_%s.json" % mode_id

## Apakah mode tertentu punya simpanan (dipakai menu untuk tombol Lanjutkan).
func has_save_for(mode_id: String) -> bool:
	return mode_id != "" and FileAccess.file_exists(save_path_for(mode_id))

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path))

func save_world(data: Dictionary) -> bool:
	data["version"] = SAVE_VERSION
	data["saved_at"] = Time.get_datetime_string_from_system()
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Gagal menyimpan dunia: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(data, "\t"))
	return true

## Mengembalikan Dictionary kosong kalau belum ada simpanan atau isinya rusak.
func load_world() -> Dictionary:
	if not has_save():
		return {}
	var text := FileAccess.get_file_as_string(save_path)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed
	push_warning("File simpanan rusak, dunia baru dibuat.")
	return {}

# --- Pindah scene -----------------------------------------------------------

## Buka sebuah mode. Kalau mode itu sudah punya simpanan, dunianya dilanjutkan.
func play_mode(mode_id: String) -> void:
	mode = mode_id
	save_path = save_path_for(mode_id)
	continue_requested = has_save()
	last_mode = mode_id
	save_settings()
	get_tree().paused = false
	get_tree().change_scene_to_file(WORLD_SCENE)

func start_new_world() -> void:
	play_mode("free")

func continue_world() -> void:
	play_mode(last_mode if last_mode != "" else "free")

## Hapus simpanan mode yang sedang dimainkan lalu muat ulang dunianya.
func restart_current() -> void:
	delete_save()
	var level_manager := get_node_or_null("/root/LevelManager")
	if level_manager and mode != "free":
		level_manager.reset_level(mode)
	play_mode(mode)

func back_to_menu() -> void:
	continue_requested = false
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)
