extends "res://Rock/scenes/menu_base.gd"
## Layar utama: judul ROCK, tombol PLAY / GUIDE / EXIT, dan versi game.
## PLAY membuka pilih level. GUIDE membuka cara bermain. EXIT menutup aplikasi.

const GameFlow := preload("res://Rock/scenes/game_flow.gd")

## Tulisan versi di pojok kiri bawah
@export var version_text: String = "V0.1"

var _title: TextureRect
var _buttons: Array[TextureButton] = []
var _version: Label
var _rock: AnimatedSprite2D


func _ready() -> void:
	setup_base()

	_rock = _make_rock()
	if _rock:
		add_child(_rock)

	_title = TextureRect.new()
	_title.texture = UI.tex(UI.KIT + "title/title_rock.png")
	_title.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title.stretch_mode = TextureRect.STRETCH_SCALE
	_title.size = _title.texture.get_size() * ui_scale
	_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_title)

	var entries := [
		["play", _on_play_pressed],
		["guide", open_guide],
		["exit", _on_exit_pressed],
	]
	for entry in entries:
		var b := UI.texture_button(UI.KIT + "buttons_labeled/btn_" + entry[0], ui_scale)
		connect_click(b)
		b.pressed.connect(entry[1])
		add_child(b)
		_buttons.append(b)

	_version = UI.label(version_text, Rect2(0, 0, 100, 14), UI.DIM_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true)
	_version.scale = Vector2(ui_scale, ui_scale)
	add_child(_version)

	setup_overlay()
	get_viewport().size_changed.connect(_relayout)
	_relayout()


# Batu yang bergoyang pelan di kiri bawah (animasi idle dari lembar animasi MC)
func _make_rock() -> AnimatedSprite2D:
	var path := "res://Rock/asset/player/mc_anim/mc_idle_sheet.png"
	if not ResourceLoader.exists(path):
		return null
	var sheet: Texture2D = load(path)
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	frames.add_animation("idle")
	frames.set_animation_speed("idle", 3.0)
	frames.set_animation_loop("idle", true)
	for i in 4:
		var atlas := AtlasTexture.new()
		atlas.atlas = sheet
		atlas.region = Rect2(i * 96, 0, 96, 88)
		frames.add_frame("idle", atlas)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = frames
	s.scale = Vector2(ui_scale, ui_scale)
	s.play("idle")
	return s


func _relayout() -> void:
	var vp := get_viewport_rect().size
	layout_base(vp)

	var title_size := _title.size
	var button_size := Vector2(120, 28) * ui_scale
	var gap_title := 21.0
	var gap_button := 16.0
	var total := title_size.y + gap_title + 3.0 * button_size.y + 2.0 * gap_button
	var top := maxf(24.0, (vp.y - total) / 2.0 - 18.0)

	_title.position = Vector2((vp.x - title_size.x) / 2.0, top).floor()
	var y := top + title_size.y + gap_title
	for b in _buttons:
		b.position = Vector2((vp.x - button_size.x) / 2.0, y).floor()
		y += button_size.y + gap_button

	_version.position = Vector2(16.0, vp.y - 14.0 * ui_scale - 12.0)
	if _rock:
		_rock.position = Vector2(vp.x * 0.135, vp.y * 0.71).floor()


func _on_play_pressed() -> void:
	GameFlow.go_level_select(get_tree())


func _on_exit_pressed() -> void:
	get_tree().quit()
