class_name Soundscape
extends Node
## Suara dunia Tiny Haven (iterasi 7).
##
## Tiga suasana diputar terus-menerus sebagai loop: siang (angin dan
## burung), malam (jangkrik), dan hujan. Volumenya dicampur setiap frame
## dari nilai yang sudah ada:
##   siang = DayNightCycle.daylight, sedikit lebih keras saat berangin
##   malam = DayNightCycle.darkness
##   hujan = Weather.rain (tema salju tidak punya suara hujan)
## Hujan meredam suara siang dan malam supaya tidak bertumpuk.
##
## Efek pendek (taruh tiap jenis objek, hapus, batu, klik) diputar lewat play(name) dengan
## nada yang sedikit diacak supaya tidak terdengar berulang.
## Suara api unggun ada di PropPlacer karena posisinya 3D.
## Semua file dibuat oleh tools/generate_sounds.py.

const AUDIO_DIR := "res://assets/audio/"
const EFFECTS: Array[String] = [
	"place", "rustle", "plant", "rock", "wood", "ignite", "ting", "stone", "erase", "click",
]
## Volume tiap suasana saat penuh, dalam desibel.
const AMBIENCE_DB := {"day": -8.0, "night": -6.0, "rain": -4.0}
const AMBIENCE_FILES := {"day": "ambience_day.wav", "night": "ambience_night.wav", "rain": "rain.wav"}
const SILENT_DB := -60.0
## Banyak efek yang boleh berbunyi bersamaan.
const EFFECT_VOICES := 4

var day_night: DayNightCycle
var weather: Weather
## Nama efek terakhir yang diputar (untuk tes dan debug).
var last_effect := ""

var _ambience: Dictionary = {}
var _effects: Dictionary = {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()
	for id in AMBIENCE_DB:
		var player := AudioStreamPlayer.new()
		player.stream = load_loop(AUDIO_DIR + AMBIENCE_FILES[id])
		player.volume_db = SILENT_DB
		add_child(player)
		player.play()
		_ambience[id] = player
	for id in EFFECTS:
		_effects[id] = load(AUDIO_DIR + id + ".wav")
	for i in EFFECT_VOICES:
		var voice := AudioStreamPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_mix(1.0)

func _process(delta: float) -> void:
	_mix(1.0 - exp(-delta * 2.0))

## Hitung target volume tiap suasana lalu dekati pelan-pelan.
func _mix(k: float) -> void:
	var day := 1.0
	var night := 0.0
	var rain := 0.0
	var wind := 0.0
	if day_night:
		day = day_night.daylight
		night = day_night.darkness
	if weather:
		rain = 0.0 if weather.snow else clampf(weather.rain, 0.0, 1.0)
		wind = weather.wind
	var dry := 1.0 - rain * 0.7
	_fade("day", day * dry * lerpf(0.7, 1.0, wind), k)
	_fade("night", night * dry, k)
	_fade("rain", rain, k)

func _fade(id: String, weight: float, k: float) -> void:
	var player: AudioStreamPlayer = _ambience[id]
	var target: float = AMBIENCE_DB[id] + linear_to_db(maxf(weight, 0.001))
	player.volume_db = lerpf(player.volume_db, maxf(target, SILENT_DB), k)

## Bobot suasana saat ini (0..1), dipakai tes.
func weight_of(id: String) -> float:
	var player: AudioStreamPlayer = _ambience[id]
	return db_to_linear(player.volume_db - AMBIENCE_DB[id])

func play(id: String, volume_db: float = 0.0) -> void:
	var stream: AudioStream = _effects.get(id)
	if stream == null:
		return
	var voice := _voices[_next_voice]
	_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.pitch_scale = _rng.randf_range(0.92, 1.08)
	voice.play()
	last_effect = id

## Muat WAV dan pastikan berulang. Titik loop sudah ditulis di file oleh
## generate_sounds.py; ini cadangan kalau pengaturan impor diubah.
static func load_loop(path: String) -> AudioStream:
	var stream := load(path) as AudioStream
	var wav := stream as AudioStreamWAV
	if wav and wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return stream
