extends "res://Rock/scenes/menu_base.gd"
## Layar pilih level: kartu Level 1 dan Level 2, plus tombol MENU untuk kembali.
## Semua node sudah tersusun di level_select.tscn agar tampil di preview Godot Editor
## dan posisinya bebas digeser manual tanpa ditimpa kode.

const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const CARD_DIR := "res://Rock/asset/ui/ui_kit_part2/levels_nostar/"
const STARS_DIR := "res://Rock/asset/ui/ui_kit_part2/stars/"

## Untuk pengujian: buka semua level yang filenya sudah ada
@export var unlock_all: bool = false

@onready var _card_1: TextureButton = $Level1Card
@onready var _card_2: TextureButton = $Level2Card
@onready var _back: TextureButton = $BtnMenu

var _cards: Array[TextureButton] = []
var _transitioning := false


func _ready() -> void:
	setup_base()
	_cards = [_card_1, _card_2]

	for i in _cards.size():
		var n := i + 1
		var card := _cards[i]
		if card == null:
			continue
		var unlocked := GameFlow.level_exists(n) and (unlock_all or GameFlow.is_unlocked(n))
		card.texture_normal = UI.tex(CARD_DIR + "level%d_%s.png" % [n, "normal" if unlocked else "locked"])
		card.disabled = not unlocked

		var cleared_lbl := card.get_node_or_null("ClearedLabel") as Label
		var star_row := card.get_node_or_null("StarRow") as TextureRect
		if cleared_lbl:
			cleared_lbl.visible = false
		if star_row:
			star_row.visible = false

		if unlocked:
			connect_click(card)
			card.pressed.connect(_on_card_pressed.bind(n))
			card.mouse_entered.connect(func(): card.modulate = Color(1.12, 1.12, 1.12))
			card.mouse_exited.connect(func(): card.modulate = Color.WHITE)
			if GameFlow.is_cleared(n):
				if cleared_lbl:
					cleared_lbl.visible = true
				var stars := GameFlow.get_stars(n)
				var row_path := STARS_DIR + "stars_row_%d.png" % clampi(stars, 0, 3)
				if star_row and ResourceLoader.exists(row_path):
					star_row.texture = UI.tex(row_path)
					star_row.visible = true

	if _back:
		connect_click(_back)
		_back.pressed.connect(_on_back_pressed)

	setup_overlay()


func _on_card_pressed(n: int) -> void:
	if _transitioning:
		return
	_transitioning = true
	var card := _cards[n - 1] if n - 1 < _cards.size() else null
	var card_pos := card.global_position if card else Vector2.ZERO
	var card_scale := card.scale if card else Vector2(2, 2)
	GameFlow.current_level = n
	GameFlow.card_start_pos = card_pos

	var loading := preload("res://Rock/scenes/loading_screen.tscn").instantiate()
	loading.set("start_level", n)
	loading.set("card_start_pos", card_pos)
	loading.set("card_start_scale", card_scale)
	add_child(loading)


func _on_back_pressed() -> void:
	GameFlow.go_menu(get_tree())
