class_name LevelData
extends Resource
## Data satu level (iterasi 6), disimpan sebagai resources/levels/level_XX.tres.
##
## Ide progresinya: setiap level menambah alat bangun baru dan memperluas
## area bangun, jadi pemain membuka objek sedikit demi sedikit.

@export var id: String = ""
@export var title: String = ""
## Teks pembuka level (nama field dari rancangan teman tim).
@export_multiline var intro: String = ""
## Tema yang dipasang saat level ini dimulai. Level menunjuk tema, tema tidak
## tahu apa-apa soal level, jadi mengganti tema tidak merusak progres pemain.
@export var theme: ThemeData
## Jari-jari lingkaran area bangun dalam meter. Level berikutnya lebih luas.
@export var build_radius: float = 14.0
## Alat yang bisa dipakai di level ini (id alat di main.gd, misalnya "tree").
@export var tools: Array[String] = []
## Kalimat yang ditampilkan saat level selesai, misalnya "Pagar, Tenda".
@export var unlock_text: String = ""
@export var objectives: Array[ObjectiveData] = []
