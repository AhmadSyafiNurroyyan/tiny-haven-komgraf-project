class_name ObjectiveData
extends Resource
## Satu tujuan di dalam level (iterasi 6), misalnya "Tanam 6 pohon".
##
## Tujuan selesai kalau LevelManager.report(event) sudah dipanggil
## sebanyak target kali. Contoh event: "tree_planted", "wall_built",
## "lantern_lit". Daftar lengkap event ada di scripts/level/level_manager.gd.

@export var id: String = ""
@export var title: String = ""
@export var event: String = ""
@export_range(1, 100) var target: int = 1
