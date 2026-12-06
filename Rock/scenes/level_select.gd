extends "res://Rock/scenes/menu_base.gd"
## Layar pilih level: kartu Level 1 dan Level 2, plus tombol MENU untuk kembali.
## Level yang sudah cleared diberi tulisan CLEARED. Level 2 terkunci sampai Level 1 cleared
## dan file Level_2.tscn ada (lihat game_flow.gd).

const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const CARD_DIR := "res://Rock/asset/ui/ui_kit_part2/levels_nostar/"
const STARS_DIR := "res://Rock/asset/ui/ui_kit_part2/stars/"

## Untuk pengujian: buka semua level yang filenya sudah ada
@export var unlock_all: bool = false

var _title: Label
var _cards: Array[TextureButton] = []
var _back: TextureButton
var _transitioning := false


func _ready() -> void:
	setup_base()

	_title = UI.label("SELECT LEVEL", Rect2(0, 0, 240, 20))
	_title.scale = Vector2(3, 3)
	add_child(_title)

	for n in [1, 2]:
		var unlocked := GameFlow.level_exists(n) and (unlock_all or GameFlow.is_unlocked(n))
		var card := TextureButton.new()
		card.texture_normal = UI.tex(CARD_DIR + "level%d_%s.png" % [n, "normal" if unlocked else "locked"])
		card.focus_mode = Control.FOCUS_NONE
		card.scale = Vector2(ui_scale, ui_scale)
		card.disabled = not unlocked
		if unlocked:
			connect_click(card)
			card.pressed.connect(_on_card_pressed.bind(n))
			card.mouse_entered.connect(func(): card.modulate = Color(1.12, 1.12, 1.12))
			card.mouse_exited.connect(func(): card.modulate = Color.WHITE)
			if GameFlow.is_cleared(n):
				# Ubah rect posisi Y dari 68 menjadi -16 agar berada di ATAS kartu
				card.add_child(UI.label("CLEARED", Rect2(0, -16, 72, 12), UI.GREEN, HORIZONTAL_ALIGNMENT_CENTER, true))
				
				# Bintang tetap berada di bagian bawah kartu (posisi Y = 76 atau 78)
				var stars := GameFlow.get_stars(n)
				var row_path := STARS_DIR + "stars_row_%d.png" % clampi(stars, 0, 3)
				if ResourceLoader.exists(row_path):
					var star_row := TextureRect.new()
					star_row.texture = UI.tex(row_path)
					star_row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					star_row.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					star_row.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
					star_row.position = Vector2(0, 76)
					star_row.size = Vector2(72, 14)
					star_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
					card.add_child(star_row)
		add_child(card)
		_cards.append(card)

	_back = UI.texture_button(UI.KIT + "buttons_labeled/btn_menu", ui_scale)
	connect_click(_back)
	_back.pressed.connect(_on_back_pressed)
	add_child(_back)

	setup_overlay()
	get_viewport().size_changed.connect(_relayout)
	_relayout()


func _relayout() -> void:
	var vp := get_viewport_rect().size
	layout_base(vp)

	var card_size := Vector2(72, 96) * ui_scale
	var gap := 48.0
	var title_height := 20.0 * 3.0
	var space := 40.0
	var total := title_height + space + card_size.y
	var top := maxf(24.0, (vp.y - total) / 2.0 - 10.0)

	_title.position = Vector2((vp.x - 240.0 * 3.0) / 2.0, top).floor()
	var left := (vp.x - (card_size.x * _cards.size() + gap * (_cards.size() - 1))) / 2.0
	for i in _cards.size():
		_cards[i].position = Vector2(left + i * (card_size.x + gap), top + title_height + space).floor()

	_back.position = Vector2(24.0, vp.y - 28.0 * ui_scale - 24.0)


func _on_card_pressed(n: int) -> void:
	if _transitioning:
		return
	_transitioning = true
	var card := _cards[n - 1] if n - 1 < _cards.size() else null
	var card_pos := card.global_position if card else Vector2.ZERO
	var card_scale := card.scale if card else Vector2(ui_scale, ui_scale)
	GameFlow.current_level = n
	GameFlow.card_start_pos = card_pos

	# Pasang LoadingScreen di atas LevelSelect agar latar memudar & kartu meluncur mulus seperti GIF
	var loading := preload("res://Rock/scenes/loading_screen.tscn").instantiate()
	loading.set("start_level", n)
	loading.set("card_start_pos", card_pos)
	loading.set("card_start_scale", card_scale)
	add_child(loading)


func _on_back_pressed() -> void:
	GameFlow.go_menu(get_tree())
