class_name DialogBox
extends CanvasLayer
## Pop-up dialog pixel art (tema "guide" untuk Tutorial & "goddess" untuk Goddess Statue).
## Dirancang mengikuti layout 480x270 pada ui_kit_dialog, diskalakan dengan ui_scale = 2.

signal page_changed(index: int)
signal finished
signal skipped
## Opsional: potret sendiri (strip PNG horizontal, 48x48 per frame). Kosong = potret bawaan tema.
var portrait_override_path: String = ""
var portrait_override_frames: int = 1

const SCENE_PATH := "res://Rock/asset/ui/dialog_box.tscn"
const KIT_DIALOG := "res://Rock/asset/ui/ui_kit_dialog/dialog/"
const KIT_PORTRAIT := "res://Rock/asset/ui/ui_kit_dialog/portraits/"
const FONT_PATH := "res://Rock/asset/ui/ui_kit/font/pixel_font_1x.fnt"
const CLICK_SFX_PATH := "res://Rock/asset/audio/sfx/ui/UI Click.ogg"
const BLIP_SFX_PATH := "res://Rock/asset/audio/sfx/ui/dialog_blip.ogg"

const BOX_SIZE := Vector2(440, 76)
const PORTRAIT_FRAME_POS := Vector2(10, 10)
const PORTRAIT_POS := Vector2(14, 14)
const TEXT_POS := Vector2(76, 12)
const TEXT_SIZE := Vector2(344, 48)
const DOTS_POS := Vector2(76, 61)
const ARROW_POS := Vector2(417, 56)
const SKIP_POS := Vector2(380, -14)

@export var ui_scale: int = 2
@export var chars_per_second: float = 42.0

var _root: Control
var _panel: NinePatchRect
var _nameplate: NinePatchRect
var _name_label: Label
var _portrait_frame: TextureRect
var _portrait: AnimatedSprite2D
var _text_label: RichTextLabel
var _dots_box: HBoxContainer
var _next_arrow: AnimatedSprite2D
var _skip_btn: TextureButton
var _sfx: AudioStreamPlayer
var _blip_sfx: AudioStreamPlayer

var _pages: Array[String] = []
var _page_idx: int = 0
var _theme_name: String = "guide"
var _allow_skip: bool = true
var _pause_game: bool = false
var _typing: bool = false
var _char_progress: float = 0.0
var _dot_on_tex: Texture2D
var _dot_off_tex: Texture2D
var _is_open: bool = false


static func create() -> DialogBox:
	if ResourceLoader.exists(SCENE_PATH):
		return (load(SCENE_PATH) as PackedScene).instantiate() as DialogBox
	return DialogBox.new()


func _ready() -> void:
	layer = 15
	process_mode = Node.PROCESS_MODE_ALWAYS
	if has_node("DialogRoot"):
		_bind_scene_nodes()
	else:
		_build_ui()
		get_viewport().size_changed.connect(_layout)
		_layout()
	_build_sfx()
	_root.visible = false


func _bind_scene_nodes() -> void:
	_root = $DialogRoot
	_panel = $DialogRoot/Panel
	_nameplate = $DialogRoot/Panel/Nameplate
	_name_label = $DialogRoot/Panel/Nameplate/NameLabel
	_portrait_frame = $DialogRoot/Panel/PortraitFrame
	_portrait = $DialogRoot/Panel/Portrait
	_text_label = $DialogRoot/Panel/TextLabel
	_dots_box = $DialogRoot/Panel/DotsBox
	_next_arrow = $DialogRoot/Panel/NextArrow
	_skip_btn = $DialogRoot/Panel/BtnSkip
	if _skip_btn and not _skip_btn.pressed.is_connected(_on_skip_pressed):
		_skip_btn.pressed.connect(_on_skip_pressed)


func _build_sfx() -> void:
	_sfx = AudioStreamPlayer.new()
	if ResourceLoader.exists(CLICK_SFX_PATH):
		_sfx.stream = load(CLICK_SFX_PATH) as AudioStream
	_sfx.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	_sfx.volume_db = -4.0
	add_child(_sfx)

	_blip_sfx = AudioStreamPlayer.new()
	if ResourceLoader.exists(BLIP_SFX_PATH):
		_blip_sfx.stream = load(BLIP_SFX_PATH) as AudioStream
	_blip_sfx.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	_blip_sfx.volume_db = -8.0
	_blip_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_blip_sfx)


func _stop_blip() -> void:
	if _blip_sfx and _blip_sfx.playing:
		_blip_sfx.stop()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "DialogRoot"
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_panel = NinePatchRect.new()
	_panel.size = BOX_SIZE
	_panel.patch_margin_left = 12
	_panel.patch_margin_top = 12
	_panel.patch_margin_right = 12
	_panel.patch_margin_bottom = 12
	_panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.add_child(_panel)

	# Nameplate tab di kiri atas panel
	_nameplate = NinePatchRect.new()
	_nameplate.position = Vector2(12, -13)
	_nameplate.size = Vector2(68, 18)
	_nameplate.patch_margin_left = 8
	_nameplate.patch_margin_right = 8
	_nameplate.patch_margin_top = 4
	_nameplate.patch_margin_bottom = 2
	_nameplate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_nameplate)

	var font: Font = load(FONT_PATH) as Font

	_name_label = Label.new()
	_name_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font:
		_name_label.add_theme_font_override("font", font)
		_name_label.add_theme_font_size_override("font_size", 8)
	_name_label.add_theme_color_override("font_color", Color("f4eedc"))
	_name_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	_name_label.add_theme_constant_override("shadow_offset_x", 1)
	_name_label.add_theme_constant_override("shadow_offset_y", 1)
	_nameplate.add_child(_name_label)

	# Bingkai & potret animasi
	_portrait_frame = TextureRect.new()
	_portrait_frame.position = PORTRAIT_FRAME_POS
	_portrait_frame.size = Vector2(56, 56)
	_portrait_frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_portrait_frame)

	_portrait = AnimatedSprite2D.new()
	_portrait.centered = false
	_portrait.position = PORTRAIT_POS
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_portrait)

	# Teks dialog
	_text_label = RichTextLabel.new()
	_text_label.position = TEXT_POS
	_text_label.size = TEXT_SIZE
	_text_label.bbcode_enabled = false
	_text_label.scroll_active = false
	_text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if font:
		_text_label.add_theme_font_override("normal_font", font)
		_text_label.add_theme_font_size_override("normal_font_size", 8)
	_text_label.add_theme_color_override("default_color", Color("f4eedc"))
	_text_label.add_theme_constant_override("line_separation", 3)
	_panel.add_child(_text_label)

	# Indikator halaman (dots)
	_dots_box = HBoxContainer.new()
	_dots_box.position = DOTS_POS
	_dots_box.add_theme_constant_override("separation", 4)
	_dots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_dots_box)

	# Panah next animasi
	_next_arrow = AnimatedSprite2D.new()
	_next_arrow.centered = false
	_next_arrow.position = ARROW_POS
	_next_arrow.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_panel.add_child(_next_arrow)

	# Tombol Skip
	_skip_btn = TextureButton.new()
	_skip_btn.position = SKIP_POS
	_skip_btn.size = Vector2(52, 20)
	_skip_btn.texture_normal = load(KIT_DIALOG + "btn_skip_normal.png") as Texture2D
	_skip_btn.texture_hover = load(KIT_DIALOG + "btn_skip_hover.png") as Texture2D
	_skip_btn.texture_pressed = load(KIT_DIALOG + "btn_skip_pressed.png") as Texture2D
	_skip_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_skip_btn.pressed.connect(_on_skip_pressed)
	_panel.add_child(_skip_btn)


func _layout() -> void:
	if not _root:
		return
	var vp := get_viewport().get_visible_rect().size
	_root.scale = Vector2(ui_scale, ui_scale)
	var logical_size := vp / float(ui_scale)
	_root.size = logical_size
	_panel.position = Vector2((logical_size.x - BOX_SIZE.x) * 0.5, logical_size.y - BOX_SIZE.y - 14.0)


func show_dialog(pages: Array[String], theme_name: String = "guide", speaker_name: String = "", allow_skip: bool = true, pause_game: bool = false) -> void:
	if pages.is_empty():
		return
	_pages = pages.duplicate()
	_page_idx = 0
	_theme_name = theme_name
	_allow_skip = allow_skip
	_pause_game = pause_game
	_apply_theme(speaker_name)
	_build_dots()

	_is_open = true
	_root.visible = true
	if _pause_game:
		get_tree().paused = true

	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.15)
	_start_page(0)


func close_dialog() -> void:
	if not _is_open:
		return
	_is_open = false
	_typing = false
	_stop_blip()
	_root.visible = false
	if _pause_game:
		get_tree().paused = false


func is_open() -> bool:
	return _is_open


func _apply_theme(speaker_name: String) -> void:
	var is_goddess := _theme_name == "goddess"
	var suffix := "goddess" if is_goddess else "guide"

	_panel.texture = load(KIT_DIALOG + "dialog_panel_%s_9slice.png" % suffix) as Texture2D
	_nameplate.texture = load(KIT_DIALOG + "nameplate_%s_9slice.png" % suffix) as Texture2D
	_portrait_frame.texture = load(KIT_PORTRAIT + "portrait_frame_%s.png" % suffix) as Texture2D
	_dot_on_tex = load(KIT_DIALOG + "page_dot_%s_on.png" % suffix) as Texture2D
	_dot_off_tex = load(KIT_DIALOG + "page_dot_%s_off.png" % suffix) as Texture2D

	var title := speaker_name if speaker_name != "" else ("GODDESS" if is_goddess else "GUIDE")
	_name_label.text = title
	_nameplate.size.x = maxf(60.0, float(title.length()) * 7.5 + 18.0)

	# Portrait frames (48x48)
	var p_path := KIT_PORTRAIT + "portrait_%s_sheet.png" % suffix
	var p_count := 4 if is_goddess else 2
	if portrait_override_path != "":
		p_path = portrait_override_path
		p_count = portrait_override_frames
	_portrait.sprite_frames = _make_sheet_frames(p_path, Vector2i(48, 48), p_count, 2.5 if is_goddess else 1.5, true)
	_portrait.play("anim")

	# Next arrow frames (13x12, 4 frame)
	var a_path := KIT_DIALOG + "next_arrow_%s_sheet.png" % suffix
	_next_arrow.sprite_frames = _make_sheet_frames(a_path, Vector2i(13, 12), 4, 6.0, true)
	_next_arrow.play("anim")

	_skip_btn.visible = _allow_skip


func _make_sheet_frames(path: String, frame_size: Vector2i, count: int, fps: float, loop: bool) -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("anim")
	sf.set_animation_speed("anim", fps)
	sf.set_animation_loop("anim", loop)
	var tex := load(path) as Texture2D
	if tex:
		for i in count:
			var at := AtlasTexture.new()
			at.atlas = tex
			at.region = Rect2(i * frame_size.x, 0, frame_size.x, frame_size.y)
			sf.add_frame("anim", at)
	return sf


func _build_dots() -> void:
	for c in _dots_box.get_children():
		c.queue_free()
	if _pages.size() <= 1:
		return
	for i in _pages.size():
		var tr := TextureRect.new()
		tr.texture = _dot_on_tex if i == 0 else _dot_off_tex
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_dots_box.add_child(tr)


func _update_dots() -> void:
	var children := _dots_box.get_children()
	for i in children.size():
		var tr := children[i] as TextureRect
		if tr:
			tr.texture = _dot_on_tex if i == _page_idx else _dot_off_tex


func _start_page(idx: int) -> void:
	_page_idx = idx
	_text_label.text = _pages[idx]
	_text_label.visible_characters = 0
	_char_progress = 0.0
	_typing = true
	_next_arrow.visible = false
	_update_dots()
	if _blip_sfx and _blip_sfx.stream:
		_blip_sfx.play()
	page_changed.emit(idx)


func _process(delta: float) -> void:
	if not _is_open or not _typing:
		return
	var total := _text_label.get_total_character_count()
	_char_progress += chars_per_second * delta
	_text_label.visible_characters = mini(int(_char_progress), total)
	if _text_label.visible_characters >= total:
		_typing = false
		_stop_blip()
		_next_arrow.visible = true
	elif _blip_sfx and _blip_sfx.stream and not _blip_sfx.playing:
		_blip_sfx.play()


func _input(event: InputEvent) -> void:
	if not _is_open:
		return
	var advance := false
	if event is InputEventScreenTouch and event.pressed:
		if not (_skip_btn.visible and _skip_btn.get_global_rect().has_point(event.position)):
			advance = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not (_skip_btn.visible and _skip_btn.get_global_rect().has_point(event.position)):
			advance = true
	elif event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_SPACE or event.keycode == KEY_E or event.keycode == KEY_ENTER)):
		advance = true

	if advance:
		get_viewport().set_input_as_handled()
		_advance_or_finish()


func _advance_or_finish() -> void:
	_play_click()
	if _typing:
		_typing = false
		_stop_blip()
		_text_label.visible_characters = -1
		_next_arrow.visible = true
		return
	if _page_idx + 1 < _pages.size():
		_start_page(_page_idx + 1)
	else:
		close_dialog()
		finished.emit()


func _on_skip_pressed() -> void:
	_play_click()
	close_dialog()
	skipped.emit()
	finished.emit()


func _play_click() -> void:
	if _sfx and _sfx.stream and _sfx.is_inside_tree():
		_sfx.play()
