extends Node
## Autoload LevelManager (iterasi 6).
##
## Level bekerja dengan "menunggu": LevelManager tidak melakukan apa pun
## sampai ada yang memanggil report(event). Banyak pemanggil (tembok,
## penaruh objek, siklus siang-malam), satu pendengar. Kemajuan disimpan
## ke disk supaya level yang sudah selesai tetap terbuka.
##
## Event yang dilaporkan main.gd:
##   wall_built, door_built, fortress_built,
##   tree_planted, rock_placed, plant_placed, fence_placed, tent_placed,
##   campfire_lit, lantern_lit,
##   night_survived, rain_seen, sheep_gathered

signal level_started(level: LevelData)
signal progress_changed(objective: ObjectiveData, count: int)
## Dari rancangan teman tim: dikirim sekali saat satu tujuan tercapai.
signal objective_completed(objective: ObjectiveData)
signal level_completed(level: LevelData)

const LEVEL_PATHS: Array[String] = [
	"res://resources/levels/level_01.tres",
	"res://resources/levels/level_02.tres",
	"res://resources/levels/level_03.tres",
]
const PROGRESS_PATH := "user://progress.json"

## Bisa diganti tes supaya kemajuan pemain tidak tertimpa.
var progress_path := PROGRESS_PATH
var levels: Array[LevelData] = []
## Level yang sedang dimainkan. null = Mode Bebas.
var current: LevelData

## id level -> true untuk level yang sudah selesai.
var _completed: Dictionary = {}
## id level -> { id tujuan -> jumlah }.
var _progress: Dictionary = {}

func _ready() -> void:
	for path in LEVEL_PATHS:
		var level := load(path) as LevelData
		if level != null:
			levels.append(level)
	load_progress()

# --- Memulai dan menghentikan level ----------------------------------------

func start_level(level: LevelData) -> void:
	current = level
	if level == null:
		return
	if not _progress.has(level.id):
		_progress[level.id] = {}
	var theme_manager := get_node_or_null("/root/ThemeManager")
	if theme_manager and level.theme != null:
		theme_manager.apply(level.theme)
	level_started.emit(level)

## Kembali ke Mode Bebas (report() diabaikan).
func stop() -> void:
	current = null

func get_level(id: String) -> LevelData:
	for level in levels:
		if level.id == id:
			return level
	return null

func level_index(id: String) -> int:
	for i in levels.size():
		if levels[i].id == id:
			return i
	return -1

# --- Kemajuan --------------------------------------------------------------

## Dipanggil dari mana saja saat pemain melakukan sesuatu.
func report(event: String, amount: int = 1) -> void:
	if current == null:
		return
	var counts: Dictionary = _progress[current.id]
	var changed := false
	for objective in current.objectives:
		if objective.event != event:
			continue
		var before: int = counts.get(objective.id, 0)
		if before >= objective.target:
			continue
		counts[objective.id] = mini(before + amount, objective.target)
		progress_changed.emit(objective, counts[objective.id])
		if counts[objective.id] >= objective.target:
			objective_completed.emit(objective)
		changed = true
	if not changed:
		return
	if _all_done(current):
		_completed[current.id] = true
		save_progress()
		level_completed.emit(current)
	else:
		save_progress()
	# Catatan: kalau semua tujuan sudah penuh, changed selalu false,
	# jadi level_completed hanya terkirim sekali per permainan.

## Jumlah kemajuan satu tujuan di level aktif, dicari dari id-nya.
func progress_of(objective_id: String) -> int:
	if current == null or not _progress.has(current.id):
		return 0
	return int((_progress[current.id] as Dictionary).get(objective_id, 0))

func count_of(objective: ObjectiveData) -> int:
	if current == null or not _progress.has(current.id):
		return 0
	return (_progress[current.id] as Dictionary).get(objective.id, 0)

func is_completed(id: String) -> bool:
	return _completed.has(id)

## Level pertama selalu terbuka; level berikutnya terbuka kalau level
## sebelumnya sudah selesai.
func is_unlocked(index: int) -> bool:
	if index <= 0:
		return true
	if index >= levels.size():
		return false
	return is_completed(levels[index - 1].id)

## Alat Mode Bebas = alat level tertinggi yang sudah terbuka.
func free_mode_tools() -> Array[String]:
	var tools: Array[String] = []
	for i in levels.size():
		if is_unlocked(i):
			tools = levels[i].tools
	return tools

## Tema Mode Bebas = tema level tertinggi yang sudah terbuka.
func free_mode_theme() -> ThemeData:
	var theme: ThemeData = null
	for i in levels.size():
		if is_unlocked(i) and levels[i].theme != null:
			theme = levels[i].theme
	return theme

func next_level() -> LevelData:
	if current == null:
		return null
	var index := level_index(current.id) + 1
	return levels[index] if index < levels.size() else null

func _all_done(level: LevelData) -> bool:
	var counts: Dictionary = _progress.get(level.id, {})
	for objective in level.objectives:
		if counts.get(objective.id, 0) < objective.target:
			return false
	return true

# --- Simpan ----------------------------------------------------------------

func save_progress() -> void:
	var file := FileAccess.open(progress_path, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(JSON.stringify({"completed": _completed.keys(), "progress": _progress}, "\t"))

func load_progress() -> void:
	_completed.clear()
	_progress.clear()
	if not FileAccess.file_exists(progress_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(progress_path))
	if not parsed is Dictionary:
		return
	for id in parsed.get("completed", []):
		_completed[str(id)] = true
	var saved: Dictionary = parsed.get("progress", {})
	for level_id in saved:
		var counts := {}
		for objective_id in saved[level_id]:
			counts[objective_id] = int(saved[level_id][objective_id])
		_progress[level_id] = counts

## Hapus kemajuan tujuan satu level (dipakai tombol "Ulangi dari awal").
## Status "sudah selesai" tetap disimpan supaya level berikutnya tidak terkunci lagi.
func reset_level(id: String) -> void:
	_progress[id] = {}
	save_progress()
