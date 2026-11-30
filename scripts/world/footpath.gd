class_name Footpath
extends Node3D
## Jalan setapak dari tile Kenney (iterasi 7).
##
## Jalan ditulis sebagai daftar titik belok di grid 1 m (WAYPOINTS). Dari
## situ dihitung semua sel yang dilewati, lalu tiap sel diberi tile:
##   - ground_pathStraight: tanah memanjang di sumbu Z (utara-selatan)
##   - ground_pathBend:     belokan yang menyambung sisi +X dan +Z
## Rotasi tile dicari dengan memutar arah sambungan bawaan tile 90° demi
## 90° sampai cocok dengan arah ke sel sebelum dan sesudahnya.
##
## Tile Kenney punya alas rumput berwarna toska yang tidak cocok dengan tanah
## bernoise dan tema lain. Permukaan rumput itu dibuang dari mesh, jadi yang
## tersisa hanya tanah jalan; rumput di sekitarnya berasal dari bidang tanah.

const STRAIGHT_FILE := "ground_pathStraight.glb"
const BEND_FILE := "ground_pathBend.glb"
## Arah sambungan bawaan tile sebelum diputar.
const STRAIGHT_LINKS: Array[Vector3] = [Vector3(0, 0, 1), Vector3(0, 0, -1)]
const BEND_LINKS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(0, 0, 1)]
## Lantai jalan Kenney ada 10 cm di bawah titik nol tile (mesh digeser
## 5 cm, lalu jalannya cekung 5 cm). Tile dipipihkan jadi 20% (lantai -2 cm,
## tepi -1 cm) lalu diangkat 2,4 cm, jadi lantai jalan 4 mm di atas bidang
## tanah dan tidak tertutup olehnya.
const FLATTEN := 0.2
const LIFT := 0.024

## Jalan dari dekat api unggun, berkelok ke tenggara, sampai masuk hutan.
## Panjang tiap ruas sengaja dibuat tidak sama supaya tidak seperti tangga.
const WAYPOINTS: Array[Vector2i] = [
	Vector2i(2, 2), Vector2i(2, 5), Vector2i(4, 5), Vector2i(4, 10),
	Vector2i(9, 10), Vector2i(9, 12), Vector2i(12, 12), Vector2i(12, 18),
	Vector2i(15, 18), Vector2i(15, 21), Vector2i(20, 21), Vector2i(20, 28),
]

var cells: Array[Vector2i] = []

var _meshes: Dictionary = {}

func build() -> void:
	cells = trace(WAYPOINTS)
	var straight := load(PropPlacer.NATURE_DIR + STRAIGHT_FILE) as PackedScene
	var bend := load(PropPlacer.NATURE_DIR + BEND_FILE) as PackedScene
	if straight == null or bend == null:
		push_warning("Tile jalan Kenney tidak ditemukan")
		return
	for i in cells.size():
		# Ujung jalan dianggap lurus, seolah jalannya berlanjut.
		var here := cells[i]
		var prev := cells[i - 1] if i > 0 else here - (cells[i + 1] - here)
		var next := cells[i + 1] if i < cells.size() - 1 else here + (here - cells[i - 1])
		var a := _dir(here, prev)
		var b := _dir(here, next)
		var is_straight := a == -b
		var tile := (straight if is_straight else bend).instantiate() as Node3D
		tile.rotation.y = _fit_rotation(STRAIGHT_LINKS if is_straight else BEND_LINKS, a, b)
		tile.position = Vector3(here.x, LIFT, here.y)
		tile.scale = Vector3(1.0, FLATTEN, 1.0)
		_strip_grass(tile)
		add_child(tile)

## Semua sel grid dari titik belok ke titik belok berikutnya (garis lurus
## sejajar sumbu X atau Z).
static func trace(points: Array[Vector2i]) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for i in points.size() - 1:
		var from := points[i]
		var to := points[i + 1]
		var step := Vector2i(signi(to.x - from.x), signi(to.y - from.y))
		var cell := from
		while cell != to:
			result.append(cell)
			cell += step
	result.append(points[points.size() - 1])
	return result

## true kalau titik p (dunia) berada dalam jarak tertentu dari jalan.
func is_near(p: Vector3, distance: float) -> bool:
	for cell in cells:
		if Vector2(p.x - cell.x, p.z - cell.y).length() < distance:
			return true
	return false

func _dir(from: Vector2i, to: Vector2i) -> Vector3:
	return Vector3(to.x - from.x, 0, to.y - from.y)

## Cari rotasi kelipatan 90° yang membuat sambungan tile = {a, b}.
func _fit_rotation(links: Array[Vector3], a: Vector3, b: Vector3) -> float:
	for k in 4:
		var angle := k * PI / 2.0
		var l0 := links[0].rotated(Vector3.UP, angle).round()
		var l1 := links[1].rotated(Vector3.UP, angle).round()
		if (l0 == a and l1 == b) or (l0 == b and l1 == a):
			return angle
	return 0.0

## Ganti mesh tile dengan salinan tanpa permukaan bermaterial "grass".
## Salinannya disimpan, jadi semua tile sejenis memakai mesh yang sama.
func _strip_grass(node: Node) -> void:
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := child as MeshInstance3D
		var source := mesh_instance.mesh
		if not _meshes.has(source):
			var stripped := ArrayMesh.new()
			for s in source.get_surface_count():
				var mat := source.surface_get_material(s)
				if mat and mat.resource_name.to_lower().contains("grass"):
					continue
				stripped.add_surface_from_arrays(source.surface_get_primitive_type(s), source.surface_get_arrays(s))
				stripped.surface_set_material(stripped.get_surface_count() - 1, mat)
			_meshes[source] = stripped
		mesh_instance.mesh = _meshes[source]
