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
