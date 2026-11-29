class_name ThemeData
extends Resource
## Palet warna satu tema dunia (iterasi 6).
##
## Disimpan sebagai file .tres di resources/themes/. Untuk membuat tema
## baru: FileSystem > klik kanan > New Resource > ThemeData, lalu ubah
## warnanya di Inspector. Nilai bawaan di bawah ini adalah palet "Hutan"
## yang sama dengan iterasi 5.
##
## Tema hanya berisi data. Yang membaca dan menerapkannya setiap frame
## adalah DayNightCycle (mekanisme "dorong": satu penulis, banyak nilai).

@export var id: String = "forest"
@export var display_name: String = "Hutan"

@export_group("Langit siang")
@export var day_top := Color("5aa9e6")
@export var day_horizon := Color("ffc7d9")
@export var day_sky_ground := Color("3d6e8f")
@export var dusk_horizon := Color("ff7a8a")

@export_group("Langit malam")
@export var night_top := Color("0b0b2f")
@export var night_horizon := Color("892bd8")
@export var night_sky_ground := Color("0b0b2f")

@export_group("Cahaya")
@export var sun_color := Color("fff1d6")
@export var dusk_color := Color("ff9a6b")
@export var moon_color := Color("c9a8ff")

@export_group("Kabut dan tanah")
@export var day_fog := Color("9fc4e0")
@export var night_fog := Color("3a2060")
@export var day_grass := Color(0.3, 0.56, 0.28)
@export var night_grass := Color(0.09, 0.5, 0.39)

@export_group("Cuaca")
## true = hujan diganti salju (butiran putih yang turun pelan).
@export var snow := false
