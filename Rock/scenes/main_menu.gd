extends "res://Rock/scenes/menu_base.gd"
## Layar utama: judul ROCK, tombol PLAY / GUIDE / EXIT, dan versi game.
## Semua tombol, judul, dan popup sudah ada di main_menu.tscn sehingga langsung
## terlihat di preview Godot Editor dan bisa digeser posisinya secara manual.

const GameFlow := preload("res://Rock/scenes/game_flow.gd")

## Tulisan versi di pojok kiri bawah (opsional, juga bisa diedit langsung di node VersionLabel)
@export var version_text: String = "V0.1"

@onready var _btn_play: TextureButton = $BtnPlay
@onready var _btn_guide: TextureButton = $BtnGuide
@onready var _btn_exit: TextureButton = $BtnExit
@onready var _version: Label = $VersionLabel
@onready var _rock: AnimatedSprite2D = $RockAnim


func _ready() -> void:
	setup_base()

	if _rock:
		_rock.play("idle")

	if _btn_play:
		connect_click(_btn_play)
		_btn_play.pressed.connect(_on_play_pressed)
	if _btn_guide:
		connect_click(_btn_guide)
		_btn_guide.pressed.connect(open_guide)
	if _btn_exit:
		connect_click(_btn_exit)
		_btn_exit.pressed.connect(_on_exit_pressed)

	if _version and version_text != "":
		_version.text = version_text

	setup_overlay()


func _on_play_pressed() -> void:
	GameFlow.go_level_select(get_tree())


func _on_exit_pressed() -> void:
	get_tree().quit()
