@tool
class_name GoddessStatue
extends Node2D
## Patung Dewi (Goddess Statue) dengan efek cahaya aura, tombol interact (PC & Android),
## dan pop-up dialog tema Goddess. Origin node = kaki patung (cocok untuk Y-Sort).

const STATUE_TEX_PATH := "res://Rock/asset/ui/ui_kit_dialog/fx/statue_original.png"
const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const AURA_SHEET_PATH := "res://Rock/asset/ui/ui_kit_dialog/fx/statue_aura_sheet.png"
const PROMPT_SHEET_PATH := "res://Rock/asset/ui/ui_kit_dialog/interact/prompt_key_interact_sheet.png"

const STATUE_SIZE := Vector2(41, 73)
const AURA_FRAME := Vector2i(80, 104)
const STATUE_IN_AURA := Vector2(20, 24)
const PROMPT_FRAME := Vector2i(96, 34)
const PROMPT_ANCHOR := Vector2(48, 33)

@export_group("Dialog")
## Nama pembicara di tab atas kotak dialog
@export var speaker_name: String = "GODDESS"
## Isi pesan patung. Kamu bisa tambah/ubah baris halaman langsung di Inspector ini!
@export_multiline var dialog_pages: Array[String] = [
	"Temukan jalanmu dan jati dirimu...."
]
## Jika true, tombol SKIP muncul di pojok kanan atas dialog
@export var allow_skip: bool = true
## Jika true, game dijeda saat membaca pesan Goddess
@export var pause_during_dialog: bool = true
## Jika true, setelah dialog selesai muncul pilihan untuk masuk ke Tutorial Room
@export var offer_tutorial: bool = false
@export var tutorial_choice_question: String = "MASUK KE AREA LATIHAN?"
@export var tutorial_choice_yes: String = "YA, LATIHAN"
@export var tutorial_choice_no: String = "NANTI SAJA"

@export_group("Visual & Interaksi")
## Tampilkan efek cahaya aura di sekitar patung
@export var show_aura: bool = true:
	set(v):
		show_aura = v
		if is_node_ready() and _aura:
			_aura.visible = v
## Radius jarak Rock untuk memunculkan tombol interact (piksel)
@export var interact_radius: float = 48.0:
	set(v):
		interact_radius = v
		if is_node_ready():
			_sync_interact_shape()
## Posisi tombol interact di atas patung
@export var prompt_offset_y: float = -82.0:
	set(v):
		prompt_offset_y = v
		if is_node_ready() and _prompt:
			_prompt.position.y = v
## Skala tombol interact
@export var prompt_scale: float = 0.65:
	set(v):
		prompt_scale = v
		if is_node_ready() and _prompt:
			_prompt.scale = Vector2(v, v)

@onready var _aura: AnimatedSprite2D = $AuraSprite
@onready var _statue: Sprite2D = $StatueSprite
@onready var _interact_area: Area2D = $InteractArea
@onready var _interact_shape: CollisionShape2D = $InteractArea/CollisionShape2D
@onready var _prompt: AnimatedSprite2D = $InteractPrompt

var _player_in_range: Node2D = null
var _dialog: DialogBox
var _choice_popup: ChoicePopup
var _touch_pressed: bool = false
var _touch_finger: int = -1


func _ready() -> void:
	_build_visuals()
	_sync_interact_shape()
	if Engine.is_editor_hint():
		_prompt.visible = false
		return

	_prompt.visible = false
	_dialog = DialogBox.create()
	_dialog.name = "GoddessDialogBox"
	add_child(_dialog)
	_dialog.finished.connect(_on_dialog_finished)

	_interact_area.body_entered.connect(_on_body_entered)
	_interact_area.body_exited.connect(_on_body_exited)


func _build_visuals() -> void:
	var statue_pos := Vector2(-floorf(STATUE_SIZE.x * 0.5), -STATUE_SIZE.y)

	if _statue:
		if _statue.texture == null and ResourceLoader.exists(STATUE_TEX_PATH):
			_statue.texture = load(STATUE_TEX_PATH) as Texture2D
		_statue.centered = false
		_statue.position = statue_pos
		_statue.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	if _aura:
		_aura.centered = false
		_aura.position = statue_pos - STATUE_IN_AURA
		_aura.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_aura.sprite_frames = _build_aura_frames()
		_aura.visible = show_aura
		if show_aura:
			_aura.play("aura")

	if _prompt:
		_prompt.centered = false
		_prompt.offset = -PROMPT_ANCHOR
		_prompt.position = Vector2(0, prompt_offset_y)
		_prompt.scale = Vector2(prompt_scale, prompt_scale)
		_prompt.z_index = 20
		_prompt.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_prompt.sprite_frames = _build_prompt_frames()


func _build_aura_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("aura")
	sf.set_animation_speed("aura", 7.0)
	sf.set_animation_loop("aura", true)
	var tex := load(AURA_SHEET_PATH) as Texture2D
	if tex:
		for i in 8:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * AURA_FRAME.x, 0, AURA_FRAME.x, AURA_FRAME.y)
			sf.add_frame("aura", at)
	return sf


func _build_prompt_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	var tex := load(PROMPT_SHEET_PATH) as Texture2D

	sf.add_animation("appear")
	sf.set_animation_speed("appear", 16.0)
	sf.set_animation_loop("appear", false)

	sf.add_animation("idle")
	sf.set_animation_speed("idle", 1.0)
	sf.set_animation_loop("idle", false)

	sf.add_animation("press")
	sf.set_animation_speed("press", 1.0)
	sf.set_animation_loop("press", false)

	if tex:
		for i in 4:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * PROMPT_FRAME.x, 0, PROMPT_FRAME.x, PROMPT_FRAME.y)
			sf.add_frame("appear", at)

		var at_idle := AtlasTexture.new()
		at_idle.atlas = tex
		at_idle.region = Rect2(4 * PROMPT_FRAME.x, 0, PROMPT_FRAME.x, PROMPT_FRAME.y)
		sf.add_frame("idle", at_idle)

		var at_press := AtlasTexture.new()
		at_press.atlas = tex
		at_press.region = Rect2(5 * PROMPT_FRAME.x, 0, PROMPT_FRAME.x, PROMPT_FRAME.y)
		sf.add_frame("press", at_press)

	return sf


func _sync_interact_shape() -> void:
	if _interact_shape == null:
		return
	if not (_interact_shape.shape is CircleShape2D):
		var c := CircleShape2D.new()
		c.resource_local_to_scene = true
		_interact_shape.shape = c
	(_interact_shape.shape as CircleShape2D).radius = interact_radius


func _on_body_entered(body: Node2D) -> void:
	if not body.has_method("can_be_hit"):
		return
	_player_in_range = body
	if _dialog and not _dialog.is_open():
		_show_prompt()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		_touch_pressed = false
		_touch_finger = -1
		_hide_prompt()


func _show_prompt() -> void:
	if not _prompt:
		return
	_prompt.visible = true
	_prompt.play("appear")
	if not _prompt.animation_finished.is_connected(_on_prompt_appear_finished):
		_prompt.animation_finished.connect(_on_prompt_appear_finished, CONNECT_ONE_SHOT)


func _on_prompt_appear_finished() -> void:
	if _prompt and _prompt.visible and _prompt.animation == &"appear":
		_prompt.play("idle")


func _hide_prompt() -> void:
	if _prompt:
		_prompt.visible = false


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _player_in_range == null:
		return
	if _dialog and _dialog.is_open():
		return
	if not _prompt or not _prompt.visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed and _is_point_on_prompt(event.position):
			_touch_pressed = true
			_touch_finger = event.index
			_prompt.play("press")
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed and event.index == _touch_finger:
			_touch_pressed = false
			_touch_finger = -1
			_prompt.play("idle")
			if _is_point_on_prompt(event.position):
				_open_goddess_dialog()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _is_point_on_prompt(event.position):
			_touch_pressed = true
			_prompt.play("press")
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_pressed:
			_touch_pressed = false
			_prompt.play("idle")
			if _is_point_on_prompt(event.position):
				_open_goddess_dialog()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E):
		_prompt.play("press")
		get_viewport().set_input_as_handled()
		_open_goddess_dialog()


func _is_point_on_prompt(screen_pos: Vector2) -> bool:
	if not _prompt or not _prompt.visible:
		return false
	var local_pos := _prompt.get_global_transform_with_canvas().affine_inverse() * screen_pos
	var rect := Rect2(-PROMPT_ANCHOR, Vector2(PROMPT_FRAME))
	return rect.grow(8.0).has_point(local_pos)


func _open_goddess_dialog() -> void:
	if dialog_pages.is_empty() or _dialog == null:
		return
	_hide_prompt()
	_dialog.show_dialog(dialog_pages, "goddess", speaker_name, allow_skip, pause_during_dialog)


func _on_dialog_finished() -> void:
	if offer_tutorial:
		_open_tutorial_choice()
		return
	if is_instance_valid(_player_in_range):
		_show_prompt()


func _open_tutorial_choice() -> void:
	if _choice_popup == null or not is_instance_valid(_choice_popup):
		_choice_popup = ChoicePopup.create()
		_choice_popup.name = "TutorialChoicePopup"
		add_child(_choice_popup)
		_choice_popup.chosen.connect(_on_tutorial_choice_picked)
	_choice_popup.open_choice(tutorial_choice_question, tutorial_choice_yes, tutorial_choice_no)


func _on_tutorial_choice_picked(accepted: bool) -> void:
	if accepted:
		GameFlow.go_tutorial_room(get_tree())
		return
	if is_instance_valid(_player_in_range):
		_show_prompt()
