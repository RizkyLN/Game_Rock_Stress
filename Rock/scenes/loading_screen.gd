extends Control
## Layar loading visual: semua elemen (Bg, LoadingText, ProgressBar, RockMarker, TipBox, LevelCard)
## sudah terpasang di loading_screen.tscn agar tampil di preview Godot Editor dan bebas digeser.

const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const LKIT := "res://Rock/asset/ui/ui_kit_loading/"

@export var min_load_time: float = 1.6
@export var fill_speed: float = 0.9

const BAR_INNER_X := 5.0
const BAR_INNER_W := 270.0
const MARKER_BASE_Y := 14.0

const TIPS := [
	"TIP: ROOTS AND TRAPS HIDE IN THE GRASS",
	"TIP: WATCH THE GROUND BEFORE MOVING",
	"TIP: CHECKPOINTS SAVE YOUR PROGRESS",
	"TIP: KEEP MOVING!",
]

var start_level: int = 0
var card_start_pos: Vector2 = Vector2.ZERO
var card_start_scale: Vector2 = Vector2.ZERO

@onready var _fade_layer: Control = $FadeLayer
@onready var _bar: TextureProgressBar = $FadeLayer/Content/ProgressBar
@onready var _marker: Sprite2D = $FadeLayer/Content/ProgressBar/RockMarker
@onready var _loading_label: Sprite2D = $FadeLayer/Content/LoadingText
@onready var _tip_label: Label = $FadeLayer/Content/TipBox/TipLabel
@onready var _card: TextureRect = $LevelCard

var _elapsed := 0.0
var _shown := 0.0
var _done := false


func _ready() -> void:
	var lvl := start_level if start_level > 0 else GameFlow.current_level
	GameFlow.current_level = lvl

	if _bar:
		_bar.value = 0.0
	if _marker:
		_marker.position = Vector2(BAR_INNER_X, MARKER_BASE_Y)
	if _tip_label:
		_tip_label.text = TIPS[randi() % TIPS.size()]
	if _card:
		var card_path := LKIT + "level%d_card.png" % clampi(lvl, 1, 2)
		if ResourceLoader.exists(card_path):
			_card.texture = load(card_path) as Texture2D

	# Transisi dari Select Level: fade-in latar & UI + kartu meluncur ke posisi editornya
	var from_pos := card_start_pos if card_start_pos != Vector2.ZERO else GameFlow.card_start_pos
	if from_pos != Vector2.ZERO and _card and _fade_layer:
		_fade_layer.modulate.a = 0.0
		var target_pos := _card.position
		var target_scale := _card.scale
		_card.global_position = from_pos
		if card_start_scale != Vector2.ZERO:
			_card.scale = card_start_scale

		var tw := create_tween().set_parallel(true)
		tw.tween_property(_fade_layer, "modulate:a", 1.0, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_card, "position", target_pos, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(_card, "scale", target_scale, 0.35) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	ResourceLoader.load_threaded_request(GameFlow.GAME_SCENE)


func _process(delta: float) -> void:
	if _done:
		return
	_elapsed += delta

	if _marker:
		_marker.frame = int(_elapsed * 3.5) % 4
	if _loading_label:
		_loading_label.frame = int(_elapsed * 2.5) % 4

	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(GameFlow.GAME_SCENE, progress)
	var real: float = progress[0] if progress.size() > 0 else 0.0
	var target: float = minf(real, _elapsed / maxf(min_load_time, 0.1))
	_shown = move_toward(_shown, target, fill_speed * delta)
	if _bar:
		_bar.value = _shown
	if _marker:
		_marker.position = Vector2(BAR_INNER_X + BAR_INNER_W * _shown, MARKER_BASE_Y)

	match status:
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			push_error("Gagal memuat: " + GameFlow.GAME_SCENE)
			_done = true
		ResourceLoader.THREAD_LOAD_LOADED:
			if _shown >= 0.999 and _elapsed >= min_load_time:
				_done = true
				var packed := ResourceLoader.load_threaded_get(GameFlow.GAME_SCENE) as PackedScene
				var menu_bgm := get_tree().root.get_node_or_null("MenuBGM")
				if menu_bgm:
					menu_bgm.queue_free()
				if packed:
					get_tree().change_scene_to_packed(packed)
				else:
					get_tree().change_scene_to_file(GameFlow.GAME_SCENE)
