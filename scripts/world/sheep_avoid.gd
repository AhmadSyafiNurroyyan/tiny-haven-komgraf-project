class_name SheepAvoid
extends RefCounted
## Iterasi 9: domba tidak boleh menembus tembok.
## segments: Array berisi [Vector3 awal, Vector3 akhir] (lihat get_wall_segments()).


## Dorong posisi keluar dari tembok kalau sudah terlalu dekat. Panggil setelah domba bergerak.
static func push_out(pos: Vector3, segments: Array, radius: float, margin := 0.05) -> Vector3:
	var result := pos
	for seg in segments:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var flat := Vector3(result.x, a.y, result.z)
		var closest := Geometry3D.get_closest_point_to_segment(flat, a, b)
		var offset := Vector3(result.x - closest.x, 0.0, result.z - closest.z)
		var d := offset.length()
		if d < radius:
			var dir := offset / d if d > 0.0001 else Vector3.RIGHT
			result += dir * (radius - d + margin)
	return result


## Belokkan arah jalan kalau titik di depan domba menabrak tembok (jalan menyusuri tembok).
static func avoid(pos: Vector3, heading: Vector3, segments: Array, radius: float, look_ahead := 0.8) -> Vector3:
	var probe := pos + heading.normalized() * look_ahead
	for seg in segments:
		var a: Vector3 = seg[0]
		var b: Vector3 = seg[1]
		var flat := Vector3(probe.x, a.y, probe.z)
		var closest := Geometry3D.get_closest_point_to_segment(flat, a, b)
		var offset := Vector3(probe.x - closest.x, 0.0, probe.z - closest.z)
		if offset.length() < radius:
			var normal := offset.normalized() if offset.length() > 0.0001 else -heading.normalized()
			var along := heading.slide(normal)
			return (along if along.length() > 0.01 else -heading).normalized()
	return heading
