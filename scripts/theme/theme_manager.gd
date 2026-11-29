extends Node
## Autoload ThemeManager (iterasi 6): menyimpan tema yang sedang aktif.
##
## Dipanggil LevelManager saat level dimulai, atau oleh menu Mode Bebas.
## Siapa pun yang butuh warna tema cukup membaca ThemeManager.current.

signal theme_changed(theme: ThemeData)

const THEME_DIR := "res://resources/themes/"
## Urutan tema untuk tombol pilihan di menu Mode Bebas.
const THEME_IDS: Array[String] = ["forest", "autumn", "winter"]

var current: ThemeData
## Nama dari rancangan teman tim; sama dengan current.
var current_theme: ThemeData:
	get:
		return current

func _ready() -> void:
	current = get_theme("forest")

func get_theme(id: String) -> ThemeData:
	var path := THEME_DIR + id + ".tres"
	if ResourceLoader.exists(path):
		var theme := load(path) as ThemeData
		if theme != null:
			return theme
	# File tema hilang: pakai nilai bawaan (palet Hutan).
	return ThemeData.new()

func apply(theme: ThemeData) -> void:
	if theme == null:
		return
	current = theme
	theme_changed.emit(theme)

func apply_id(id: String) -> void:
	apply(get_theme(id))

## Nama fungsi dari rancangan teman tim, supaya kode mereka tetap jalan.
func set_theme(theme: ThemeData) -> void:
	apply(theme)

func set_theme_by_path(path: String) -> void:
	if not ResourceLoader.exists(path):
		push_warning("Tema tidak ditemukan: " + path)
		return
	apply(load(path) as ThemeData)
