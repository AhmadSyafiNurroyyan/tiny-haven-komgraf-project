class_name DayNightCycle
extends Node
## Siklus siang-malam Tiny Haven (iterasi 5, warna dari tema sejak iterasi 6).
##
## Satu DirectionalLight3D bergantian menjadi matahari (siang) dan bulan
## (malam). Posisi, warna, dan energinya dihitung dari jam (0-24):
##   sun_height = sin((jam - 6) / 24 * 2π)   -> 1 saat 12:00, -1 saat 00:00
##   daylight   = smoothstep(-0.12, 0.25, sun_height)
## Nilai daylight lalu dipakai untuk mencampur (lerp) warna langit, kabut,
## cahaya ambient, dan warna cahaya utama antara palet siang dan malam.
##
## Saat gelap (darkness > 0.5) sinyal lights_changed(true) dikirim supaya
## lentera dan api unggun menyala otomatis.

signal lights_changed(on: bool)
signal new_day
## Sinyal dari rancangan teman tim: NightLight mendengarkan daylight_changed
## supaya lampu bisa memudar pelan, bukan langsung nyala atau padam.
signal daylight_changed(daylight: float)
signal became_night
signal became_day

## Panjang satu hari penuh dalam detik pada kecepatan 1x.
@export var day_length: float = 300.0
@export var time_of_day: float = 21.0

## Pilihan kecepatan waktu, diganti dengan tombol T.
const SPEEDS: Array[float] = [1.0, 6.0, 0.0]
const SPEED_LABELS: Array[String] = ["1x", "6x", "berhenti"]

## Iterasi 6: semua warna diambil dari tema aktif (ThemeData), bukan
## konstanta lagi. main.gd mengisi variabel ini dari ThemeManager.current.
## Tanpa tema, dipakai nilai bawaan ThemeData (palet Hutan).
var theme: ThemeData = ThemeData.new()

var speed_index := 0
## 0 = siang penuh, 1 = malam penuh.
var darkness: float = 1.0
## Kebalikan darkness: 0 = tengah malam, 1 = siang penuh.
var daylight: float = 0.0
## Diisi oleh sistem cuaca: 0 = cerah, 1 = mendung tebal.
var overcast: float = 0.0

var _light: DirectionalLight3D
var _env: Environment
var _sky: ShaderMaterial
## Iterasi 7: tanah memakai shaders/ground.gdshader (ShaderMaterial).
## StandardMaterial3D tetap diterima supaya scene lama tidak rusak.
var _ground: Material
var _lights_on := true

## Renderer Compatibility (dipakai versi web) menghitung cahaya lebih terang
## daripada Forward+, jadi semua energi cahaya dikali faktor ini.
static func light_scale() -> float:
	return 0.6 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0

func _ready() -> void:
	# NightLight mencari siklus ini lewat grup, jadi lampu tidak perlu disambungkan manual.
	add_to_group("day_night")

func setup(light: DirectionalLight3D, env: Environment, sky: ShaderMaterial, ground: Material = null) -> void:
	_light = light
	_env = env
	_sky = sky
	_ground = ground
	_update(true)

func _process(delta: float) -> void:
	var before := time_of_day
	time_of_day = fmod(time_of_day + delta * SPEEDS[speed_index] * 24.0 / day_length, 24.0)
	if before < 6.0 and time_of_day >= 6.0:
		new_day.emit()
	_update(false)

func cycle_speed() -> String:
	speed_index = (speed_index + 1) % SPEEDS.size()
	return SPEED_LABELS[speed_index]

func speed_label() -> String:
	return SPEED_LABELS[speed_index]

func clock_text() -> String:
	var minutes := int(time_of_day * 60.0) % (24 * 60)
	return "%02d:%02d" % [minutes / 60, minutes % 60]

func is_night() -> bool:
	return darkness > 0.5

func set_time(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	_update(true)

func _update(force: bool) -> void:
	if _light == null:
		return
	var sun_height := sin((time_of_day - 6.0) / 24.0 * TAU)
	daylight = smoothstep(-0.12, 0.25, sun_height)
	# Senja: paling kuat saat matahari dekat cakrawala.
	var dusk := clampf(1.0 - absf(sun_height) / 0.3, 0.0, 1.0)
	darkness = 1.0 - daylight

	# Matahari melintas di arah theme.sun_azimuth (rancangan teman tim).
	# Saat malam lampu yang sama menjadi bulan, datang dari arah berlawanan.
	var elevation := maxf(asin(absf(sun_height)), deg_to_rad(12.0))
	var azimuth := deg_to_rad(theme.sun_azimuth) + (0.0 if sun_height >= 0.0 else PI)
	_light.rotation = Vector3(-elevation, azimuth, 0.0)

	var body_color := theme.moon_color.lerp(theme.sun_color, daylight).lerp(theme.dusk_color, dusk * 0.6)
	var cloud_dim := 1.0 - overcast * 0.55
	_light.light_color = body_color
	_light.light_energy = theme.light_energy(daylight) * lerpf(0.35, 1.0, 1.0 - dusk * 0.7) * cloud_dim * light_scale()

	var grey := Color(0.45, 0.47, 0.55)
	var top := theme.sky_top(daylight).lerp(grey * 0.6, overcast * 0.6)
	var horizon := theme.sky_horizon(daylight).lerp(theme.dusk_horizon, dusk * 0.7).lerp(grey, overcast * 0.6)
	_sky.set_shader_parameter("top_color", top)
	_sky.set_shader_parameter("horizon_color", horizon)
	_sky.set_shader_parameter("ground_color", theme.ground_horizon(daylight))
	_sky.set_shader_parameter("night_factor", darkness)
	_sky.set_shader_parameter("cloud_cover", overcast)

	_env.ambient_light_energy = theme.ambient_energy(daylight) * cloud_dim * light_scale()
	_env.glow_intensity = theme.glow_intensity(daylight)
	if _ground is ShaderMaterial:
		(_ground as ShaderMaterial).set_shader_parameter("base_color", theme.ground_color(daylight))
	elif _ground is StandardMaterial3D:
		(_ground as StandardMaterial3D).albedo_color = theme.ground_color(daylight)
	_env.fog_light_color = theme.fog_color(daylight).lerp(grey, overcast * 0.5)
	_env.fog_density = theme.fog_density(daylight) + overcast * 0.012

	daylight_changed.emit(daylight)
	var want_on := is_night()
	if force or want_on != _lights_on:
		_lights_on = want_on
		lights_changed.emit(want_on)
		if want_on:
			became_night.emit()
		else:
			became_day.emit()
