class_name NightLight
extends OmniLight3D
## Lampu yang menyala sendiri saat gelap: lentera, api unggun, jendela rumah.
##
## Skrip ini dari teman tim (assetpegembangan2), dipakai hampir apa adanya.
## Tambahan iterasi 6: energi dikali DayNightCycle.light_scale() supaya
## versi web (renderer Compatibility) tidak terlalu terang.
##
## Tidak perlu disambungkan ke apa pun lewat Inspector. Skrip ini mencari
## DayNightCycle lewat grup "day_night", jadi cukup diletakkan di scene.
##
## Untuk api unggun, centang "flicker" supaya nyalanya bergoyang.

@export var max_energy: float = 3.0
@export var warm_color := Color("ff8a3d")
@export var flicker: bool = false
@export var flicker_amount: float = 0.35
## Lamanya peralihan nyala dan padam, dalam detik.
@export var fade_seconds: float = 2.5

var _cycle: DayNightCycle
var _target: float = 0.0
var _level: float = 0.0
var _phase: float = 0.0

func _ready() -> void:
	light_color = warm_color
	light_energy = 0.0
	_phase = randf() * TAU
	_cycle = get_tree().get_first_node_in_group("day_night") as DayNightCycle
	if _cycle != null:
		_cycle.daylight_changed.connect(_on_daylight_changed)
		_on_daylight_changed(_cycle.daylight)
		# Lampu yang baru ditaruh langsung pada tingkat terang yang benar.
		_level = _target
	else:
		# Tidak ada siklus siang-malam di scene ini, nyalakan saja terus.
		_target = 1.0
		_level = 1.0

func _on_daylight_changed(daylight: float) -> void:
	# Makin gelap langitnya, makin terang lampunya.
	_target = clampf(1.0 - daylight * 1.6, 0.0, 1.0)

## Lompat langsung ke tingkat nyala yang benar tanpa memudar
## (dipakai saat dunia baru dimuat atau jam diubah).
func snap() -> void:
	_level = _target

## Tingkat nyala saat ini: 0 = padam, 1 = menyala penuh.
func level() -> float:
	return _level

func _process(delta: float) -> void:
	if fade_seconds > 0.0:
		_level = move_toward(_level, _target, delta / fade_seconds)
	else:
		_level = _target

	var energy := max_energy * _level
	if flicker and _level > 0.01:
		_phase += delta * 7.0
		energy += sin(_phase) * flicker_amount + sin(_phase * 2.3) * flicker_amount * 0.6
	light_energy = maxf(energy, 0.0) * DayNightCycle.light_scale()
	visible = light_energy > 0.01
