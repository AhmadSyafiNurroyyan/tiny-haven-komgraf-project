extends SceneTree
## Tes fitur iterasi 8: rumah mungil dari tembok tertutup.
## Jalankan: godot --headless --path . -s res://tests/iteration8_test.gd
## Kemajuan dan simpanan tes ditulis ke file terpisah lalu dihapus.

const TEST_SAVE := "user://test_world_i8.json"
const TEST_PROGRESS := "user://test_progress_i8.json"

var _failures: Array[String] = []

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	print(("  ok    " if ok else "  GAGAL ") + what)
	if not ok:
		_failures.append(what)

func _cleanup() -> void:
	for path in [TEST_SAVE, TEST_PROGRESS]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _square(half: float, center := Vector3.ZERO) -> PackedVector3Array:
	return PackedVector3Array([
		center + Vector3(-half, 0, -half), center + Vector3(half, 0, -half),
		center + Vector3(half, 0, half), center + Vector3(-half, 0, half),
		center + Vector3(-half, 0, -half)])

func _open_world(mode: String) -> Node:
	var gs = root.get_node("GameState")
	gs.mode = mode
	gs.save_path = TEST_SAVE
	var world: Node = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	return world

func _click_house(world: Node, half: float, center := Vector3.ZERO) -> void:
	world.select_tool(0)
	for p in _square(half, center):
		world._on_left_click(p)

func _run() -> void:
	_cleanup()
	root.get_node("LevelManager").progress_path = TEST_PROGRESS
	root.get_node("LevelManager").load_progress()
	_test_layout_rules()
	await _test_wall_builder()
	await _test_roof_and_lights()
	await _test_world_integration()
	await _test_level_goals()
	_cleanup()
	print("HASIL: ", "LULUS" if _failures.is_empty() else "GAGAL")
	quit(0 if _failures.is_empty() else 1)

# --- Aturan rumah (HouseLayout) ---------------------------------------------

func _test_layout_rules() -> void:
	print("== aturan rumah")
	var sq := _square(2.0)
	_check(HouseLayout.is_closed(sq) and HouseLayout.is_valid(sq), "persegi tertutup adalah rumah")
	var open := PackedVector3Array(sq.slice(0, 4))
	_check(not HouseLayout.is_closed(open) and not HouseLayout.is_valid(open), "tembok terbuka bukan rumah")
	var tiny := _square(0.5)
	_check(HouseLayout.is_closed(tiny) and not HouseLayout.is_valid(tiny), "rumah terlalu kecil ditolak")
	var bowtie := PackedVector3Array([Vector3(-2, 0, -2), Vector3(2, 0, 2), Vector3(2, 0, -2), Vector3(-2, 0, 2), Vector3(-2, 0, -2)])
	_check(not HouseLayout.is_valid(bowtie), "tembok yang menyilang ditolak")
	var triangle := PackedVector3Array([Vector3(0, 0, 0), Vector3(4, 0, 0), Vector3(2, 0, 3), Vector3(0, 0, 0)])
	_check(HouseLayout.is_valid(triangle), "segitiga (3 sudut) bisa jadi rumah")

	# Pintu: tepat satu, di sisi terpanjang, dan tidak ditabrak jendela.
	var rect := PackedVector3Array([Vector3(0, 0, 0), Vector3(6, 0, 0), Vector3(6, 0, 3), Vector3(0, 0, 3), Vector3(0, 0, 0)])
	var lay := HouseLayout.layout(rect)
	_check(int(lay["door_seg"]) == 0 and is_equal_approx(float(lay["door_t"]), 3.0), "pintu di tengah sisi terpanjang")
	var door_gap_count := 0
	var window_hits_door := false
	for seg in 4:
		var gaps := HouseLayout.gaps_for(seg, HouseLayout.side_length(rect, seg), lay)
		for g in gaps:
			if int(g["r0"]) == 0:
				door_gap_count += 1
		if seg == 0:
			var door: Dictionary = {}
			for g in gaps:
				if int(g["r0"]) == 0:
					door = g
			for g in gaps:
				if int(g["r0"]) != 0 and float(g["a"]) < float(door["b"]) and float(g["b"]) > float(door["a"]):
					window_hits_door = true
	_check(door_gap_count == 1, "rumah punya tepat satu pintu")
	_check(not window_hits_door, "jendela tidak menabrak pintu")
	_check(lay["windows"].size() >= 4, "rumah 6 x 3 m punya beberapa jendela")

	# Rumah kecil (semua sisi pendek) tetap pasti berpintu.
	var small := _square(1.0)
	var small_lay := HouseLayout.layout(small)
	var small_has_door := false
	for seg in 4:
		for g in HouseLayout.gaps_for(seg, HouseLayout.side_length(small, seg), small_lay):
			if int(g["r0"]) == 0:
				small_has_door = true
	_check(HouseLayout.is_valid(small) and small_has_door, "rumah 2 x 2 m tetap punya pintu")

	# Tembok biasa: aturan lama (pintu hanya di sisi lebih dari 4 m).
	_check(HouseLayout.gaps_for(0, 3.0, {}).is_empty(), "tembok biasa pendek: tanpa pintu")
	_check(HouseLayout.gaps_for(0, 5.0, {}).size() == 1, "tembok biasa panjang: satu pintu")

	# Titik dalam poligon cekung (bentuk U) tetap di dalam badan.
	var u_shape := PackedVector2Array([Vector2(0, 0), Vector2(6, 0), Vector2(6, 6), Vector2(4, 6), Vector2(4, 2), Vector2(2, 2), Vector2(2, 6), Vector2(0, 6)])
	_check(Geometry2D.is_point_in_polygon(HouseLayout.interior_point(u_shape), u_shape), "titik tengah poligon cekung ada di dalam badan")

# --- WallBuilder: menutup, undo, hapus, simpan -------------------------------

func _test_wall_builder() -> void:
	print("== tembok jadi rumah")
	var walls := WallBuilder.new()
	root.add_child(walls)
	var built: Array = []
	var lit_events: Array = []
	walls.house_built.connect(func(h: HouseBuilder) -> void: built.append(h))
	walls.house_lit.connect(func(h: HouseBuilder) -> void: lit_events.append(h))
	await process_frame

	for p in _square(2.0).slice(0, 3):
		walls.add_point(p)
	_check(not walls.is_closed(), "belum tertutup sebelum kembali ke titik awal")
	# Klik 1,2 m dari titik awal (di dalam CLOSE_SNAP) menempel ke titik awal.
	walls.add_point(Vector3(-1.2, 0, -2.0))
	_check(walls.is_closed() and walls.points[walls.points.size() - 1] == walls.points[0], "klik dekat titik awal menempel dan menutup tembok")
	walls.commit()
	_check(built.size() == 1 and walls.last_house == built[0], "house_built dikirim sekali dan last_house terisi")
	_check(walls.house_count() == 1 and walls.wall_count() == 1, "satu tembok, satu rumah")
	var house: HouseBuilder = walls.houses()[0]
	_check(house.get_parent() is MultiMeshInstance3D, "rumah adalah anak node tembok (ikut hilang bersama tembok)")

	# Batu tidak boleh menutup lubang pintu dan jendela.
	var wall_node: MultiMeshInstance3D = house.get_parent()
	_check(_openings_clear(wall_node, walls._finished[0]), "tidak ada batu di dalam lubang pintu dan jendela")

	# Simpan lalu muat: rumah dibangun ulang tanpa mengirim house_built.
	var data := walls.to_data()
	var walls2 := WallBuilder.new()
	root.add_child(walls2)
	var built2: Array = []
	walls2.house_built.connect(func(h: HouseBuilder) -> void: built2.append(h))
	walls2.load_data(data)
	await process_frame
	_check(walls2.house_count() == 1 and built2.is_empty(), "dimuat dari simpanan: rumah ada, sinyal house_built tidak dikirim")
	walls2.queue_free()

	# Tembok biasa dan tembok yang terlalu kecil tidak jadi rumah.
	for p in [Vector3(8, 0, 0), Vector3(12, 0, 0)]:
		walls.add_point(p)
	walls.commit()
	_check(walls.last_house == null and walls.house_count() == 1, "tembok lurus bukan rumah")
	for p in _square(0.5, Vector3(0, 0, 8)):
		walls.add_point(p)
	walls.commit()
	_check(walls.last_house == null and walls.house_count() == 1, "persegi 1 x 1 m terlalu kecil jadi rumah")

	# Undo menghapus tembok terakhir; rumah pertama masih ada.
	_check(walls.undo() and walls.house_count() == 1, "undo tembok kecil: rumah masih ada")
	walls.undo()
	_check(walls.house_count() == 1, "undo tembok lurus: rumah masih ada")
	# Hapus lewat erase_near menghapus rumah bersama temboknya.
	_check(walls.erase_near(Vector3(0, 0, -2), 1.0), "erase_near menemukan tembok rumah")
	await process_frame
	_check(walls.house_count() == 0 and walls.wall_count() == 0, "menghapus tembok ikut menghapus rumah")

	# Undo setelah rumah jadi menghapus rumah utuh.
	for p in _square(2.0):
		walls.add_point(p)
	walls.commit()
	_check(walls.house_count() == 1, "rumah dibangun lagi")
	walls.undo()
	await process_frame
	_check(walls.house_count() == 0, "undo menghapus rumah utuh")
	walls.queue_free()
	await process_frame

## Periksa batu di MultiMesh: tidak ada yang memotong lubang pintu atau jendela.
func _openings_clear(wall_node: MultiMeshInstance3D, pts: PackedVector3Array) -> bool:
	var lay := HouseLayout.layout(pts)
	var stones: Array = wall_node.get_meta("stones")
	for seg in pts.size() - 1:
		var a := pts[seg]
		var dir := (pts[seg + 1] - a).normalized()
		var seg_len := HouseLayout.side_length(pts, seg)
		var gaps := HouseLayout.gaps_for(seg, seg_len, lay)
		for xf: Transform3D in stones:
			var rel := xf.origin - a
			var t := rel.dot(dir)
			var across := (rel - dir * t).length()
			if across > 0.05 or t < 0.0 or t > seg_len:
				continue  # batu dari sisi lain
			var row := int(floor(xf.origin.y / HouseLayout.ROW_H))
			var half := xf.basis.x.length() * 0.5
			for g in gaps:
				if row < int(g["r0"]) or row > int(g["r1"]):
					continue
				if t + half > float(g["a"]) + 0.01 and t - half < float(g["b"]) - 0.01:
					return false
	return true

# --- Atap, lantai, kaca, dan lampu --------------------------------------------

func _test_roof_and_lights() -> void:
	print("== atap, kaca, dan lampu")
	var world := _open_world("level_01")  # tema Hutan
	await process_frame
	var walls: WallBuilder = world.walls
	_click_house(world, 3.0, Vector3(0, 0, 10))
	var house: HouseBuilder = walls.houses()[0]

	# Atap limas: puncak di atas tembok, normal menghadap atas, winding sesuai Godot.
	_check(house.roof_mesh != null and not house.roof_flat, "persegi mendapat atap limas")
	var arrays := (house.roof_mesh.mesh as ArrayMesh).surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var top := 0.0
	for v in verts:
		top = maxf(top, v.y)
	_check(top > HouseLayout.WALL_H + 0.3, "puncak atap lebih tinggi dari tembok")
	var up_tris := 0
	var winding_ok := true
	for i in range(0, verts.size(), 3):
		var geo := (verts[i + 2] - verts[i]).cross(verts[i + 1] - verts[i]).normalized()
		if geo.dot(normals[i]) < 0.99:
			winding_ok = false
		if normals[i].y > 0.2:
			up_tris += 1
	_check(winding_ok, "arah sisi depan setiap segitiga atap sama dengan normalnya")
	_check(up_tris == 4, "limas persegi punya 4 bidang atap yang menghadap atas")
	var floor_mesh: MeshInstance3D = house.get_node_or_null("Floor")
	_check(floor_mesh != null and floor_mesh.mesh != null, "rumah punya lantai")

	# Warna atap mengikuti tema (hutan: terakota; salju: putih kebiruan).
	var forest_roof := _average_roof_value(house)
	world.queue_free()
	await process_frame
	var winter_world := _open_world("level_03")  # tema Salju
	await process_frame
	_click_house(winter_world, 3.0, Vector3(0, 0, 10))
	var winter_house: HouseBuilder = winter_world.walls.houses()[0]
	_check(_average_roof_value(winter_house) > forest_roof + 0.1, "atap tema Salju lebih terang dari tema Hutan")
	winter_world.queue_free()
	await process_frame

	# Poligon cekung (bentuk U) tetap mendapat atap, datar kalau limas mustahil.
	var world2 := _open_world("free")
	await process_frame
	world2.select_tool(0)
	var u_points: Array[Vector3] = [Vector3(0, 0, 0), Vector3(8, 0, 0), Vector3(8, 0, 8), Vector3(5.5, 0, 8), Vector3(5.5, 0, 3), Vector3(2.5, 0, 3), Vector3(2.5, 0, 8), Vector3(0, 0, 8), Vector3(0, 0, 0)]
	for p in u_points:
		world2._on_left_click(p)
	var u_house: HouseBuilder = world2.walls.houses()[0] if world2.walls.house_count() > 0 else null
	_check(u_house != null and u_house.roof_mesh != null, "rumah bentuk U tetap jadi dan beratap")
	_check(u_house != null and u_house.roof_flat, "bentuk U memakai atap datar (limas mustahil)")
	world2.queue_free()
	await process_frame

	# Kaca dan lampu: malam menyala, siang redup, lampu memudar pelan.
	var world3 := _open_world("free")
	await process_frame
	_click_house(world3, 3.0)
	var h: HouseBuilder = world3.walls.houses()[0]
	var lit_count := [0]
	h.lit.connect(func() -> void: lit_count[0] += 1)
	world3.day_night.set_time(12.0)
	h.snap_lights()
	h._process(0.0)
	var day_glow: float = h.glass_material().emission_energy_multiplier
	_check(h.glow_level() < 0.01 and lit_count[0] == 0, "siang: lampu rumah padam dan sinyal lit belum dikirim")
	var interior: NightLight = h.get_node("InteriorLight")
	world3.day_night.set_time(0.0)
	interior._process(1.0)
	h._process(1.0)
	var fading := h.glow_level()
	_check(fading > 0.0 and fading < 1.0, "malam tiba: lampu rumah memudar pelan, tidak langsung menyala")
	interior._process(5.0)
	h._process(5.0)
	var night_glow: float = h.glass_material().emission_energy_multiplier
	_check(h.glow_level() > 0.99 and night_glow > day_glow * 5.0, "malam: kaca menyala jauh lebih terang dari siang")
	_check(lit_count[0] == 1, "sinyal lit dikirim tepat sekali saat jendela menyala")
	h._process(1.0)
	_check(lit_count[0] == 1, "sinyal lit tidak diulang selama masih malam")
	_check(interior.max_energy > 0.0 and h.is_inside(h.center) and interior.position.y > 0.2, "lampu dalam ada di dalam rumah")
	_check(h.is_near(Vector3(5, 0, 0)) and not h.is_near(Vector3(12, 0, 0)), "halaman rumah: 2 m dari tembok dekat, 9 m jauh")
	# Pintu menghadap keluar dari rumah.
	_check(h.door_normal.dot(h.door_position - h.center) > 0.0, "pintu menghadap keluar")
	world3.queue_free()
	await process_frame

func _average_roof_value(house: HouseBuilder) -> float:
	var arrays := (house.roof_mesh.mesh as ArrayMesh).surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var total := 0.0
	for c in colors:
		total += c.v
	return total / colors.size()

# --- Dunia: klik, tantangan, simpan -----------------------------------------------

func _test_world_integration() -> void:
	print("== dunia")
	var world := _open_world("free")
	await process_frame
	_click_house(world, 3.0)
	_check(world.walls.house_count() == 1 and world.walls.points.is_empty(), "klik titik awal menutup dan menyelesaikan tembok sendiri")
	_check(world.challenges.is_done("house"), "tantangan rumah selesai di Mode Bebas")
	# Rumah menyala saat malam: tantangan jendela menyala.
	world.day_night.set_time(0.0)
	var house: HouseBuilder = world.walls.houses()[0]
	house.snap_lights()
	house._process(0.0)
	_check(world.challenges.is_done("house_lit"), "tantangan jendela menyala selesai saat malam")

	# Tembok kecil tidak jadi rumah dan pemain diberi tahu lewat toast.
	var before: int = world.walls.house_count()
	world.select_tool(0)
	for p in _square(0.5, Vector3(10, 0, 10)):
		world._on_left_click(p)
	_check(world.walls.house_count() == before, "persegi kecil di dunia tidak jadi rumah")

	# Simpan dan muat: rumah kembali, termasuk lampunya.
	world.save_world()
	world.queue_free()
	await process_frame
	var gs = root.get_node("GameState")
	gs.continue_requested = true
	var world2: Node = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world2)
	await process_frame
	gs.continue_requested = false
	_check(world2.walls.house_count() == 1, "rumah kembali setelah dunia dimuat")
	_check(world2.walls.houses()[0].get_node_or_null("InteriorLight") != null, "rumah yang dimuat punya lampu dalam")
	world2.queue_free()
	await process_frame

# --- Tujuan level -----------------------------------------------------------------

func _test_level_goals() -> void:
	print("== tujuan level")
	var lm = root.get_node("LevelManager")
	lm.progress_path = TEST_PROGRESS
	lm.load_progress()
	# Kemajuan level 1 dari dunia-dunia tes sebelumnya dibersihkan dulu.
	lm.reset_level("level_01")
	var world := _open_world("level_01")
	await process_frame

	# Pohon yang ditaruh sebelum rumah ada tidak dihitung, tapi dihitung saat rumah jadi.
	world.select_tool(1)
	world._on_left_click(Vector3(5, 0, 0))   # dekat rumah yang akan dibangun
	world._on_left_click(Vector3(-11, 0, 8)) # jauh dari rumah
	_check(lm.progress_of("yard_trees") == 0, "pohon sebelum ada rumah belum dihitung")
	_click_house(world, 3.0)
	_check(lm.progress_of("house") == 1, "tujuan 'bangun rumah' tercentang")
	_check(lm.progress_of("yard_trees") == 1, "pohon yang sudah ada di halaman ikut dihitung saat rumah jadi")
	world.select_tool(1)
	world._on_left_click(Vector3(5, 0, 2))
	_check(lm.progress_of("yard_trees") == 2, "pohon baru di halaman dihitung")
	world._on_left_click(Vector3(-11, 0, -8))
	_check(lm.progress_of("yard_trees") == 2, "pohon jauh dari rumah tidak dihitung")
	world.select_tool(2)
	world._on_left_click(Vector3(-5, 0, 0))
	_check(lm.progress_of("yard_rocks") == 1, "batu di halaman dihitung")

	# Rumah kedua tidak menghitung ulang objek yang sudah di halaman rumah pertama.
	var trees_before: int = lm.progress_of("yard_trees")
	world.select_tool(0)
	for p in _square(2.0, Vector3(8, 0, 0)):
		world._on_left_click(p)
	_check(world.walls.house_count() == 2, "rumah kedua jadi")
	_check(lm.progress_of("yard_trees") == trees_before, "rumah kedua tidak menghitung ulang objek rumah pertama")

	# Jendela menyala di malam hari menyelesaikan tujuan terakhir.
	world.select_tool(1)
	world._on_left_click(Vector3(5, 0, -2))
	world.select_tool(2)
	world._on_left_click(Vector3(-5, 0, 2))
	_check(not lm.is_completed("level_01"), "level belum selesai sebelum jendela menyala")
	world.day_night.set_time(0.0)
	for h in world.walls.houses():
		h.snap_lights()
		h._process(0.0)
	_check(lm.progress_of("glow") == 1, "tujuan 'jendela menyala' tercentang saat malam")
	_check(lm.is_completed("level_01"), "level 1 selesai lewat tujuan suasana")
	world.queue_free()
	await process_frame

	# Level 2 dan 3 punya tujuan halaman rumah.
	var ids2: Array[String] = []
	for o in lm.get_level("level_02").objectives:
		ids2.append(o.event)
	var ids3: Array[String] = []
	for o in lm.get_level("level_03").objectives:
		ids3.append(o.event)
	_check(ids2.has("plant_near_house") and ids3.has("lantern_near_house"), "level 2 dan 3 punya tujuan halaman rumah")
	_check(lm.get_level("level_03").tools.has("lantern") and lm.get_level("level_02").tools.has("plant"), "alat untuk tujuan itu tersedia di levelnya")
	_cleanup()
