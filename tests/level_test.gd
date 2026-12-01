extends SceneTree
## Tes sistem level dan tema (iterasi 6).
## Jalankan: godot --headless --path . -s res://tests/level_test.gd
## Kemajuan dan simpanan tes ditulis ke file terpisah lalu dihapus.

const TEST_PROGRESS := "user://test_progress.json"
const TEST_SAVE := "user://test_world_level.json"

var _failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  GAGAL ") + what)
	if not ok:
		_failures.append(what)

func _cleanup() -> void:
	for path in [TEST_PROGRESS, TEST_SAVE]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _open_world(mode: String) -> Node:
	var gs = root.get_node("GameState")
	gs.mode = mode
	gs.save_path = TEST_SAVE
	gs.continue_requested = false
	var world: Node = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	return world

func _run() -> void:
	_cleanup()
	var lm = root.get_node("LevelManager")
	var tm = root.get_node("ThemeManager")
	lm.progress_path = TEST_PROGRESS
	lm.load_progress()

	_check(lm.levels.size() == 3, "3 level dimuat dari resources/levels")
	_check(lm.is_unlocked(0) and not lm.is_unlocked(1), "awal: hanya level 1 terbuka")
	_check(not lm.free_mode_tools().has("fence"), "awal: pagar belum terbuka di Mode Bebas")
	_check(lm.free_mode_theme().id == "forest", "awal: Mode Bebas bertema Hutan")

	# Level 1: tema hutan, area kecil, pagar terkunci.
	var world := _open_world("level_01")
	await process_frame
	_check(tm.current.id == "forest", "level 1 memakai tema Hutan")
	_check(absf(world.build_radius - 14.0) < 0.01, "level 1: area bangun 14 m")
	world.select_tool(4)
	_check(world._tool_id() != "fence", "level 1: alat Pagar terkunci")

	# Level 1 (iterasi 8): bangun rumah, hiasi halamannya, lihat jendelanya menyala.
	world.select_tool(0)
	for corner in [Vector3(-3, 0, -3), Vector3(3, 0, -3), Vector3(3, 0, 3), Vector3(-3, 0, 3), Vector3(-3, 0, -3)]:
		world._on_left_click(corner)
	_check(world.walls.house_count() == 1, "level 1: tembok tertutup jadi rumah")
	world.select_tool(1)
	for z in [-2, 0, 2]:
		world._on_left_click(Vector3(5, 0, z))
	world.select_tool(2)
	for z in [0, 2]:
		world._on_left_click(Vector3(-5, 0, z))
	world.day_night.set_time(0.0)
	var house: HouseBuilder = world.walls.houses()[0]
	house.snap_lights()
	house._process(0.0)
	_check(lm.is_completed("level_01"), "level 1 selesai setelah semua tujuan")
	_check(lm.is_unlocked(1), "level 2 terbuka")
	_check(lm.free_mode_tools().has("fence") and lm.free_mode_tools().has("campfire"),
		"Mode Bebas mendapat pagar dan api unggun")
	_check(lm.free_mode_theme().id == "autumn", "Mode Bebas ikut tema level tertinggi yang terbuka")
	paused = false
	world.queue_free()
	await process_frame

	# Level 2: tema musim gugur, area lebih luas, pagar terbuka.
	var world2 := _open_world("level_02")
	await process_frame
	_check(tm.current.id == "autumn", "level 2 memakai tema Musim Gugur")
	_check(world2.build_radius > 14.0, "level 2: area bangun lebih luas")
	world2.select_tool(4)
	_check(world2._tool_id() == "fence", "level 2: alat Pagar bisa dipakai")
	world2.select_tool(7)
	_check(world2._tool_id() != "lantern", "level 2: Lentera masih terkunci")
	world2.select_tool(6)
	world2._on_left_click(Vector3(5, 0, 5))
	var fires: int = lm.count_of(lm.current.objectives[1])
	_check(fires == 1, "report campfire_lit menambah tujuan api unggun")
	_check(lm.progress_of("fires") == 1, "progress_of() (API teman tim) sama dengan count_of()")
	_check(world2.placer.tree_files.has("tree_oak_fall.glb"), "tema Musim Gugur memakai pohon gugur")

	# NightLight (dari teman tim): memudar pelan mengikuti siang-malam.
	var lamp = null
	for n in world2.placer.find_children("*", "OmniLight3D", true, false):
		if n.has_method("level"):
			lamp = n
	world2.day_night.set_time(0.0)
	lamp._process(3.0)
	var night_level: float = lamp.level()
	world2.day_night.set_time(12.0)
	lamp._process(1.0)
	var fading: float = lamp.level()
	lamp._process(3.0)
	_check(night_level > 0.99, "NightLight menyala penuh saat malam")
	_check(fading > 0.0 and fading < night_level, "NightLight memudar pelan, tidak langsung padam")
	_check(lamp.level() < 0.01, "NightLight padam saat siang")
	world2.queue_free()
	await process_frame

	# Level 3 memakai tema bersalju dan cuaca salju.
	var world3 := _open_world("level_03")
	await process_frame
	_check(tm.current.id == "winter" and world3.weather.snow, "level 3: tema Salju dan hujan jadi salju")
	world3.queue_free()
	await process_frame

	_cleanup()
	print("HASIL: ", "LULUS" if _failures.is_empty() else "GAGAL")
	quit(0 if _failures.is_empty() else 1)
