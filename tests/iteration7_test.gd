extends SceneTree
## Tes fitur iterasi 7: skala, tanah bernoise, jalan setapak, suara.
## Jalankan: godot --headless --path . -s res://tests/iteration7_test.gd

const TEST_SAVE := "user://test_world_i7.json"
## Tinggi tenda Kenney (tent_detailedOpen.glb), patokan skala dunia.
const TENT_HEIGHT := 0.56

var _failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  GAGAL ") + what)
	if not ok:
		_failures.append(what)

func _run() -> void:
	var gs = root.get_node("GameState")
	gs.save_path = TEST_SAVE
	gs.continue_requested = false
	# Kemajuan level pemain tidak boleh ikut memengaruhi tes: kalau Level 3
	# sudah terbuka, Mode Bebas bertema salju dan suara hujan sengaja dimatikan.
	var lm = root.get_node("LevelManager")
	lm.progress_path = "user://test_progress_i7.json"
	lm.load_progress()
	var world: Node = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	await process_frame

	# Skala: pintu tembok cukup tinggi, tapi tembok dan domba tidak raksasa.
	var wall_height: float = WallBuilder.ROW_H * WallBuilder.ROWS
	var door_height: float = WallBuilder.ROW_H * WallBuilder.DOOR_ROWS
	_check(wall_height < TENT_HEIGHT * 2.2, "tembok tidak lebih dari 2x tinggi tenda")
	_check(door_height > TENT_HEIGHT, "pintu tembok lebih tinggi dari tenda")
	var sheep: Node3D = world.sheep[0]
	var sheep_height: float = 0.6 * sheep.scale.y  # badan + kepala ~0,6 m sebelum diskalakan
	_check(sheep_height < TENT_HEIGHT, "domba lebih pendek dari tenda")

	# Tanah memakai shader noise dan warnanya tetap mengikuti tema.
	var ground_mat: ShaderMaterial = world._ground_material
	_check(ground_mat != null and ground_mat.shader.resource_path.ends_with("ground.gdshader"), "tanah memakai shader noise")
	world.day_night.set_time(12.0)
	var day_color: Color = ground_mat.get_shader_parameter("base_color")
	world.day_night.set_time(0.0)
	var night_color: Color = ground_mat.get_shader_parameter("base_color")
	_check(not day_color.is_equal_approx(night_color), "warna tanah berubah siang-malam")

	# Jalan setapak: satu tile per sel, belokan di titik belok, rumput tile menyatu.
	var path: Footpath = world.footpath
	var cells := Footpath.trace(Footpath.WAYPOINTS)
	_check(path.get_child_count() == cells.size() and cells.size() > 20, "jalan setapak tersusun dari tile")
	var cells_ok := true
	for i in cells.size() - 1:
		cells_ok = cells_ok and absi(cells[i + 1].x - cells[i].x) + absi(cells[i + 1].y - cells[i].y) == 1
	_check(cells_ok, "sel jalan bersambung tanpa lompatan")
	var has_grass := false
	var has_dirt := false
	for mi in path.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (mi as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			var surface_name := mesh.surface_get_material(s).resource_name.to_lower()
			has_grass = has_grass or surface_name.contains("grass")
			has_dirt = has_dirt or surface_name.contains("dirt")
	_check(has_dirt and not has_grass, "tile jalan hanya berisi tanah, rumputnya dari bidang tanah")
	var tree_on_path := false
	for tree in world.get_node("BorderForest").get_children():
		tree_on_path = tree_on_path or path.is_near(tree.position, 1.0)
	_check(not tree_on_path, "tidak ada pohon hutan di atas jalan")

	# Suara suasana: jangkrik saat malam, burung saat siang, hujan saat hujan.
	var sound: Soundscape = world.soundscape
	world.weather.set_kind(Weather.Kind.CLEAR)
	world.weather.snap_to_target()
	world.day_night.set_time(0.0)
	sound._mix(1.0)
	_check(sound.weight_of("night") > 0.9 and sound.weight_of("day") < 0.05, "malam: jangkrik terdengar")
	world.day_night.set_time(12.0)
	sound._mix(1.0)
	_check(sound.weight_of("day") > 0.6 and sound.weight_of("night") < 0.05, "siang: suara siang terdengar")
	world.weather.set_kind(Weather.Kind.RAIN)
	world.weather.snap_to_target()
	sound._mix(1.0)
	_check(sound.weight_of("rain") > 0.9, "hujan terdengar")
	for id in ["day", "night", "rain"]:
		var player: AudioStreamPlayer = sound._ambience[id]
		var wav := player.stream as AudioStreamWAV
		_check(wav != null and wav.loop_mode != AudioStreamWAV.LOOP_DISABLED, "suara %s berulang (loop)" % id)

	# Efek saat menaruh objek, dan api unggun punya suara 3D yang hanya saat malam.
	for tool in ["campfire", "tree", "rock"]:  # Mode Bebas bisa belum membuka semua alat
		if not world.allowed_tools.has(tool):
			world.allowed_tools.append(tool)
	world.select_tool(6)  # Api
	world._on_left_click(Vector3(5, 0, -5))
	_check(sound.last_effect == "ignite", "bunyi saat menaruh api unggun")
	world.select_tool(1)  # Pohon
	world._on_left_click(Vector3(-5, 0, -5))
	_check(sound.last_effect == "rustle", "pohon punya bunyi sendiri")
	world.select_tool(2)  # Batu
	world._on_left_click(Vector3(-6, 0, -6))
	_check(sound.last_effect == "rock", "batu punya bunyi sendiri")
	world.select_tool(6)
	var fire_index: int = world.placer._placed.size() - 3
	var fire: Node = world.placer._placed[fire_index]
	var crackle := fire.find_children("*", "AudioStreamPlayer3D", true, false)
	_check(crackle.size() == 1, "api unggun punya suara 3D")
	world.day_night.set_time(0.0)
	_check(crackle.size() == 1 and crackle[0].playing, "api berbunyi saat malam")
	world.day_night.set_time(12.0)
	_check(crackle.size() == 1 and not crackle[0].playing, "api diam saat siang")
	var ghost_sound := false
	if world.placer._ghost:
		ghost_sound = not world.placer._ghost.find_children("*", "AudioStreamPlayer3D", true, false).is_empty()
	_check(not ghost_sound, "pratinjau api tidak bersuara")

	# Pengaturan volume tersimpan dan diterapkan ke bus Master.
	var volume_before: int = gs.volume
	gs.set_and_apply("volume", 0)
	_check(AudioServer.is_bus_mute(0), "volume 0 membisukan suara")
	gs.set_and_apply("volume", volume_before)
	_check(not AudioServer.is_bus_mute(0), "volume dikembalikan")

	# Catatan: di mode headless, driver audio Dummy tidak pernah memproses
	# suara, jadi loop yang berputar dilaporkan "leaked" saat keluar.
	# Peringatan itu hanya muncul di tes, bukan di game.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("HASIL: ", "LULUS" if _failures.is_empty() else "GAGAL")
	quit(0 if _failures.is_empty() else 1)
