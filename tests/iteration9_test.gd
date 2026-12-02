extends SceneTree
## Tes iterasi 9 dan 10. Jalankan:
##   godot --headless --path . -s res://tests/iteration9_test.gd

var _failures := 0


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: ", label)
	else:
		print("FAIL: ", label)
		_failures += 1


func _initialize() -> void:
	var root := Node3D.new()
	get_root().add_child(root)
	var tree_node := Node3D.new()
	root.add_child(tree_node)
	tree_node.global_position = Vector3.ZERO

	# PlacementCheck: objek
	_check(PlacementCheck.overlaps_objects(Vector3(0.5, 0, 0), 0.6, root), "objek berdekatan dianggap bertabrakan")
	_check(not PlacementCheck.overlaps_objects(Vector3(5, 0, 0), 0.6, root), "objek berjauhan aman")
	_check(not PlacementCheck.overlaps_objects(Vector3(0.1, 0, 0), 0.6, root, tree_node), "objek yang diabaikan tidak dihitung")
	tree_node.set_meta("radius", 0.1)
	_check(PlacementCheck.object_radius(tree_node) == 0.1, "radius dibaca dari meta")

	# PlacementCheck: tembok
	var wall := [[Vector3(-2, 0, 0), Vector3(2, 0, 0)]]
	_check(PlacementCheck.overlaps_walls(Vector3(0, 0, 0.3), 0.5, wall), "titik dekat tembok bertabrakan")
	_check(not PlacementCheck.overlaps_walls(Vector3(0, 0, 2.0), 0.5, wall), "titik jauh dari tembok aman")

	# SheepAvoid
	var pushed := SheepAvoid.push_out(Vector3(0, 0, 0.1), wall, 0.5)
	_check(absf(pushed.z) >= 0.5, "domba didorong keluar dari tembok")
	var heading := SheepAvoid.avoid(Vector3(0, 0, 1.0), Vector3(0, 0, -1), wall, 0.5, 0.8)
	_check(heading.z > -0.99, "arah domba dibelokkan saat menghadap tembok")

	# Shader dapat dimuat
	for path in ["outline", "tilt_shift", "water"]:
		_check(load("res://shaders/%s.gdshader" % path) is Shader, "shader %s termuat" % path)

	quit(1 if _failures > 0 else 0)
