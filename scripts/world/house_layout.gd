class_name HouseLayout
extends RefCounted
## Aturan geometri rumah mungil (iterasi 8). Hanya fungsi statis, tidak punya
## node, jadi gampang dites dan dipakai bersama oleh dua skrip:
##   - WallBuilder memakainya untuk melubangi tembok (pintu dan jendela),
##   - HouseBuilder memakainya untuk menaruh kaca, kusen, dan atap.
## Karena keduanya membaca rencana yang sama, lubang di tembok selalu pas
## dengan kaca dan kusennya.
##
## Satu tembok dianggap RUMAH kalau:
##   1. tertutup: titik terakhir sama dengan titik awal,
##   2. bentuknya sah: sisinya tidak saling silang, luasnya cukup,
##   3. punya satu sisi yang cukup panjang untuk pintu.

## Ukuran batu tembok. WallBuilder memakai angka yang sama, jadi kalau
## patokan skala berubah, ubah di sini saja.
const ROW_H := 0.13
const ROWS := 6
const THICK := 0.2
const WALL_H := ROW_H * ROWS

const DOOR_W := 0.5
const DOOR_ROWS := 5
## Tembok terbuka: sisi lebih panjang dari ini otomatis dapat pintu.
const DOOR_MIN_LENGTH := 4.0

const WINDOW_W := 0.34
## Jendela mengisi baris batu ke-2 dan ke-3 (hitungan dari 0 di dasar).
const WINDOW_ROW_FROM := 2
const WINDOW_ROW_TO := 3
## Jarak antar jendela di satu sisi tembok (meter).
const WINDOW_SPACING := 1.4
const MAX_WINDOWS_PER_SIDE := 4

## Klik atau ujung tembok sedekat ini dari titik awal dianggap menutup tembok.
## Sama dengan Challenges.CLOSE_DISTANCE supaya tantangan "kelilingi tenda"
## dan rumah memakai aturan "tertutup" yang sama.
const CLOSE_SNAP := 2.0
## Luas minimum lantai (m2) dan sisi terpanjang minimum (m) agar jadi rumah.
const MIN_AREA := 3.0
const MIN_SIDE := 1.2

## Tembok tertutup: minimal 3 sudut (4 titik) dan titik akhir = titik awal.
static func is_closed(pts: PackedVector3Array) -> bool:
	if pts.size() < 4:
		return false
	return Vector2(pts[0].x, pts[0].z).distance_to(Vector2(pts[pts.size() - 1].x, pts[pts.size() - 1].z)) < 0.01

## Titik sudut tanpa titik penutup (titik terakhir yang sama dengan titik awal).
static func polygon(pts: PackedVector3Array) -> PackedVector2Array:
	var poly := PackedVector2Array()
	var count := pts.size() - 1 if is_closed(pts) else pts.size()
	for i in count:
		poly.append(Vector2(pts[i].x, pts[i].z))
	return poly

## Rumah sah: tertutup, tidak menyilang, cukup luas, dan ada sisi untuk pintu.
static func is_valid(pts: PackedVector3Array) -> bool:
	if not is_closed(pts):
		return false
	var poly := polygon(pts)
	if area(poly) < MIN_AREA:
		return false
	# triangulate_polygon mengembalikan array kosong untuk poligon yang menyilang.
	if Geometry2D.triangulate_polygon(poly).is_empty():
		return false
	return longest_side(pts) >= MIN_SIDE

static func area(poly: PackedVector2Array) -> float:
	return absf(signed_area(poly))

static func signed_area(poly: PackedVector2Array) -> float:
	var total := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		total += p.x * q.y - q.x * p.y
	return total * 0.5

static func longest_side(pts: PackedVector3Array) -> float:
	var best := 0.0
	for i in pts.size() - 1:
		best = maxf(best, side_length(pts, i))
	return best

static func side_length(pts: PackedVector3Array, i: int) -> float:
	return Vector2(pts[i].x, pts[i].z).distance_to(Vector2(pts[i + 1].x, pts[i + 1].z))

## Pusat massa poligon (rumus centroid dari luas bertanda).
static func centroid(poly: PackedVector2Array) -> Vector2:
	var a := signed_area(poly)
	if absf(a) < 0.0001:
		return poly[0]
	var cx := 0.0
	var cy := 0.0
	for i in poly.size():
		var p := poly[i]
		var q := poly[(i + 1) % poly.size()]
		var cross := p.x * q.y - q.x * p.y
		cx += (p.x + q.x) * cross
		cy += (p.y + q.y) * cross
	return Vector2(cx, cy) / (6.0 * a)

## Titik yang pasti ada di dalam poligon. Poligon cekung bisa punya centroid di
## luar badannya, jadi kalau begitu dipakai pusat segitiga terbesar hasil
## triangulasi.
static func interior_point(poly: PackedVector2Array) -> Vector2:
	var c := centroid(poly)
	if Geometry2D.is_point_in_polygon(c, poly):
		return c
	var tris := Geometry2D.triangulate_polygon(poly)
	var best := c
	var best_area := -1.0
	for i in range(0, tris.size(), 3):
		var tri := PackedVector2Array([poly[tris[i]], poly[tris[i + 1]], poly[tris[i + 2]]])
		var a := area(tri)
		if a > best_area:
			best_area = a
			best = (tri[0] + tri[1] + tri[2]) / 3.0
	return best

## True kalau semua sisi poligon terlihat dari titik apex dengan arah putar
## yang sama. Artinya atap limas dengan puncak di apex tidak saling tumpang.
static func fan_ok(poly: PackedVector2Array, apex: Vector2) -> bool:
	if poly.size() < 3:
		return false
	var sign_ref := signf(signed_area(poly))
	for i in poly.size():
		var a := poly[i] - apex
		var b := poly[(i + 1) % poly.size()] - apex
		if signf(a.cross(b)) != sign_ref:
			return false
	return true

## Rencana pintu dan jendela satu rumah.
## door_seg: indeks sisi berpintu (sisi terpanjang), door_t: jarak pintu dari
## awal sisi itu, windows: daftar {"seg": indeks sisi, "t": jarak dari awal sisi}.
static func layout(pts: PackedVector3Array) -> Dictionary:
	var door_seg := 0
	var best := 0.0
	for i in pts.size() - 1:
		var length := side_length(pts, i)
		if length > best + 0.001:
			best = length
			door_seg = i
	var windows: Array = []
	for i in pts.size() - 1:
		var length := side_length(pts, i)
		var count := clampi(int(floor(length / WINDOW_SPACING)), 0, MAX_WINDOWS_PER_SIDE)
		for k in count:
			var t := (k + 0.5) * length / count
			# Jendela yang menabrak pintu dibuang.
			if i == door_seg and absf(t - best * 0.5) < DOOR_W * 0.5 + WINDOW_W * 0.5 + 0.12:
				continue
			windows.append({"seg": i, "t": t})
	return {"door_seg": door_seg, "door_t": best * 0.5, "windows": windows}

## Daftar lubang di satu sisi tembok, dalam jarak dari awal sisi:
## {"a": awal, "b": akhir, "r0": baris bawah, "r1": baris atas}.
## house_layout = hasil layout() untuk rumah, atau {} untuk tembok biasa.
static func gaps_for(seg: int, seg_len: float, house_layout: Dictionary) -> Array:
	var gaps: Array = []
	if house_layout.is_empty():
		if seg_len > DOOR_MIN_LENGTH:
			gaps.append(_door_gap(seg_len * 0.5))
		return gaps
	if int(house_layout["door_seg"]) == seg:
		gaps.append(_door_gap(float(house_layout["door_t"])))
	for w in house_layout["windows"]:
		if int(w["seg"]) == seg:
			var t: float = w["t"]
			gaps.append({"a": t - WINDOW_W * 0.5, "b": t + WINDOW_W * 0.5,
				"r0": WINDOW_ROW_FROM, "r1": WINDOW_ROW_TO})
	return gaps

static func _door_gap(t: float) -> Dictionary:
	return {"a": t - DOOR_W * 0.5, "b": t + DOOR_W * 0.5, "r0": 0, "r1": DOOR_ROWS - 1}
