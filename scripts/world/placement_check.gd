class_name PlacementCheck
extends RefCounted
## Iterasi 9: pengecekan tabrakan sederhana di bidang tanah (sumbu XZ).
## Dipakai untuk pratinjau merah (alat bangun) dan untuk memindahkan objek.
## PropPlacer dan ObjectPicker sama-sama memakai file ini, jadi aturannya sama.

const DEFAULT_RADIUS := 0.6
## Tambahan jarak dari tembok (meter) karena tembok punya ketebalan.
const WALL_MARGIN := 0.15
const BAD_COLOR := Color(1.0, 0.25, 0.25, 0.55)
const GOOD_COLOR := Color(1.0, 1.0, 1.0, 0.45)

## Radius tiap jenis objek (meter). Objek kecil seperti bunga boleh rapat,
## tenda butuh ruang lebih besar.
const TOOL_RADIUS := {
	"tree": 0.45,
	"rock": 0.4,
	"plant": 0.25,
	"fence": 0.3,
	"tent": 0.8,
	"campfire": 0.5,
	"lantern": 0.2,
}

static var _bad_material: StandardMaterial3D
static var _good_material: StandardMaterial3D


## Radius untuk satu jenis alat. Alat tanpa ukuran khusus memakai DEFAULT_RADIUS.
static func tool_radius(tool_id: String) -> float:
	return float(TOOL_RADIUS.get(tool_id, DEFAULT_RADIUS))


## Radius objek. Urutannya: meta "radius" (kalau diisi manual), lalu radius
## menurut alat dari catatan objek, lalu DEFAULT_RADIUS.
static func object_radius(node: Node3D) -> float:
	if node.has_meta("radius"):
		return float(node.get_meta("radius"))
	if node.has_meta("record"):
		var record: Dictionary = node.get_meta("record")
		return tool_radius(str(record.get("tool", "")))
	return DEFAULT_RADIUS


## Objek yang tidak terlihat (misalnya penanda hapus) tidak dianggap menghalangi.
static func overlaps_objects(pos: Vector3, radius: float, objects_root: Node, ignore: Node = null) -> bool:
	var a := Vector2(pos.x, pos.z)
	for child in objects_root.get_children():
		if child == ignore or not (child is Node3D):
			continue
		var other := child as Node3D
		if not other.visible:
			continue
		var b := Vector2(other.global_position.x, other.global_position.z)
		if a.distance_to(b) < radius + object_radius(other):
			return true
	return false


## segments: Array berisi pasangan [Vector3 awal, Vector3 akhir] untuk tiap potong tembok.
static func overlaps_walls(pos: Vector3, radius: float, segments: Array) -> bool:
	for seg in segments:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var flat := Vector3(pos.x, a.y, pos.z)
		var closest := Geometry3D.get_closest_point_to_segment(flat, a, b)
		if Vector2(pos.x - closest.x, pos.z - closest.z).length() < radius + WALL_MARGIN:
			return true
	return false


## Mewarnai pratinjau (ghost) dengan material_override: merah kalau bertabrakan,
## putih transparan kalau aman. (PropPlacer memakai material_overlay supaya
## warna asli model tetap terlihat, jadi fungsi ini cadangan.)
static func tint(ghost: Node3D, blocked: bool) -> void:
	if _bad_material == null:
		_bad_material = _make_material(BAD_COLOR)
		_good_material = _make_material(GOOD_COLOR)
	var mat := _bad_material if blocked else _good_material
	for m in ghost.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = mat


static func _make_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	return mat
