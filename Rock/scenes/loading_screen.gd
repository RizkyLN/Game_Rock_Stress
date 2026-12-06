extends Control
## Layar loading yang transisi dan layout-nya disesuaikan 100% dengan GIF preview.

const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const LKIT := "res://Rock/asset/ui/ui_kit_loading/"

@export var min_load_time: float = 1.6
@export var fill_speed: float = 0.9

const BASE_SIZE := Vector2(480.0, 270.0)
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

var _bg: TextureRect
var _fade_layer: Control
var _content: Control
var _card: TextureRect
var _bar: TextureProgressBar
var _marker: Sprite2D
var _loading_label: Sprite2D
var _tip_bg: NinePatchRect
var _tip_label: Label

var _elapsed := 0.0
var _shown := 0.0
var _done := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var lvl := start_level if start_level > 0 else GameFlow.current_level
	GameFlow.current_level = lvl

	# Layer yang fade-in (latar + bar + teks + tip) agar transisi dari Select Level mulus
	_fade_layer = Control.new()
	_fade_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade_layer)

	# 1. Latar belakang
	_bg = TextureRect.new()
	_bg.texture = load(LKIT + "loading_bg.png") as Texture2D
	_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_bg)

	# Wadah skala piksel 480x270 agar seluruh elemen & font proporsional persis seperti GIF
	_content = Control.new()
	_content.size = BASE_SIZE
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_layer.add_child(_content)

	# 2. Progress bar (280x20)
	_bar = TextureProgressBar.new()
	_bar.texture_under = load(LKIT + "loading_bar_under.png") as Texture2D
	_bar.texture_progress = load(LKIT + "loading_bar_progress.png") as Texture2D
	_bar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bar.fill_mode = TextureProgressBar.FILL_LEFT_TO_RIGHT
	_bar.min_value = 0.0
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.value = 0.0
	_bar.position = Vector2((BASE_SIZE.x - 280.0) * 0.5, 164.0)
	_content.add_child(_bar)

	# 3. Marker Rock mini berjalan di atas bar
	_marker = Sprite2D.new()
	_marker.texture = load(LKIT + "loading_marker_rock_sheet.png") as Texture2D
	_marker.hframes = 4
	_marker.centered = false
	_marker.offset = Vector2(-14, -23)
	_marker.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_marker.position = Vector2(BAR_INNER_X, MARKER_BASE_Y)
	_bar.add_child(_marker)

	# 4. Teks LOADING (spritesheet 4 frame, masing-masing 120x16)
	_loading_label = Sprite2D.new()
	_loading_label.texture = load(LKIT + "loading_text_sheet.png") as Texture2D
	_loading_label.hframes = 4
	_loading_label.centered = false
	_loading_label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var lw := _loading_label.texture.get_width() / 4.0
	_loading_label.position = Vector2((BASE_SIZE.x - lw) * 0.5, 132.0)
	_content.add_child(_loading_label)

	# 5. Tip box + teks
	var tip_w := 330.0
	var tip_h := 32.0
	_tip_bg = NinePatchRect.new()
	_tip_bg.texture = load(LKIT + "loading_tip_box.png") as Texture2D
	_tip_bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_tip_bg.patch_margin_left = 10
	_tip_bg.patch_margin_right = 10
	_tip_bg.patch_margin_top = 10
	_tip_bg.patch_margin_bottom = 10
	_tip_bg.size = Vector2(tip_w, tip_h)
	_tip_bg.position = Vector2((BASE_SIZE.x - tip_w) * 0.5, 217.0)
	_content.add_child(_tip_bg)

	var font := load("res://Rock/asset/ui/ui_kit/font/pixel_font_1x.fnt") as Font
	_tip_label = Label.new()
	_tip_label.text = TIPS[randi() % TIPS.size()]
	_tip_label.add_theme_font_override("font", font)
	_tip_label.add_theme_font_size_override("font_size", 8)
	_tip_label.add_theme_color_override("font_color", Color("f4eedc"))
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tip_label.position = Vector2.ZERO
	_tip_label.size = Vector2(tip_w, tip_h)
	_tip_bg.add_child(_tip_label)

	# 6. Kartu level (tetap 100% solid di atas fade layer saat meluncur)
	var card_path := LKIT + "level%d_card.png" % clampi(lvl, 1, 2)
	_card = TextureRect.new()
	_card.texture = load(card_path) as Texture2D
	_card.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_card.size = Vector2(72.0, 96.0)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)

	get_viewport().size_changed.connect(_layout)
	_layout()

	# Transisi dari Select Level persis seperti GIF: fade-in latar & UI + kartu meluncur
	var from_pos := card_start_pos if card_start_pos != Vector2.ZERO else GameFlow.card_start_pos
	if from_pos != Vector2.ZERO:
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

	_marker.frame = int(_elapsed * 3.5) % 4
	_loading_label.frame = int(_elapsed * 2.5) % 4

	var progress: Array = []
	var status := ResourceLoader.load_threaded_get_status(GameFlow.GAME_SCENE, progress)
	var real: float = progress[0] if progress.size() > 0 else 0.0
	var target: float = minf(real, _elapsed / maxf(min_load_time, 0.1))
	_shown = move_toward(_shown, target, fill_speed * delta)
	_bar.value = _shown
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


func _layout() -> void:
	var vp := get_viewport_rect().size
	_bg.size = vp

	var s := minf(vp.x / BASE_SIZE.x, vp.y / BASE_SIZE.y)
	_content.scale = Vector2(s, s)
	_content.position = ((vp - BASE_SIZE * s) * 0.5).floor()

	_card.scale = Vector2(s, s)
	_card.position = (_content.position + Vector2((BASE_SIZE.x - 72.0) * 0.5, 24.0) * s).floor()
