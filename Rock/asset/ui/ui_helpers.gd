extends RefCounted
## Bahan pembuat UI dari kit untuk layar menu (main menu dan pilih level).
## Dipakai lewat:  const UI := preload("res://Rock/asset/ui/ui_helpers.gd")
## Semua ukuran dalam koordinat asli gambar, lalu dibesarkan lewat ui_scale (bilangan bulat).

const KIT := "res://Rock/asset/ui/ui_kit/"
const KIT2 := "res://Rock/asset/ui/ui_kit_part2/"
const CLICK_SFX := "res://Rock/asset/audio/sfx/ui/UI Click.ogg"
const GRASS_SHEET := "res://Rock/asset/tiles/TX Tileset Grass.png"

const CREAM := Color("f4eedc")
const YELLOW := Color("f2d36b")
const GREEN := Color("8fd16a")
const DIM_TEXT := Color("8b7f6e")
const DIVIDER := Color("2a1a10")
const DIM := Color(0, 0, 0, 0.55)

static var _font_big: Font
static var _font_small: Font
static var _click_stream: AudioStream


static func font_big() -> Font:
	if _font_big == null:
		_font_big = load(KIT + "font/pixel_font_2x.fnt")
	return _font_big


static func font_small() -> Font:
	if _font_small == null:
		_font_small = load(KIT + "font/pixel_font_1x.fnt")
	return _font_small


static func tex(path: String) -> Texture2D:
	return load(path) as Texture2D


# Gambar yang bisa direnggangkan tanpa merusak tepinya (9-slice)
static func nine(t: Texture2D, rect: Rect2, margin: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = t
	n.patch_margin_left = margin
	n.patch_margin_top = margin
	n.patch_margin_right = margin
	n.patch_margin_bottom = margin
	n.position = rect.position
	n.size = rect.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


static func icon(t: Texture2D, pos: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.position = pos
	r.size = t.get_size()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# small = true memakai font kecil 1x (keterangan), selain itu font besar 2x
static func label(text: String, rect: Rect2, color: Color = CREAM, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, small: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.clip_text = true      # ukuran label tetap, tidak membesar mengikuti panjang teks
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", font_small() if small else font_big())
	l.add_theme_font_size_override("font_size", 8 if small else 16)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# Tombol dari gambar kit yang tiga keadaannya bernama <base>_normal / _hover / _pressed .png
# Contoh base: KIT + "buttons_labeled/btn_play" atau KIT + "icon_buttons/iconbtn_settings"
static func texture_button(base: String, ui_scale: int) -> TextureButton:
	var b := TextureButton.new()
	b.texture_normal = tex(base + "_normal.png")
	b.texture_hover = tex(base + "_hover.png")
	b.texture_pressed = tex(base + "_pressed.png")
	b.focus_mode = Control.FOCUS_NONE
	b.scale = Vector2(ui_scale, ui_scale)
	return b


# Tombol dari gambar polos kit ("primary", "neutral", atau "danger") + teks + ikon
static func button(kind: String, text: String, icon_tex: Texture2D, rect: Rect2) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _button_style(KIT + "buttons/btn_%s_%s.png" % [kind, state]))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Wadah untuk menyatukan ikon dan teks berdampingan di tengah tombol
	var box := HBoxContainer.new()
	box.position = Vector2(2, 0)
	box.size = Vector2(rect.size.x - 4, rect.size.y - 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)

	if icon_tex:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon_tex
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon_rect)

	if text != "":
		var lbl := Label.new()
		lbl.text = text
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", font_big())
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", CREAM)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)

	return b


static func _button_style(path: String) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = tex(path)
	sb.texture_margin_left = 4
	sb.texture_margin_right = 4
	sb.texture_margin_top = 4
	sb.texture_margin_bottom = 6
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 0
	sb.content_margin_bottom = 2
	return sb


# Panel popup dengan header berwarna ("brown", "red", "green") dan judul.
# Kalau on_close valid, ada tombol X merah di pojok kanan header.
static func make_popup(psize: Vector2, title: String, header: String, on_close: Callable, ui_scale: int) -> Control:
	var root := Control.new()
	root.size = psize
	root.scale = Vector2(ui_scale, ui_scale)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false

	root.add_child(nine(tex(KIT + "panels/panel_popup.png"), Rect2(Vector2.ZERO, psize), 5))
	var header_rect := Rect2(3, 3, psize.x - 6, 22)
	root.add_child(nine(tex(KIT2 + "panels/panel_header_%s.png" % header), header_rect, 4))
	root.add_child(label(title, header_rect))

	if on_close.is_valid():
		var close_button := button("danger", "", tex(KIT + "icons/icon_close_12.png"), Rect2(psize.x - 23, 4, 19, 19))
		close_button.pressed.connect(on_close)
		root.add_child(close_button)
	return root


# ---------------------------------------------------------------- suara

static func _music_bus() -> int:
	var i := AudioServer.get_bus_index("BGM")
	return i if i != -1 else AudioServer.get_bus_index("Master")


static func music_enabled() -> bool:
	return not AudioServer.is_bus_mute(_music_bus())


# Mematikan atau menyalakan bus BGM (atau Master kalau bus BGM belum ada)
static func set_music_enabled(on: bool) -> void:
	AudioServer.set_bus_mute(_music_bus(), not on)


static func make_click_player(host: Node) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = "UIClickSfx"
	if ResourceLoader.exists(CLICK_SFX):
		p.stream = load(CLICK_SFX) as AudioStream
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	host.add_child(p)
	return p


## Putar SFX klik di root tree agar tidak terpotong saat pindah atau reload scene
static func play_click_sfx(host: Node, volume_db: float = 0.0) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return
	if _click_stream == null and ResourceLoader.exists(CLICK_SFX):
		_click_stream = load(CLICK_SFX) as AudioStream
	if _click_stream == null:
		return
	var root := host.get_tree().root
	if not is_instance_valid(root):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _click_stream
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	p.volume_db = volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	root.add_child(p)
	if p.is_inside_tree():
		p.play()


# ---------------------------------------------------------------- popup siap pakai

# Popup SETTINGS untuk layar menu: hanya pengaturan musik
static func make_settings_popup(ui_scale: int, on_close: Callable) -> Control:
	var w := 212.0
	var p := make_popup(Vector2(w, 80), "SETTINGS", "brown", on_close, ui_scale)
	p.add_child(icon(tex(KIT + "icons/icon_music_12.png"), Vector2(18, 44)))
	p.add_child(label("MUSIC", Rect2(37, 40, 100, 20), CREAM, HORIZONTAL_ALIGNMENT_LEFT))

	var toggle := TextureButton.new()
	toggle.toggle_mode = true
	toggle.button_pressed = music_enabled()
	toggle.texture_normal = tex(KIT + "toggle/toggle_off.png")
	toggle.texture_pressed = tex(KIT + "toggle/toggle_on.png")
	toggle.focus_mode = Control.FOCUS_NONE
	toggle.position = Vector2(w - 19 - 44, 39)
	toggle.toggled.connect(set_music_enabled)
	p.add_child(toggle)
	return p


# Popup GUIDE (cara bermain). Font hanya punya huruf, angka, dan tanda ! ' + , - . / : ?
static func make_guide_popup(ui_scale: int, on_close: Callable) -> Control:
	var w := 328.0
	var p := make_popup(Vector2(w, 188), "GUIDE", "brown", on_close, ui_scale)
	var lines := [
		[35, "HOW TO PLAY", YELLOW, 20],
		[62, "MOVE", YELLOW, 20],
		[75, "ANDROID: ANALOG STICK", CREAM, 28],
		[88, "PC: WASD", CREAM, 28],
		[101, "GOAL", YELLOW, 20],
		[114, "REACH THE END OF THE LEVEL", CREAM, 28],
		[127, "TIP", YELLOW, 20],
		[140, "ROOTS AND TRAPS HIDE IN THE GRASS", CREAM, 28],
		[153, "KEEP MOVING!", CREAM, 28],
	]
	for line in lines:
		p.add_child(label(line[1], Rect2(line[3], line[0], w - 40, 13), line[2], HORIZONTAL_ALIGNMENT_LEFT, true))
	return p


# ---------------------------------------------------------------- latar rumput

# Latar dari tile rumput polos milik game, dengan pinggiran digelapkan (vignette)
static func make_background(ui_scale: int) -> Control:
	var root := Control.new()
	root.name = "Background"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var atlas := AtlasTexture.new()
	atlas.atlas = tex(GRASS_SHEET)
	atlas.region = Rect2(16, 16, 16, 16)             # tile rumput polos (kolom 1, baris 1)
	var tiles := TextureRect.new()
	tiles.name = "Tiles"
	tiles.texture = atlas
	tiles.stretch_mode = TextureRect.STRETCH_TILE
	tiles.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tiles.scale = Vector2(ui_scale, ui_scale)
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tiles)

	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.45, 1.0])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0.5)])
	var vignette_tex := GradientTexture2D.new()
	vignette_tex.gradient = gradient
	vignette_tex.fill = GradientTexture2D.FILL_RADIAL
	vignette_tex.fill_from = Vector2(0.5, 0.5)
	vignette_tex.fill_to = Vector2(1.0, 0.5)
	vignette_tex.width = 128
	vignette_tex.height = 128
	var vignette := TextureRect.new()
	vignette.name = "Vignette"
	vignette.texture = vignette_tex
	vignette.stretch_mode = TextureRect.STRETCH_SCALE
	vignette.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vignette.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(vignette)
	return root


static func layout_background(bg: Control, vp: Vector2, ui_scale: int) -> void:
	bg.size = vp
	(bg.get_node("Tiles") as Control).size = vp / float(ui_scale) + Vector2(1, 1)
	(bg.get_node("Vignette") as Control).size = vp
