extends RefCounted
## Alur antar layar dan progres pemain. Dipakai lewat:
##   const GameFlow := preload("res://Rock/scenes/game_flow.gd")

const MENU_SCENE := "res://Rock/scenes/main_menu.tscn"
const LEVEL_SELECT_SCENE := "res://Rock/scenes/level_select.tscn"
const LOADING_SCENE := "res://Rock/scenes/loading_screen.tscn"
const GAME_SCENE := "res://main.tscn"
const SAVE_PATH := "user://progress.cfg"

## Nomor level -> file scene level. Kartu Level 2 terkunci sampai file Level_2.tscn ada.
const LEVELS := {
	1: "res://Rock/scenes/Level_1.tscn",
	2: "res://Rock/scenes/Level_2.tscn",
}

## Level yang sedang dimainkan (diisi saat level dimulai dari pilih level)
static var current_level := 1
static var card_start_pos := Vector2.ZERO   # <-- tambahkan di baris ini
## Kekuatan yang baru didapat pada sesi ini (dipakai popup). Kosong kalau tidak ada.
static var new_power: String = ""

static func level_exists(n: int) -> bool:
	return LEVELS.has(n) and ResourceLoader.exists(LEVELS[n])


static func is_cleared(n: int) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	return bool(cfg.get_value("cleared", str(n), false))


static func mark_cleared(n: int, stars: int = 0) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)              # kalau file belum ada, mulai dari kosong
	cfg.set_value("cleared", str(n), true)
	# Simpan bintang tertinggi
	var old_stars := int(cfg.get_value("stars", str(n), 0))
	if stars > old_stars:
		cfg.set_value("stars", str(n), stars)
	cfg.save(SAVE_PATH)


## Ambil jumlah bintang yang tersimpan untuk level n (0-3)
static func get_stars(n: int) -> int:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return 0
	return int(cfg.get_value("stars", str(n), 0))


## Simpan kekuatan yang sudah dimiliki Rock (contoh: "earth_cycle")
static func set_power(power_name: String, value: bool = true) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)              # kalau file belum ada, mulai dari kosong
	cfg.set_value("powers", power_name, value)
	cfg.save(SAVE_PATH)


## Cek apakah Rock sudah punya kekuatan tertentu
static func has_power(power_name: String) -> bool:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return false
	return bool(cfg.get_value("powers", power_name, false))


## Hitung bintang berdasarkan jumlah kematian.
## ── UBAH KONDISI DI SINI ──
## Lokasi: res://Rock/scenes/game_flow.gd  fungsi calculate_stars()
static func calculate_stars(deaths: int) -> int:
	if deaths < 7:
		return 3    # kurang dari 7 mati = 3 bintang
	elif deaths < 12:
		return 2    # kurang dari 12 mati = 2 bintang
	else:
		return 1    # cleared tapi banyak mati = 1 bintang


# Level 1 selalu terbuka. Level berikutnya terbuka setelah level sebelumnya cleared.
static func is_unlocked(n: int) -> bool:
	if not level_exists(n):
		return false
	return n == 1 or is_cleared(n - 1)


static func start_level(n: int, tree: SceneTree, from_pos: Vector2 = Vector2.ZERO) -> void:
	current_level = n
	card_start_pos = from_pos
	tree.paused = false
	tree.change_scene_to_file(LOADING_SCENE)


static func go_menu(tree: SceneTree) -> void:
	tree.paused = false
	tree.change_scene_to_file(MENU_SCENE)


static func go_level_select(tree: SceneTree) -> void:
	tree.paused = false
	tree.change_scene_to_file(LEVEL_SELECT_SCENE)
