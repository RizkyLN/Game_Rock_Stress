class_name ChoicePopup
extends CanvasLayer
## Popup pilihan dua tombol Ya / Tidak (node visual nyata di choice_popup.tscn).
## Dipakai Patung Dewi Level 2 untuk menawarkan masuk ke area Tutorial Room.

signal chosen(accepted: bool)

const SCENE_PATH := "res://Rock/asset/ui/choice_popup.tscn"

@onready var _title: Label = $Root/Panel/TitleLabel
@onready var _btn_yes: TextureButton = $Root/Panel/BtnYes
@onready var _lbl_yes: Label = $Root/Panel/BtnYes/Label
@onready var _btn_no: TextureButton = $Root/Panel/BtnNo
@onready var _lbl_no: Label = $Root/Panel/BtnNo/Label

var _prev_paused := false


static func create() -> ChoicePopup:
	var ps := load(SCENE_PATH) as PackedScene
	return ps.instantiate() as ChoicePopup


func _ready() -> void:
	layer = 18
	process_mode = Node.PROCESS_MODE_ALWAYS
	_btn_yes.pressed.connect(_on_pick.bind(true))
	_btn_no.pressed.connect(_on_pick.bind(false))


func open_choice(question: String, yes_text: String = "YA, LATIHAN", no_text: String = "NANTI SAJA") -> void:
	_title.text = question
	_lbl_yes.text = yes_text
	_lbl_no.text = no_text
	_prev_paused = get_tree().paused
	get_tree().paused = true
	visible = true


func _on_pick(accepted: bool) -> void:
	visible = false
	get_tree().paused = _prev_paused
	chosen.emit(accepted)
