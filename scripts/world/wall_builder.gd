extends Node3D
class_name WallBuilder
# Tembok prosedural: tiap segmen disusun dari batu acak (MultiMesh).
# Segmen yang cukup panjang otomatis dapat lubang pintu di tengah.
# Batu di baris atas sebagian berwarna hijau (efek ivy).
# Iterasi 4: tembok yang sudah selesai dicatat supaya bisa disimpan dan di-undo.
# Iterasi 7: ukuran disamakan dengan model Kenney. Patokannya tenda Kenney
# (tinggi 0,56 m). Tembok 0,78 m dengan pintu 0,65 m: pintu sedikit lebih
# tinggi dari tenda, dan tembok tidak lagi terlihat raksasa.
# Iterasi 8: tembok yang tertutup (titik terakhir kembali ke titik awal)
# otomatis menjadi rumah. Tembok mendapat lubang pintu dan jendela dari
# HouseLayout, lalu HouseBuilder menambahkan atap, kaca, dan lampu.
# Iterasi 9: get_wall_segments() dan distance_to_walls() untuk pratinjau
# tabrakan (PropPlacer) dan domba yang tidak menembus tembok.

## Dikirim sekali saat tembok tertutup selesai dan jadi rumah (bukan saat
## dunia dimuat dari simpanan, supaya tujuan level tidak terhitung dua kali).
signal house_built(house: HouseBuilder)
## Dikirim saat jendela salah satu rumah menyala penuh.
signal house_lit(house: HouseBuilder)

# Ukuran batu ada di HouseLayout supaya WallBuilder dan HouseBuilder sepakat.
const ROW_H := HouseLayout.ROW_H
const ROWS := HouseLayout.ROWS
const THICK := HouseLayout.THICK
const DOOR_W := HouseLayout.DOOR_W
const DOOR_ROWS := HouseLayout.DOOR_ROWS
## Lebar batu acak (meter).
const STONE_MIN := 0.18
const STONE_MAX := 0.3

var points: Array[Vector3] = []
var _mmi: MultiMeshInstance3D
var _rng := RandomNumberGenerator.new()
# Tembok yang sudah selesai: titik-titiknya (untuk disimpan) dan node-nya (untuk dihapus).
var _finished: Array[PackedVector3Array] = []
var _finished_nodes: Array[Node] = []
# Rumah milik tiap tembok selesai (null kalau tembok itu bukan rumah).
# Sejajar dengan _finished dan _finished_nodes.
var _finished_houses: Array = []
## Rumah dari commit() terakhir, null kalau tembok yang baru selesai bukan rumah.
var last_house: HouseBuilder = null
var _loading := false

func _ready() -> void:
	# Iterasi 9: domba mencari tembok lewat grup ini.
	add_to_group("wall_builder")

func add_point(p: Vector3) -> void:
	# Klik dekat titik awal menutup tembok: titik itu menempel ke titik awal.
	if points.size() >= 3 and _near_start(p):
		p = points[0]
	points.append(p)
	_rebuild()

## True kalau tembok yang sedang dibuat sudah tertutup (siap jadi rumah).
func is_closed() -> bool:
	return HouseLayout.is_closed(PackedVector3Array(points))

func _near_start(p: Vector3) -> bool:
	if points.is_empty():
		return false
	return Vector2(p.x, p.z).distance_to(Vector2(points[0].x, points[0].z)) <= HouseLayout.CLOSE_SNAP

## Hapus titik terakhir. Kalau tembok yang sedang dibuat sudah kosong,
## tembok terakhir yang sudah selesai ikut dihapus.
func undo() -> bool:
	if points.size() > 0:
		points.pop_back()
		_rebuild()
		return true
	if _finished.size() > 0:
		_finished.pop_back()
		var node: Node = _finished_nodes.pop_back()
		_finished_houses.pop_back()
		if node:
			node.queue_free()  # rumah adalah anak node ini, jadi ikut hilang
		return true
	return false

func commit() -> void:
	# Selesaikan tembok saat ini, mulai tembok baru.
	last_house = null
	# Ujung yang hampir menyentuh titik awal ditutup rapat (juga untuk simpanan lama).
	if points.size() >= 4 and not is_closed() and _near_start(points[points.size() - 1]):
		points[points.size() - 1] = points[0]
		_rebuild()
	if points.size() >= 2 and _mmi:
		var house: HouseBuilder = null
		var pts := PackedVector3Array(points)
		if HouseLayout.is_valid(pts):
			house = HouseBuilder.new()
			house.name = "House"
			_mmi.add_child(house)  # harus masuk tree dulu supaya NightLight menemukan siklus
			house.build(pts)
			house.lit.connect(func() -> void: house_lit.emit(house))
		_finished.append(PackedVector3Array(points))
		_finished_nodes.append(_mmi)
		_finished_houses.append(house)
		last_house = house
		if house != null and not _loading:
			house_built.emit(house)
	points.clear()
	_mmi = null

## Hapus satu tembok utuh yang salah satu sisinya paling dekat ke titik klik.
## Mengembalikan false kalau tidak ada tembok dalam jarak radius.
func erase_near(p: Vector3, radius: float) -> bool:
	commit()
	var target := Vector2(p.x, p.z)
	var best := -1
	var best_dist := radius
	for i in _finished.size():
		var wall := _finished[i]
		for j in wall.size() - 1:
			var a := Vector2(wall[j].x, wall[j].z)
			var b := Vector2(wall[j + 1].x, wall[j + 1].z)
			var d := target.distance_to(Geometry2D.get_closest_point_to_segment(target, a, b))
			if d < best_dist:
				best_dist = d
				best = i
	if best < 0:
		return false
	_finished.remove_at(best)
	var node: Node = _finished_nodes[best]
	_finished_nodes.remove_at(best)
	_finished_houses.remove_at(best)
	if node:
		node.queue_free()
	return true

func wall_count() -> int:
	return _finished.size() + (1 if points.size() >= 2 else 0)

## Iterasi 9: semua sisi tembok (selesai + yang sedang dibuat) sebagai
## pasangan [Vector3 awal, Vector3 akhir]. Formatnya sama dengan yang diminta
## PlacementCheck.overlaps_walls(). Dipakai domba dan pratinjau tabrakan.
func get_wall_segments() -> Array:
	var result: Array = []
	var all_walls: Array = _finished.duplicate()
	if points.size() >= 2:
		all_walls.append(PackedVector3Array(points))
	for wall in all_walls:
		for i in wall.size() - 1:
			result.append([wall[i], wall[i + 1]])
	return result

## Iterasi 9: jarak (meter, bidang XZ) dari titik p ke sisi tembok terdekat.
## 9999 kalau belum ada tembok.
func distance_to_walls(p: Vector3) -> float:
	var target := Vector2(p.x, p.z)
	var best := 9999.0
	for seg in get_wall_segments():
		var a := Vector2(seg[0].x, seg[0].z)
		var b := Vector2(seg[1].x, seg[1].z)
		best = minf(best, target.distance_to(Geometry2D.get_closest_point_to_segment(target, a, b)))
	return best

## Semua rumah yang sudah jadi.
func houses() -> Array[HouseBuilder]:
	var result: Array[HouseBuilder] = []
	for house in _finished_houses:
		if house != null and is_instance_valid(house):
			result.append(house)
	return result

func house_count() -> int:
	return houses().size()

## Semua lampu rumah langsung ke tingkat nyala yang benar (tanpa memudar).
func snap_lights() -> void:
	for house in houses():
		house.snap_lights()

## Data tembok untuk disimpan: daftar tembok, tiap tembok daftar titik [x, y, z].
func to_data() -> Array:
	var result: Array = []
	var all_walls := _finished.duplicate()
	if points.size() >= 2:
		all_walls.append(PackedVector3Array(points))
	for wall in all_walls:
		var pts: Array = []
		for p in wall:
			pts.append([snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)])
		result.append(pts)
	return result

func load_data(data: Array) -> void:
	_loading = true
	for wall in data:
		if not wall is Array:
			continue
		points.clear()
		for p in wall:
			if p is Array and p.size() == 3:
				points.append(Vector3(p[0], p[1], p[2]))
		_rebuild()
		commit()
	_loading = false

func _rebuild() -> void:
	if _mmi:
		_mmi.queue_free()
		_mmi = null
	if points.size() < 2:
		return
	_rng.seed = 12345  # seed tetap supaya batu tidak "berubah" tiap rebuild
	var xforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	# Tembok tertutup yang sah dapat satu pintu dan jendela; tembok lain
	# memakai aturan lama (pintu di tengah sisi yang panjang).
	var pts := PackedVector3Array(points)
	var house_layout: Dictionary = HouseLayout.layout(pts) if HouseLayout.is_valid(pts) else {}
	for i in points.size() - 1:
		var gaps := HouseLayout.gaps_for(i, HouseLayout.side_length(pts, i), house_layout)
		_wall_segment(points[i], points[i + 1], xforms, colors, gaps)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	var box := BoxMesh.new()
	box.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = box
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	_mmi = MultiMeshInstance3D.new()
	# Salinan posisi batu untuk tes (MultiMesh tidak bisa dibaca di mode headless).
	_mmi.set_meta("stones", xforms)
	_mmi.multimesh = mm
	add_child(_mmi)

func _wall_segment(a: Vector3, b: Vector3, xf: Array[Transform3D], col: Array[Color], gaps: Array) -> void:
	var dir := b - a
	var seg_len := dir.length()
	if seg_len < 0.1:
		return
	dir /= seg_len
	var angle := atan2(-dir.z, dir.x)
	for row in ROWS:
		var t := _rng.randf_range(0.0, 0.08) if row % 2 == 0 else _rng.randf_range(0.1, 0.2)
		while t < seg_len:
			var w := _rng.randf_range(STONE_MIN, STONE_MAX)
			w = minf(w, seg_len - t)
			# Lubang (pintu, jendela): batu dipotong tepat di tepi lubang, dan
			# batu yang jatuh di dalam lubang dilompati.
			var inside_gap := false
			for g in gaps:
				if row < int(g["r0"]) or row > int(g["r1"]):
					continue
				if t + w <= float(g["a"]) or t >= float(g["b"]):
					continue
				if t < float(g["a"]):
					w = float(g["a"]) - t
				else:
					t = float(g["b"])
					inside_gap = true
				break
			if inside_gap:
				continue
			if w < 0.04:
				t += w + 0.01
				continue
			var c := t + w * 0.5
			t += w + 0.01
			var size := Vector3(w, ROW_H * _rng.randf_range(0.9, 1.0), THICK * _rng.randf_range(0.85, 1.0))
			var bs := Basis(Vector3.UP, angle + _rng.randf_range(-0.05, 0.05)) * Basis.from_scale(size)
			var pos := a + dir * c + Vector3(0, ROW_H * (row + 0.5), 0)
			xf.append(Transform3D(bs, pos))
			if row >= ROWS - 2 and _rng.randf() < 0.4:
				col.append(Color(0.35, 0.5, 0.25))  # ivy
			else:
				col.append(Color.from_hsv(0.08, 0.1, _rng.randf_range(0.55, 0.75)))
