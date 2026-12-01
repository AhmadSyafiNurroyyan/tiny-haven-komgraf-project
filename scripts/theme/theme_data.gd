class_name ThemeData
extends Resource
## Data tampilan satu tema dunia. Tidak berisi logika apa pun, hanya angka
## dan warna, supaya bisa diisi lewat Inspector tanpa menyentuh kode.
##
## Rancangan dan nama field berasal dari teman tim (assetpegembangan2),
## digabung dengan tambahan iterasi 6: id, nama tampilan, warna senja, dan
## salju.
##
## Setiap nilai punya dua versi, siang dan malam. DayNightCycle yang
## mencampur keduanya berdasarkan posisi matahari (daylight 0..1).
##
## Cara membuat tema baru:
##   klik kanan di FileSystem > New Resource > ThemeData > simpan sebagai
##   resources/themes/<nama>.tres, lalu ubah nilainya di Inspector.

@export var id: String = "forest"
@export var display_name: String = "Hutan"

@export_group("Langit")
@export var sky_top_day := Color("4e7bb5")
@export var sky_top_night := Color("0b0b2f")
@export var sky_horizon_day := Color("f0c89a")
@export var sky_horizon_night := Color("892bd8")
@export var ground_horizon_day := Color("e8c49a")
@export var ground_horizon_night := Color("110d3a")
## Warna cakrawala saat matahari terbit dan terbenam.
@export var dusk_horizon := Color("ff7a8a")

@export_group("Kabut")
@export var fog_day := Color("e9c49b")
@export var fog_night := Color("3a2060")
@export var fog_density_day: float = 0.008
@export var fog_density_night: float = 0.02

@export_group("Matahari")
@export var sun_color := Color("ffd9a8")
@export var sun_energy: float = 1.6
## Arah mata angin matahari, dalam derajat.
@export var sun_azimuth: float = -125.0
## Warna cahaya matahari saat senja.
@export var dusk_color := Color("ff9a6b")

@export_group("Bulan")
@export var moon_color := Color("c9a8ff")
@export var moon_energy: float = 0.55

@export_group("Tanah")
@export var ground_color_day := Color("1fb89a")
@export var ground_color_night := Color("17906f")

@export_group("Cahaya sekitar")
@export var ambient_energy_day: float = 1.1
@export var ambient_energy_night: float = 0.7
@export var glow_intensity_day: float = 0.5
@export var glow_intensity_night: float = 0.9

@export_group("Bangunan")
## Warna atap rumah mungil (iterasi 8). HouseBuilder membacanya saat atap dibuat.
@export var roof_color := Color("b5503a")

@export_group("Aset yang disebar")
## Pohon untuk hutan pembatas dan alat Pohon. Kosong = pohon bawaan.
@export var tree_scenes: Array[PackedScene] = []
@export var rock_scenes: Array[PackedScene] = []
@export var cover_scenes: Array[PackedScene] = []

@export_group("Cuaca")
## true = hujan diganti salju (butiran putih yang turun pelan).
@export var snow := false

## daylight: 0.0 berarti tengah malam, 1.0 berarti tengah hari.
func sky_top(daylight: float) -> Color:
	return sky_top_night.lerp(sky_top_day, daylight)

func sky_horizon(daylight: float) -> Color:
	return sky_horizon_night.lerp(sky_horizon_day, daylight)

func ground_horizon(daylight: float) -> Color:
	return ground_horizon_night.lerp(ground_horizon_day, daylight)

func fog_color(daylight: float) -> Color:
	return fog_night.lerp(fog_day, daylight)

func fog_density(daylight: float) -> float:
	return lerpf(fog_density_night, fog_density_day, daylight)

func ground_color(daylight: float) -> Color:
	return ground_color_night.lerp(ground_color_day, daylight)

func ambient_energy(daylight: float) -> float:
	return lerpf(ambient_energy_night, ambient_energy_day, daylight)

func glow_intensity(daylight: float) -> float:
	return lerpf(glow_intensity_night, glow_intensity_day, daylight)

## Energi lampu utama: bulan saat malam, matahari saat siang.
func light_energy(daylight: float) -> float:
	return lerpf(moon_energy, sun_energy, daylight)

## Nama file .glb dari tree_scenes (dipakai alat Pohon di PropPlacer).
func tree_files() -> Array[String]:
	var files: Array[String] = []
	for scene in tree_scenes:
		if scene != null:
			files.append(scene.resource_path.get_file())
	return files
