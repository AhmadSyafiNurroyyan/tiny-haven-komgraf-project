extends SceneTree
## Tes fitur iterasi 9 di dalam dunia permainan: mode Pilih (V), ikon toolbar,
## pratinjau merah saat bertabrakan, serta kabut yang tidak menutupi langit.
## Jalankan: godot --headless --path . -s res://tests/iteration9_world_test.gd

const TEST_SAVE := "user://test_world_i9.json"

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
	var world: Node = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	await process_frame

	_check(is_zero_approx(world._env.fog_sky_affect), "kabut tidak menutupi langit (bulan dan bintang terlihat)")

	var picker: ObjectPicker = world.picker
	_check(picker != null and picker.is_inside_tree(), "ObjectPicker ada di dunia")

	var icons := 0
	for button in world.hud._tool_buttons:
		if button.icon != null:
			icons += 1
	_check(icons == world.TOOLS.size(), "semua tombol toolbar punya ikon")

	# Pratinjau merah saat menimpa tenda, normal saat di tempat kosong.
	if not world.allowed_tools.has("tree"):
		world.allowed_tools.append("tree")
	world.select_tool(1)
	var tent: Node3D = null
	for node in world.placer._placed:
		if node.get_meta("record")["tool"] == "tent":
			tent = node
	world.placer.update_cursor(tent.position)
	var red := _ghost_override(world.placer._ghost)
	_check(red != null and red.albedo_color.r > 0.9 and red.albedo_color.a > 0.8, "pratinjau merah pekat saat bertabrakan")
	world.placer.update_cursor(Vector3(-8, 0, 8))
	_check(_ghost_override(world.placer._ghost) == null, "pratinjau kembali normal di tempat kosong")

	# Mode Pilih: pratinjau disembunyikan, klik tidak menaruh objek baru.
	picker.set_active(true)
	_check(not world.placer._ghost.visible, "pratinjau alat disembunyikan saat mode Pilih")
	_check(picker._nearest(tent.global_position) == tent, "tenda bisa dipilih dari posisinya")
	var count_before: int = world.placer.placed_count
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(640, 360)
	world._unhandled_input(click)
	_check(world.placer.placed_count == count_before, "klik di mode Pilih tidak menaruh objek")

	# Pindah dan putar, lalu catatan simpanan ikut berubah.
	picker._grab(tent)
	picker._drag_to(Vector3(-3, 0, 4))
	picker._rotate_held()
	picker._try_drop()
	var record: Dictionary = tent.get_meta("record")
	_check(Vector2(record["pos"][0], record["pos"][2]).is_equal_approx(Vector2(-3, 4)), "posisi baru tercatat")
	_check(is_equal_approx(float(record["rot"]), tent.rotation.y), "rotasi baru tercatat")

	world.save_world()
	world.queue_free()
	await process_frame
	gs.continue_requested = true
	var world2: Node = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world2)
	await process_frame
	var moved := false
	for node in world2.placer._placed:
		if node.get_meta("record")["tool"] == "tent":
			moved = Vector2(node.position.x, node.position.z).is_equal_approx(Vector2(-3, 4))
	_check(moved, "posisi pindahan ikut tersimpan dan dimuat")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	print("HASIL: ", "LULUS" if _failures.is_empty() else "GAGAL")
	quit(0 if _failures.is_empty() else 1)

func _ghost_override(ghost: Node) -> StandardMaterial3D:
	for mi in ghost.find_children("*", "MeshInstance3D", true, false):
		return (mi as MeshInstance3D).material_override as StandardMaterial3D
	return null
