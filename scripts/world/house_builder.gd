class_name HouseBuilder
extends Node3D
## Rumah mungil (iterasi 8): isi dari satu tembok tertutup.
##
## WallBuilder yang membuat batu tembok (dengan lubang pintu dan jendela dari
## HouseLayout). Node ini menambahkan sisanya:
##   - atap prosedural (ArrayMesh lewat SurfaceTool) dengan warna dari tema,
##   - lantai kayu dari triangulasi poligon,
##   - kusen, kaca jendela, dan daun pintu (MultiMesh),
##   - lampu dalam rumah dan lampu teras (NightLight).
##
## Node ini anak dari node tembok, jadi kalau tembok di-undo atau dihapus,
## rumahnya ikut hilang. Rumah tidak disimpan di file simpanan: ia dibangun
## ulang dari titik-titik tembok setiap kali dunia dimuat.
##
## Konsep grafis yang bisa dijelaskan:
##   - mesh prosedural: segitiga atap dari sisi poligon ke satu puncak,
##   - material emission: kaca dan pintu menyala dari emission, bukan lampu,
##   - kerja sama dengan NightLight: kaca ikut memudar bersama lampu dalam.

## Dikirim sekali setiap kali jendela menyala penuh (misalnya tiap malam).
signal lit

const WALL_H := HouseLayout.WALL_H
## Atap menjorok keluar dari tembok (meter).
const EAVE := 0.14
## Tebal papan tepi atap (meter).
const FASCIA := 0.05
const ROOF_BASE := Color("b5503a")

const WINDOW_H := HouseLayout.ROW_H * (HouseLayout.WINDOW_ROW_TO - HouseLayout.WINDOW_ROW_FROM + 1)
const FRAME_W := 0.035
const FRAME_COLOR := Color("4a3220")
const GLASS_COLOR := Color("6f93a8")
const DOOR_COLOR := Color("6b4423")
const FLOOR_COLOR := Color("8a6a46")
const WARM := Color("ffb35a")

## Kilau kaca: redup siang, terang malam.
const GLASS_GLOW_DAY := 0.12
const GLASS_GLOW_NIGHT := 2.6
const DOOR_GLOW_DAY := 0.05
const DOOR_GLOW_NIGHT := 1.2
## Tingkat nyala lampu (0..1) yang dihitung sebagai "jendela menyala".
const LIT_LEVEL := 0.85
## Jarak ke halaman: objek sedekat ini dari tembok dianggap di halaman rumah.
const YARD_DISTANCE := 3.5

var points := PackedVector3Array()
var polygon := PackedVector2Array()
## Titik tengah lantai (y = 0).
var center := Vector3.ZERO
## Posisi pintu di dasar tembok dan arah keluarnya.
var door_position := Vector3.ZERO
var door_normal := Vector3.FORWARD
## true kalau bentuk rumah terlalu rumit untuk atap limas, jadi atapnya datar.
var roof_flat := false
var roof_mesh: MeshInstance3D

var _layout: Dictionary = {}
var _glass: StandardMaterial3D
var _door: StandardMaterial3D
var _light: NightLight
var _porch: NightLight
var _was_lit := false

## pts: titik-titik tembok tertutup (titik terakhir = titik awal).
func build(pts: PackedVector3Array) -> void:
	points = pts
	polygon = HouseLayout.polygon(pts)
	_layout = HouseLayout.layout(pts)
	var c := HouseLayout.interior_point(polygon)
	center = Vector3(c.x, 0.0, c.y)
	_find_door()
	_build_roof()
	_build_floor()
	_build_openings()
	_build_lights()
	snap_lights()

# --- Bentuk ------------------------------------------------------------------

func _find_door() -> void:
	var i: int = _layout["door_seg"]
	var a := points[i]
	var b := points[i + 1]
	var dir := (b - a).normalized()
	door_position = a + dir * float(_layout["door_t"])
	var perp := Vector3(dir.z, 0.0, -dir.x)
	if perp.dot(door_position - center) < 0.0:
		perp = -perp
	door_normal = perp

## Warna atap dari tema yang sedang aktif. ThemeManager dicari lewat tree, bukan
## lewat nama global, supaya skrip ini tetap bisa dimuat tanpa autoload (tes).
func _roof_color() -> Color:
	var tree := Engine.get_main_loop() as SceneTree
	var theme_manager := tree.root.get_node_or_null("ThemeManager") if tree else null
	if theme_manager != null and theme_manager.current != null:
		return theme_manager.current.roof_color
	return ROOF_BASE

## Poligon atap = poligon tembok yang digeser keluar sedikit (eave).
func _eave_polygon() -> PackedVector2Array:
	var grown := Geometry2D.offset_polygon(polygon, EAVE, Geometry2D.JOIN_MITER)
	var best := polygon
	var best_area := -1.0
	for poly in grown:
		var a := HouseLayout.area(poly)
		if a > best_area:
			best_area = a
			best = poly
	return best

func _build_roof() -> void:
	var eave := _eave_polygon()
	var apex_xz := Vector2(center.x, center.z)
	var radius := sqrt(HouseLayout.area(polygon) / PI)
	var rise := clampf(radius * 0.3, 0.3, 1.0)
	var y0 := WALL_H + 0.02
	roof_flat = not HouseLayout.fan_ok(eave, apex_xz)

	var base := _roof_color()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	if roof_flat:
		# Atap datar: poligon yang ditriangulasi, naik sedikit di tengah tidak perlu.
		var tris := Geometry2D.triangulate_polygon(eave)
		for i in range(0, tris.size(), 3):
			var a := _v3(eave[tris[i]], y0 + 0.04)
			var b := _v3(eave[tris[i + 1]], y0 + 0.04)
			var c := _v3(eave[tris[i + 2]], y0 + 0.04)
			_tri(st, a, b, c, Vector3.UP, _shade(base, i))
	else:
		var apex := Vector3(center.x, y0 + rise, center.z)
		for i in eave.size():
			var a := _v3(eave[i], y0)
			var b := _v3(eave[(i + 1) % eave.size()], y0)
			# Naik turun warna per sisi supaya atap tidak datar satu warna.
			_tri(st, a, b, apex, Vector3.UP, _shade(base, i))

	# Papan tepi: dinding tipis di sekeliling atap, lebih gelap.
	var fascia_color := base.darkened(0.35)
	for i in eave.size():
		var p := eave[i]
		var q := eave[(i + 1) % eave.size()]
		var mid := _v3((p + q) * 0.5, y0)
		var outward := Vector3(mid.x - center.x, 0.0, mid.z - center.z).normalized()
		var top_p := _v3(p, y0)
		var top_q := _v3(q, y0)
		var low_p := top_p - Vector3(0.0, FASCIA, 0.0)
		var low_q := top_q - Vector3(0.0, FASCIA, 0.0)
		_tri(st, top_p, top_q, low_q, outward, fascia_color)
		_tri(st, top_p, low_q, low_p, outward, fascia_color)

	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	# Dua sisi supaya bagian bawah atap terlihat dari dalam rumah.
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	st.set_material(mat)

	roof_mesh = MeshInstance3D.new()
	roof_mesh.name = "Roof"
	roof_mesh.mesh = st.commit()
	add_child(roof_mesh)

func _build_floor() -> void:
	var tris := Geometry2D.triangulate_polygon(polygon)
	if tris.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(0, tris.size(), 3):
		var a := _v3(polygon[tris[i]], 0.012)
		var b := _v3(polygon[tris[i + 1]], 0.012)
		var c := _v3(polygon[tris[i + 2]], 0.012)
		_tri(st, a, b, c, Vector3.UP, FLOOR_COLOR)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	st.set_material(mat)
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "Floor"
	floor_mesh.mesh = st.commit()
	floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mesh)

## Segitiga dengan winding yang benar. Godot menganggap sisi depan adalah
## sisi yang searah jarum jam, dan normalnya = (c - a) x (b - a). Kalau
## normal itu berlawanan dengan arah `want`, titik b dan c ditukar.
func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, want: Vector3, color: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.dot(want) < 0.0:
		var swap := b
		b = c
		c = swap
		n = -n
	st.set_color(color)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(color)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(color)
	st.set_normal(n)
	st.add_vertex(c)

func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)

## Variasi kecerahan yang tetap (tidak acak): sama setiap kali dibangun ulang.
func _shade(base: Color, index: int) -> Color:
	var wobble := fposmod(index * 0.381966, 1.0)
	return Color.from_hsv(base.h, base.s, clampf(base.v * (0.86 + 0.26 * wobble), 0.0, 1.0))

# --- Jendela dan pintu ---------------------------------------------------------

func _build_openings() -> void:
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = GLASS_COLOR
	_glass.roughness = 0.2
	_glass.emission_enabled = true
	_glass.emission = WARM
	_glass.emission_energy_multiplier = GLASS_GLOW_DAY

	_door = StandardMaterial3D.new()
	_door.albedo_color = DOOR_COLOR
	_door.roughness = 0.9
	_door.emission_enabled = true
	_door.emission = WARM
	_door.emission_energy_multiplier = DOOR_GLOW_DAY

	var frame_mat := StandardMaterial3D.new()
	frame_mat.albedo_color = FRAME_COLOR
	frame_mat.roughness = 0.95

	var frames: Array[Transform3D] = []
	var panes: Array[Transform3D] = []

	for w in _layout["windows"]:
		var seg: int = w["seg"]
		var a := points[seg]
		var dir := (points[seg + 1] - a).normalized()
		var basis := _basis_along(dir)
		var pos := a + dir * float(w["t"])
		var yc := HouseLayout.ROW_H * (HouseLayout.WINDOW_ROW_FROM + (HouseLayout.WINDOW_ROW_TO - HouseLayout.WINDOW_ROW_FROM + 1) * 0.5)
		var depth := HouseLayout.THICK + 0.03
		var ww := HouseLayout.WINDOW_W
		panes.append(_box(pos, basis, Vector3(0, yc, 0), Vector3(ww, WINDOW_H, 0.04)))
		# Bingkai: atas, ambang bawah (sedikit menonjol), kiri, kanan.
		frames.append(_box(pos, basis, Vector3(0, yc + WINDOW_H * 0.5 + FRAME_W * 0.5, 0), Vector3(ww + FRAME_W * 2.0, FRAME_W, depth)))
		frames.append(_box(pos, basis, Vector3(0, yc - WINDOW_H * 0.5 - FRAME_W * 0.5, 0), Vector3(ww + FRAME_W * 2.0 + 0.06, FRAME_W, depth + 0.06)))
		frames.append(_box(pos, basis, Vector3(-(ww * 0.5 + FRAME_W * 0.5), yc, 0), Vector3(FRAME_W, WINDOW_H, depth)))
		frames.append(_box(pos, basis, Vector3(ww * 0.5 + FRAME_W * 0.5, yc, 0), Vector3(FRAME_W, WINDOW_H, depth)))
		# Palang tengah membuat kaca terlihat berpetak.
		frames.append(_box(pos, basis, Vector3(0, yc, 0), Vector3(0.022, WINDOW_H, 0.06)))
		frames.append(_box(pos, basis, Vector3(0, yc, 0), Vector3(ww, 0.022, 0.06)))

	# Pintu: dua tiang, balok atas, anak tangga, dan daun pintu.
	var door_i: int = _layout["door_seg"]
	var door_dir := (points[door_i + 1] - points[door_i]).normalized()
	var door_basis := _basis_along(door_dir)
	var door_h := HouseLayout.ROW_H * HouseLayout.DOOR_ROWS
	var dw := HouseLayout.DOOR_W
	var depth_d := HouseLayout.THICK + 0.03
	frames.append(_box(door_position, door_basis, Vector3(-(dw * 0.5 + FRAME_W * 0.5), door_h * 0.5, 0), Vector3(FRAME_W, door_h, depth_d)))
	frames.append(_box(door_position, door_basis, Vector3(dw * 0.5 + FRAME_W * 0.5, door_h * 0.5, 0), Vector3(FRAME_W, door_h, depth_d)))
	frames.append(_box(door_position, door_basis, Vector3(0, door_h + FRAME_W * 0.5, 0), Vector3(dw + FRAME_W * 2.0, FRAME_W, depth_d)))
	# Anak tangga di sisi luar (sumbu z lokal = tegak lurus tembok).
	var outward_local := door_basis.inverse() * door_normal
	frames.append(_box(door_position, door_basis, outward_local * (HouseLayout.THICK * 0.5 + 0.12) + Vector3(0, 0.015, 0), Vector3(dw + 0.2, 0.03, 0.26)))

	var panes_mm := _multimesh(panes, _glass)
	panes_mm.name = "Panes"
	add_child(panes_mm)
	var frames_mm := _multimesh(frames, frame_mat)
	frames_mm.name = "Frames"
	add_child(frames_mm)

	var leaf := MeshInstance3D.new()
	leaf.name = "DoorLeaf"
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(dw, door_h, 0.04)
	leaf_mesh.material = _door
	leaf.mesh = leaf_mesh
	leaf.transform = Transform3D(door_basis, door_position + Vector3(0, door_h * 0.5, 0))
	add_child(leaf)

## Sumbu x lokal sejajar tembok (arah dir), sama dengan batu di WallBuilder.
func _basis_along(dir: Vector3) -> Basis:
	return Basis(Vector3.UP, atan2(-dir.z, dir.x))

func _box(origin: Vector3, basis: Basis, local: Vector3, size: Vector3) -> Transform3D:
	return Transform3D(basis * Basis.from_scale(size), origin + basis * local)

func _multimesh(xforms: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var box := BoxMesh.new()
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = box
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = mm
	return instance

# --- Cahaya ----------------------------------------------------------------------

func _build_lights() -> void:
	var radius := sqrt(HouseLayout.area(polygon) / PI)
	_light = NightLight.new()
	_light.name = "InteriorLight"
	_light.warm_color = WARM
	_light.max_energy = 1.8
	_light.omni_range = clampf(radius * 2.2, 2.5, 7.0)
	_light.omni_attenuation = 1.3
	_light.position = center + Vector3(0.0, 0.4, 0.0)
	add_child(_light)

	# Lampu kecil di depan pintu supaya pintu dan jalan masuk ikut terang.
	_porch = NightLight.new()
	_porch.name = "PorchLight"
	_porch.warm_color = WARM
	_porch.max_energy = 0.9
	_porch.omni_range = 2.2
	_porch.omni_attenuation = 1.4
	_porch.position = door_position + door_normal * 0.5 + Vector3(0.0, 0.45, 0.0)
	add_child(_porch)

func _process(_delta: float) -> void:
	if _light == null:
		return
	var level := _light.level()
	_apply_glow(level)
	if level >= LIT_LEVEL and not _was_lit:
		_was_lit = true
		lit.emit()
	elif level < 0.3:
		_was_lit = false

func _apply_glow(level: float) -> void:
	if _glass == null:
		return
	_glass.emission_energy_multiplier = lerpf(GLASS_GLOW_DAY, GLASS_GLOW_NIGHT, level)
	_door.emission_energy_multiplier = lerpf(DOOR_GLOW_DAY, DOOR_GLOW_NIGHT, level)

## Lompat langsung ke tingkat nyala yang benar tanpa memudar (dunia baru dimuat).
func snap_lights() -> void:
	if _light == null:
		return
	_light.snap()
	_porch.snap()
	_apply_glow(_light.level())

## Tingkat nyala jendela sekarang: 0 = padam, 1 = menyala penuh.
func glow_level() -> float:
	return _light.level() if _light else 0.0

func glass_material() -> StandardMaterial3D:
	return _glass

# --- Pertanyaan geometri -----------------------------------------------------------

## True kalau titik p ada di dalam rumah atau di halamannya (dekat tembok).
func is_near(p: Vector3, distance: float = YARD_DISTANCE) -> bool:
	var target := Vector2(p.x, p.z)
	if Geometry2D.is_point_in_polygon(target, polygon):
		return true
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		if target.distance_to(Geometry2D.get_closest_point_to_segment(target, a, b)) <= distance:
			return true
	return false

func is_inside(p: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), polygon)
