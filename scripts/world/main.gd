extends Node3D
## Dunia permainan Tiny Haven (iterasi 4, ditambah iterasi 5).
##
## Iterasi 5 menambahkan siklus siang-malam (day_night_cycle.gd), cuaca
## hujan dan angin (weather.gd + shader goyangan pohon), tantangan santai
## (challenges.gd), dan domba yang berkumpul di api unggun saat malam.
##
## Iterasi 6 menambahkan dua mode:
##   - Petualangan: level dari resources/levels/. Setiap level memakai tema
##     sendiri, membatasi alat yang bisa dipakai, dan punya tujuan. Setiap
##     aksi pemain dilaporkan ke LevelManager.report(event).
##   - Mode Bebas: semua alat dan tema dari level tertinggi yang sudah
##     terbuka, ditambah tantangan santai iterasi 5.
##
## Iterasi 7 (fondasi dan suasana): tanah bernoise (shaders/ground.gdshader),
## jalan setapak dari tile Kenney (footpath.gd), suara suasana dan efek
## (soundscape.gd), serta skala tembok dan domba yang disamakan dengan model
## Kenney.
##
## Iterasi 8 (rumah mungil): tembok yang ditutup kembali ke titik awalnya
## otomatis jadi rumah (house_layout.gd, house_builder.gd). Rumah punya atap,
## pintu, dan jendela yang menyala saat malam. Tujuan level kini berbasis
## suasana: membangun rumah, menata halamannya, dan melihat jendelanya menyala.
##
## Iterasi 10 (polesan dan presentasi): efek tilt-shift miniatur (M), mode foto
## tanpa HUD (P), panel debug grafis (F3), dan kolam air dengan efek Fresnel.
##
## Pemain masuk ke sini dari tombol Mulai atau Lanjutkan di menu utama.
## Suasananya disamakan dengan menu: malam ungu, bulan sabit, kunang-kunang,
## dan cahaya hangat dari api unggun serta lentera yang ditaruh pemain.
##
## Kontrol lengkap tampil di HUD (scripts/ui/game_hud.gd). Ringkasnya:
##   1-9 pilih alat | Klik kiri taruh | Klik kanan selesai tembok / putar
##   R putar | Z undo | Shift kunci grid | F5 simpan | Esc jeda
##   T kecepatan waktu | C ganti cuaca | J daftar tantangan
##   M tilt-shift | P mode foto | F3 panel debug
##   Q/E atau klik tengah + geser putar kamera | PgUp/PgDn atau Shift+Scroll miringkan | Scroll zoom | WASD/Panah geser kamera

const CameraRigScript = preload("res://scripts/world/camera_rig.gd")
const WallBuilderScript = preload("res://scripts/world/wall_builder.gd")
const SheepScript = preload("res://scripts/world/sheep.gd")
const FirefliesScript = preload("res://scripts/world/fireflies.gd")
const NightSkyShader = preload("res://shaders/night_sky.gdshader")
const GroundShader = preload("res://shaders/ground.gdshader")

## Urutan alat = urutan tombol di toolbar dan tombol angka 1-9.
const TOOLS: Array[Dictionary] = [
	{"id": "wall", "name": "Tembok", "desc": "Tembok batu: klik titik-titik, klik kanan untuk selesai. Klik titik awal lagi untuk menutupnya jadi rumah"},
	{"id": "tree", "name": "Pohon", "desc": "Pohon: bentuk dan ukuran diacak setiap ditaruh"},
	{"id": "rock", "name": "Batu", "desc": "Batu, tunggul, dan tumpukan kayu"},
	{"id": "plant", "name": "Tanaman", "desc": "Bunga dan jamur kecil"},
	{"id": "fence", "name": "Pagar", "desc": "Pagar kayu: tekan R untuk memutar"},
	{"id": "tent", "name": "Tenda", "desc": "Tenda kemah"},
	{"id": "campfire", "name": "Api", "desc": "Api unggun: sumber cahaya hangat yang berkedip"},
	{"id": "lantern", "name": "Lentera", "desc": "Lentera: cahaya lembut untuk jalan setapak"},
	{"id": "erase", "name": "Hapus", "desc": "Hapus: klik objek atau tembok di dalam lingkaran merah"},
]

# Palet dari assets/icon/icon-game.png (sama dengan menu_world.gd)
const NIGHT_DEEP := Color("0b0b2f")
const PURPLE := Color("892bd8")
const LAVENDER := Color("c9a8ff")
const GRASS := Color(0.09, 0.5, 0.39)

## Area bangun Mode Bebas. Di mode level, jari-jarinya diambil dari LevelData.
const FREE_BUILD_RADIUS := 24.0
## Event yang dilaporkan ke LevelManager saat objek dengan alat ini ditaruh.
const PLACE_EVENTS := {
	"tree": "tree_planted",
	"rock": "rock_placed",
	"plant": "plant_placed",
	"fence": "fence_placed",
	"tent": "tent_placed",
	"campfire": "campfire_lit",
	"lantern": "lantern_lit",
}
## Iterasi 7: bunyi saat menaruh objek, berbeda untuk tiap alat.
const PLACE_SOUNDS := {
	"tree": "rustle",
	"rock": "rock",
	"plant": "plant",
	"fence": "wood",
	"tent": "wood",
	"campfire": "ignite",
	"lantern": "ting",
}
## Sisi tembok lebih panjang dari ini otomatis punya pintu (wall_builder.gd).
const DOOR_MIN_LENGTH := 4.0
## Alat yang objeknya dihitung sebagai "di halaman rumah" (event <alat>_near_house).
const YARD_TOOLS: Array[String] = ["tree", "rock", "plant", "lantern", "campfire"]
const BORDER_INNER := 27.0
const BORDER_OUTER := 40.0
const GRID_STEP := 0.5
## Dunia baru dimulai menjelang malam supaya lentera langsung menyala.
const START_HOUR := 19.5

var cam_rig
var walls
var placer: PropPlacer
var hud: GameHud
var day_night: DayNightCycle
var weather: Weather
var soundscape: Soundscape
var footpath: Footpath
## Iterasi 9: mode Pilih (V) untuk menyorot, memindah, dan memutar objek.
var picker: ObjectPicker
var challenges := Challenges.new()
var sheep: Array[Sheep] = []
## Level yang sedang dimainkan. null = Mode Bebas.
var level: LevelData
var build_radius := FREE_BUILD_RADIUS
var allowed_tools: Array[String] = []

var _tool_index := 0
var _cursor: Variant = null
var _wall_marker: MeshInstance3D
var _moon: DirectionalLight3D
var _env: Environment
var _sky_material: ShaderMaterial
var _ground_material: ShaderMaterial
var _tick: float = 0.0
var _fireflies: CPUParticles3D
var _was_raining := false
var _sheep_reported := false

# Iterasi 10: wireframe di panel debug hanya tersedia untuk mesh yang dibuat
# setelah flag ini aktif, jadi dipanggil sedini mungkin.
func _init() -> void:
	RenderingServer.set_debug_generate_wireframes(true)

func _ready() -> void:
	_setup_mode()
	_setup_environment()
	_setup_ground()
	footpath = Footpath.new()
	footpath.name = "Footpath"
	add_child(footpath)
	footpath.build()
	_build_border_forest()

	cam_rig = CameraRigScript.new()
	cam_rig.dist = 8.0  # objek Kenney kecil, jadi kamera awal dibuat lebih dekat
	add_child(cam_rig)
	walls = WallBuilderScript.new()
	add_child(walls)
	walls.house_built.connect(_on_house_built)
	walls.house_lit.connect(_on_house_lit)
	placer = PropPlacer.new()
	placer.tree_files = ThemeManager.current.tree_files()
	add_child(placer)
	_wall_marker = _make_marker()
	add_child(_wall_marker)

	for i in 5:
		var s = SheepScript.new()
		s.position = Vector3(randf_range(-10, 10), 0, randf_range(-10, 10))
		add_child(s)
		sheep.append(s)
	var fireflies := FirefliesScript.new()
	add_child(fireflies)
	fireflies.emission_box_extents = Vector3(build_radius, 1.5, build_radius)
	fireflies.amount = 120
	_fireflies = fireflies

	hud = GameHud.new()
	add_child(hud)
	hud.add_to_group("hud")  # Iterasi 10: HUD disembunyikan oleh mode foto
	var names: Array[String] = []
	for tool in TOOLS:
		names.append(tool["name"])
	hud.build(names)
	hud.tool_selected.connect(select_tool)
	hud.save_requested.connect(save_world)
	hud.menu_requested.connect(_on_menu_requested)
	hud.restart_requested.connect(GameState.restart_current)
	hud.next_level_requested.connect(_on_next_level)
	for i in TOOLS.size():
		hud.set_tool_locked(i, not allowed_tools.has(TOOLS[i]["id"]))
	LevelManager.progress_changed.connect(_on_progress_changed)
	LevelManager.objective_completed.connect(func(objective: ObjectiveData) -> void:
		hud.show_toast("Tujuan selesai: " + objective.title))
	LevelManager.level_completed.connect(_on_level_completed)

	day_night = DayNightCycle.new()
	day_night.time_of_day = START_HOUR
	day_night.theme = ThemeManager.current
	add_child(day_night)
	day_night.lights_changed.connect(_on_lights_changed)
	day_night.new_day.connect(_on_new_day)
	day_night.setup(_moon, _env, _sky_material, _ground_material)

	weather = Weather.new()
	weather.follow = cam_rig
	weather.day_night = day_night
	add_child(weather)
	weather.set_snow(ThemeManager.current.snow)
	weather.weather_changed.connect(func(label: String) -> void: hud.show_toast("Cuaca: " + label))

	soundscape = Soundscape.new()
	soundscape.day_night = day_night
	soundscape.weather = weather
	add_child(soundscape)

	challenges.completed.connect(func(title: String) -> void: hud.show_toast("Tantangan selesai: " + title))

	if GameState.continue_requested and _load_world():
		hud.show_toast("Dunia dimuat")
	else:
		_build_starter_camp()
		hud.show_toast(level.title if level else "Selamat datang di Tiny Haven")
	if GameState.debug_time >= 0.0:
		day_night.set_time(GameState.debug_time)
	if GameState.debug_weather >= 0:
		weather.auto_change = false
		weather.set_kind(clampi(GameState.debug_weather, 0, Weather.LABELS.size() - 1) as Weather.Kind)
		weather.snap_to_target()
	# Iterasi 10: tilt-shift (M), mode foto (P), panel debug (F3), dan kolam air.
	for script_path in ["res://scripts/world/tilt_shift_layer.gd",
			"res://scripts/ui/photo_mode.gd",
			"res://scripts/ui/debug_panel.gd"]:
		add_child(load(script_path).new())
	_build_pond()
	_setup_picker()
	# Lampu yang dibuat sebelum jam diatur langsung disesuaikan, tidak memudar dulu.
	placer.snap_lights()
	walls.snap_lights()
	select_tool(0)
	_update_stats()
	_update_world_info()

func _process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	_update_world_info()
	_update_sheep()
	var raining := weather.is_raining()
	if raining:
		_complete("rain")
		if not _was_raining:
			LevelManager.report("rain_seen")
	_was_raining = raining

func _update_world_info() -> void:
	var phase := "Malam" if day_night.is_night() else "Siang"
	hud.set_world_info("%s %s   %s   Waktu %s" % [
		phase, day_night.clock_text(), weather.label(), day_night.speed_label()])

# --- Mode dan level ----------------------------------------------------------

## Tentukan level, tema, alat, dan luas area dari mode yang dipilih di menu.
func _setup_mode() -> void:
	level = LevelManager.get_level(GameState.mode)
	if level:
		LevelManager.start_level(level)
		build_radius = level.build_radius
		allowed_tools = level.tools.duplicate()
	else:
		LevelManager.stop()
		# Mode Bebas mengikuti tema level tertinggi yang sudah terbuka.
		ThemeManager.apply(LevelManager.free_mode_theme())
		build_radius = FREE_BUILD_RADIUS
		allowed_tools = LevelManager.free_mode_tools().duplicate()
	if not allowed_tools.has("wall"):
		allowed_tools.append("wall")
	if not allowed_tools.has("erase"):
		allowed_tools.append("erase")

func _on_progress_changed(_objective: ObjectiveData, _count: int) -> void:
	_refresh_challenges()

func _on_level_completed(done_level: LevelData) -> void:
	save_world()
	hud.show_level_complete(done_level.title, done_level.unlock_text, LevelManager.next_level() != null)

func _on_next_level() -> void:
	save_world()
	var next := LevelManager.next_level()
	if next:
		GameState.play_mode(next.id)

## Selesaikan tembok yang sedang dibuat lalu laporkan ke LevelManager:
## tembok baru, tembok berpintu, dan tembok yang mengurung tenda.
func _commit_wall() -> void:
	var pts: Array[Vector3] = walls.points.duplicate()
	walls.commit()
	if pts.size() < 2:
		return
	LevelManager.report("wall_built")
	var flat := PackedVector2Array()
	for p in pts:
		flat.append(Vector2(p.x, p.z))
	if walls.last_house != null:
		# Setiap rumah pasti punya satu pintu, walau sisinya pendek.
		LevelManager.report("door_built")
	else:
		for i in flat.size() - 1:
			if flat[i].distance_to(flat[i + 1]) > DOOR_MIN_LENGTH:
				LevelManager.report("door_built")
				break
		if flat.size() >= 4 and flat[0].distance_to(flat[flat.size() - 1]) <= HouseLayout.CLOSE_SNAP:
			hud.show_toast("Tembok tertutup, tapi terlalu kecil atau kusut untuk jadi rumah")
	if flat.size() >= 4 and flat[0].distance_to(flat[flat.size() - 1]) <= Challenges.CLOSE_DISTANCE:
		for tent in placer.positions_of("tent"):
			if Geometry2D.is_point_in_polygon(Vector2(tent.x, tent.z), flat):
				LevelManager.report("fortress_built")
				break

# --- Rumah mungil (iterasi 8) ----------------------------------------------------

## Dipanggil WallBuilder saat pemain menutup tembok jadi rumah. Level hanya
## mendengar: kita melapor, LevelManager yang menghitung.
func _on_house_built(house: HouseBuilder) -> void:
	LevelManager.report("house_built")
	soundscape.play("ting")
	var text := "Rumah mungil jadi!"
	if day_night.daylight > 0.5:
		text += " Tunggu malam supaya jendelanya menyala."
	hud.show_toast(text)
	_complete("house")
	# Objek yang sudah ada di halaman rumah ikut dihitung.
	for tool_id in YARD_TOOLS:
		for pos in placer.positions_of(tool_id):
			if house.is_near(pos) and not _near_other_house(pos, house):
				LevelManager.report(tool_id + "_near_house")

func _on_house_lit(_house: HouseBuilder) -> void:
	LevelManager.report("house_lit")
	_complete("house_lit")

## Objek baru yang ditaruh di halaman rumah dilaporkan sebagai <alat>_near_house.
func _report_yard_prop(tool_id: String, p: Vector3) -> void:
	if not YARD_TOOLS.has(tool_id):
		return
	for house in walls.houses():
		if house.is_near(p):
			LevelManager.report(tool_id + "_near_house")
			return

func _near_other_house(p: Vector3, except: HouseBuilder) -> bool:
	for house in walls.houses():
		if house != except and house.is_near(p):
			return true
	return false

# --- Suasana malam ----------------------------------------------------------

## Langit malam dari shader (bintang + bulan sabit), kabut ungu, cahaya bulan.
func _setup_environment() -> void:
	var sky_material := ShaderMaterial.new()
	sky_material.shader = NightSkyShader
	sky_material.set_shader_parameter("top_color", NIGHT_DEEP)
	sky_material.set_shader_parameter("horizon_color", PURPLE)
	sky_material.set_shader_parameter("ground_color", NIGHT_DEEP)
	var sky := Sky.new()
	sky.sky_material = sky_material

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.2
	env.fog_enabled = true
	env.fog_light_color = Color("3a2060")
	env.fog_density = 0.012
	# Kabut hanya untuk dunia. Tanpa ini kabut juga menutupi langit, sehingga
	# bulan sabit dan bintang dari night_sky.gdshader tidak terlihat.
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.15
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_sky_material = sky_material

	# Bulan lebih terang daripada di menu supaya pemain tetap bisa membangun.
	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-42.0, -130.0, 0.0)
	moon.light_color = LAVENDER
	moon.light_energy = 0.75
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 70.0
	add_child(moon)
	# Iterasi 5: cahaya ini dipakai DayNightCycle sebagai bulan sekaligus matahari.
	_moon = moon

func _setup_ground() -> void:
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(BORDER_OUTER * 2.5, BORDER_OUTER * 2.5)
	# Iterasi 7: warna rumput bervariasi dari noise di shader. Warna dasarnya
	# tetap diatur DayNightCycle mengikuti tema dan jam.
	var mat := ShaderMaterial.new()
	mat.shader = GroundShader
	mat.set_shader_parameter("base_color", GRASS)
	plane.material = mat
	ground.mesh = plane
	_ground_material = mat
	add_child(ground)

	# Lingkaran tipis penanda batas area bangun.
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = build_radius - 0.06
	torus.outer_radius = build_radius + 0.06
	torus.rings = 96
	torus.ring_segments = 4
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(LAVENDER, 0.35)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	torus.material = ring_mat
	ring.mesh = torus
	ring.scale = Vector3(1.0, 0.05, 1.0)
	ring.position.y = 0.01
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)

## Hutan di luar area bangun. Seed tetap supaya bentuknya selalu sama.
func _build_border_forest() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	# Iterasi 6: hutan pembatas memakai pohon dari tema (pohon gugur, pinus bersalju, ...).
	var trees: Array = ThemeManager.current.tree_files()
	if trees.is_empty():
		trees = PropPlacer.MODELS["tree"]
	var forest := Node3D.new()
	forest.name = "BorderForest"
	add_child(forest)
	for i in 140:
		var packed := load(PropPlacer.NATURE_DIR + trees[rng.randi() % trees.size()]) as PackedScene
		if packed == null:
			continue
		var tree := packed.instantiate() as Node3D
		var angle := rng.randf() * TAU
		var radius := BORDER_INNER + sqrt(rng.randf()) * (BORDER_OUTER - BORDER_INNER)
		tree.position = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		# Jalan setapak masuk ke hutan, jadi pohon di atas jalan dilewati.
		if footpath.is_near(tree.position, 1.3):
			tree.free()
			continue
		tree.rotation.y = rng.randf() * TAU
		tree.scale = Vector3.ONE * rng.randf_range(1.0, 1.8)
		forest.add_child(tree)
	WindSway.apply(forest, 1.4)

## Dunia baru tidak kosong: ada api unggun, tenda, dan dua lentera.
func _build_starter_camp() -> void:
	placer.place_record({"tool": "campfire", "file": "campfire_logs.glb", "pos": [1.5, 0.0, 0.5], "rot": 0.0, "scale": 1.0})
	placer.place_record({"tool": "tent", "file": "tent_detailedOpen.glb", "pos": [0.0, 0.0, -0.5], "rot": 0.26, "scale": 1.0})
	placer.place_record({"tool": "lantern", "file": "lantern", "pos": [-2.5, 0.0, 2.0], "rot": 0.0, "scale": 1.0})
	placer.place_record({"tool": "lantern", "file": "lantern", "pos": [4.0, 0.0, 2.5], "rot": 0.0, "scale": 1.0})

## Iterasi 10: kolam kecil berair (shaders/water.gdshader, scripts/world/pond.gd).
## Posisi di dalam area bangun Level 1 (14 m). Geser kalau menimpa jalan setapak.
func _build_pond() -> void:
	var pond := Pond.new()
	pond.name = "Pond"
	pond.radius = 2.0
	pond.position = Vector3(-7.0, 0.03, -6.0)
	add_child(pond)

# --- Alat -------------------------------------------------------------------

func select_tool(index: int) -> void:
	if index < 0 or index >= TOOLS.size():
		return
	if not allowed_tools.has(TOOLS[index]["id"]):
		hud.show_toast(TOOLS[index]["name"] + " terbuka di level berikutnya")
		return
	if _tool_id() == "wall" and index != _tool_index:
		_commit_wall()
	if index != _tool_index:
		soundscape.play("click")
	_tool_index = index
	placer.set_tool(_tool_id())
	placer.update_cursor(_cursor)
	_update_wall_marker()
	hud.set_selected_tool(index, TOOLS[index]["desc"])

func _tool_id() -> String:
	return TOOLS[_tool_index]["id"]

# --- Input ------------------------------------------------------------------

func _ground_point(screen_pos: Vector2) -> Variant:
	var cam: Camera3D = cam_rig.cam
	var from := cam.project_ray_origin(screen_pos)
	var dir := cam.project_ray_normal(screen_pos)
	var hit: Variant = Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
	if hit == null:
		return null
	var p: Vector3 = hit
	if Input.is_key_pressed(KEY_SHIFT):
		p = Vector3(snappedf(p.x, GRID_STEP), 0.0, snappedf(p.z, GRID_STEP))
	return p

func _inside_build_area(p: Vector3) -> bool:
	return Vector2(p.x, p.z).length() <= build_radius

func _unhandled_input(e: InputEvent) -> void:
	# Saat mode Pilih aktif, klik dan gerak mouse diurus ObjectPicker,
	# jadi pratinjau alat bangun tidak ikut bergerak atau menaruh objek.
	if picker and picker.active and (e is InputEventMouseMotion or e is InputEventMouseButton):
		return
	if e is InputEventMouseMotion:
		_cursor = _ground_point(e.position)
		placer.update_cursor(_cursor)
		_update_wall_marker()
	elif e is InputEventMouseButton and e.pressed:
		if e.button_index == MOUSE_BUTTON_LEFT:
			_on_left_click(_ground_point(e.position))
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			if _tool_id() == "wall":
				_commit_wall()
				_update_stats()
			else:
				placer.rotate_ghost(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		_on_key(e.keycode)

func _on_left_click(p: Variant) -> void:
	if p == null:
		return
	if not _inside_build_area(p):
		hud.show_toast("Di luar area bangun")
		return
	match _tool_id():
		"wall":
			walls.add_point(p)
			soundscape.play("stone")
			# Klik di titik awal menutup tembok, dan tembok tertutup langsung selesai.
			if walls.is_closed():
				_commit_wall()
		"erase":
			# Objek didahulukan; kalau tidak ada, coba hapus tembok terdekat.
			if placer.erase_at(p) or walls.erase_near(p, PropPlacer.ERASE_RADIUS):
				soundscape.play("erase")
			else:
				hud.show_toast("Tidak ada objek atau tembok di situ")
		_:
			if placer.place(p):
				soundscape.play(PLACE_SOUNDS.get(_tool_id(), "place"))
				if PLACE_EVENTS.has(_tool_id()):
					LevelManager.report(PLACE_EVENTS[_tool_id()])
				_report_yard_prop(_tool_id(), p)
	_update_stats()

func _on_key(keycode: Key) -> void:
	if keycode >= KEY_1 and keycode <= KEY_9:
		select_tool(keycode - KEY_1)
		return
	match keycode:
		KEY_R:
			placer.rotate_ghost(1)
		KEY_Z:
			_undo()
		KEY_F5:
			save_world()
		KEY_T:
			hud.show_toast("Kecepatan waktu: " + day_night.cycle_speed())
			_update_world_info()
		KEY_C:
			weather.cycle_kind()
			_update_world_info()

## Undo mengikuti alat yang aktif: tembok untuk alat Tembok, objek untuk lainnya.
func _undo() -> void:
	var done: bool = walls.undo() if _tool_id() == "wall" else placer.undo_last()
	if done:
		soundscape.play("erase", -6.0)
	else:
		hud.show_toast("Tidak ada yang bisa di-undo")
	_update_stats()

func _update_stats() -> void:
	hud.set_stats(placer.placed_count, walls.wall_count())
	if level == null:
		challenges.evaluate(placer.to_data(), walls.to_data())
	_refresh_challenges()

## Panel kiri: tujuan level (mode level) atau tantangan santai (Mode Bebas).
func _refresh_challenges() -> void:
	var items: Array = []
	if level:
		for objective in level.objectives:
			var count := LevelManager.count_of(objective)
			var text := objective.title
			if objective.target > 1:
				text += "  %d/%d" % [count, objective.target]
			items.append([text, count >= objective.target])
		hud.set_challenges(items, "Level %d: %s" % [LevelManager.level_index(level.id) + 1, level.title])
		return
	for item in Challenges.LIST:
		items.append([item["title"], challenges.is_done(item["id"])])
	hud.set_challenges(items)

## Tantangan santai hanya berlaku di Mode Bebas.
func _complete(id: String) -> void:
	if level == null and not challenges.is_done(id):
		challenges.mark(id)
		_refresh_challenges()

# --- Siang-malam dan domba --------------------------------------------------

func _on_lights_changed(on: bool) -> void:
	placer.set_lights(on)
	# Kunang-kunang hanya muncul saat malam.
	_fireflies.emitting = on
	_update_sheep()

func _on_new_day() -> void:
	hud.show_toast("Selamat pagi!")
	_complete("night")
	LevelManager.report("night_survived")
	_sheep_reported = false

## Saat malam, setiap domba menuju api unggun terdekat (kalau ada).
func _update_sheep() -> void:
	var fires: Array[Vector3] = []
	if day_night.is_night():
		fires = placer.positions_of("campfire")
	var gathered := 0
	for s in sheep:
		var nearest: Variant = null
		var best := INF
		for f in fires:
			var d := s.position.distance_to(f)
			if d < best:
				best = d
				nearest = f
		s.set_gather_point(nearest)
		if s.is_gathered():
			gathered += 1
	if gathered >= 3:
		_complete("sheep")
		if not _sheep_reported:
			_sheep_reported = true
			LevelManager.report("sheep_gathered")

# --- Pilih dan pindah objek (iterasi 9) ----------------------------------------

## ObjectPicker bekerja pada anak-anak PropPlacer (objek yang sudah ditaruh)
## dan memakai tembok untuk cek tabrakan saat objek dipindah.
func _setup_picker() -> void:
	picker = ObjectPicker.new()
	picker.name = "ObjectPicker"
	picker.walls_provider = walls
	add_child(picker)
	picker.objects_root = picker.get_path_to(placer)
	picker.mode_changed.connect(_on_pick_mode_changed)
	picker.object_moved.connect(_on_object_moved)

func _on_pick_mode_changed(active: bool) -> void:
	if active:
		if _tool_id() == "wall":
			_commit_wall()
		# Sembunyikan pratinjau supaya tidak ikut tersorot sebagai objek.
		placer.update_cursor(null)
		_wall_marker.visible = false
		hud.show_toast("Mode Pilih: klik objek, R putar, V keluar", 3.0)
	else:
		placer.update_cursor(_cursor)
		_update_wall_marker()
		hud.show_toast("Mode Bangun")

## Catatan objek ikut diperbarui supaya posisi dan rotasi baru ikut tersimpan.
func _on_object_moved(node: Node3D, _from: Vector3, to: Vector3) -> void:
	if node.has_meta("record"):
		var record: Dictionary = node.get_meta("record")
		record["pos"] = [to.x, to.y, to.z]
		record["rot"] = node.rotation.y
	soundscape.play("place")
	_update_stats()

## Penanda kecil di bawah kursor saat alat Tembok aktif.
func _update_wall_marker() -> void:
	_wall_marker.visible = _tool_id() == "wall" and _cursor != null
	if _wall_marker.visible:
		_wall_marker.position = (_cursor as Vector3) + Vector3(0.0, 0.02, 0.0)

func _make_marker() -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.18
	mesh.bottom_radius = 0.18
	mesh.height = 0.03
	mesh.radial_segments = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = UiTheme.PINK
	mat.emission_enabled = true
	mat.emission = UiTheme.PINK
	mat.emission_energy_multiplier = 1.5
	mesh.material = mat
	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return marker

# --- Simpan dan muat --------------------------------------------------------

func save_world() -> void:
	var data := {
		"walls": walls.to_data(),
		"props": placer.to_data(),
		"camera": {
			"pos": [cam_rig.position.x, cam_rig.position.y, cam_rig.position.z],
			"yaw": cam_rig.yaw,
			"pitch": cam_rig.pitch,
			"dist": cam_rig.dist,
		},
		"time": day_night.time_of_day,
		"time_speed": day_night.speed_index,
		"weather": weather.kind,
		"challenges": challenges.to_data(),
	}
	if GameState.save_world(data):
		hud.show_toast("Dunia tersimpan")
	else:
		hud.show_toast("Gagal menyimpan dunia")

func _load_world() -> bool:
	var data := GameState.load_world()
	if data.is_empty():
		return false
	walls.load_data(data.get("walls", []))
	placer.load_data(data.get("props", []))
	challenges.load_data(data.get("challenges", []))
	day_night.speed_index = clampi(int(data.get("time_speed", 0)), 0, DayNightCycle.SPEEDS.size() - 1)
	day_night.set_time(float(data.get("time", START_HOUR)))
	weather.set_kind(clampi(int(data.get("weather", 0)), 0, Weather.LABELS.size() - 1) as Weather.Kind)
	weather.snap_to_target()
	var cam: Dictionary = data.get("camera", {})
	if cam.has("pos"):
		cam_rig.position = Vector3(cam["pos"][0], cam["pos"][1], cam["pos"][2])
		cam_rig.yaw = cam.get("yaw", cam_rig.yaw)
		cam_rig.pitch = cam.get("pitch", cam_rig.pitch)
		cam_rig.dist = cam.get("dist", cam_rig.dist)
		cam_rig._apply()
	return true

func _on_menu_requested() -> void:
	save_world()
	GameState.back_to_menu()
