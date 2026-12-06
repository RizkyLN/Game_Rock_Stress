extends CanvasLayer
## Lapisan UI ROCK: dipasang sekali di main.tscn (anak langsung dari Main).
## Isi saat ini: toast "CHECKPOINT", tombol gear, popup SETTINGS, konfirmasi keluar, GAME OVER,
## LEVEL CLEARED (muncul saat Rock menyentuh node Goal), dan GUIDE (dibuka dari Settings).
## Alur: gear -> SETTINGS -> EXIT -> "QUIT GAME?" -> YES -> GAME OVER -> RETRY (ulang level) atau EXIT.
##
## Semua gambar UI dirancang untuk skala 2x (pratinjau 960x540 = 480x270 x 2).
## Popup disusun dalam koordinat asli gambar, lalu dibesarkan lewat ui_scale.

const KIT := "res://Rock/asset/ui/ui_kit/"
const KIT2 := "res://Rock/asset/ui/ui_kit_part2/"
const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const UI_CLICK_SFX_PATH := "res://Rock/asset/audio/sfx/ui/UI Click.ogg"
const WIN_SFX_PATH    := "res://Rock/asset/audio/sfx/ui/winning.ogg"
const DEFEAT_SFX_PATH := "res://Rock/asset/audio/sfx/ui/defeat.ogg"

const CREAM := Color("f4eedc")      # warna teks
const DIVIDER := Color("2a1a10")    # garis pemisah
const DIM := Color(0, 0, 0, 0.55)   # layar digelapkan saat popup terbuka

## Pembesaran gambar UI. Pakai bilangan bulat supaya piksel tetap tajam.
@export var ui_scale: int = 2
## Jarak toast dari tepi atas layar (piksel)
@export var toast_margin: float = 12.0
## Lama toast tetap terlihat (detik)
@export var toast_hold_time: float = 1.6

@export_group("Audio")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var click_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var win_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var defeat_volume_db: float = 0.0

var _font: Font
var _toast: TextureRect
var _toast_tween: Tween
var _gear: TextureButton
var _dim: ColorRect
var _settings: Control
var _music_toggle: TextureButton
var _confirm: Control
var _gameover: Control
var _font_small: Font
var _guide: Control
var _cleared_popup: Control
var _info_label: Label
var _ability_label: Label
var _stars_container: Control
var _level_done := false          # true setelah Rock mencapai Goal
var _elapsed := 0.0               # lama bermain (detik), tidak dihitung saat dijeda
var _deaths := 0                  # jumlah Rock mati
var _popups: Array[Control] = []     # semua popup, hanya satu yang tampil sekaligus
var _ui_click_sfx: AudioStreamPlayer
var _win_sfx: AudioStreamPlayer
var _defeat_sfx: AudioStreamPlayer


func _ready() -> void:
	layer = 10                                  # di atas joystick
	process_mode = Node.PROCESS_MODE_ALWAYS     # tetap jalan saat game dijeda
	_font = load(KIT + "font/pixel_font_2x.fnt")
	_font_small = load(KIT + "font/pixel_font_1x.fnt")
	_build_audio()
	_build_toast()
	_build_gear()
	_build_dim()
	_build_settings()
	_build_guide()
	_build_confirm()
	_build_gameover()
	_build_cleared()
	_connect_checkpoints()
	_connect_player()
	_connect_goals.call_deferred()
	get_viewport().size_changed.connect(_layout)
	_layout()


# Hitung lama bermain (hanya saat game berjalan)
func _process(delta: float) -> void:
	if not get_tree().paused and not _level_done:
		_elapsed += delta


# Esc (untuk pengujian di PC): buka Settings, tutup Settings, atau batal keluar
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if _gameover.visible or _cleared_popup.visible:
		pass                                   # Game Over dan Level Cleared hanya ditutup lewat tombolnya
	elif _confirm.visible or _guide.visible:
		_show_popup(_settings)
	elif _settings.visible:
		close_settings()
	else:
		open_settings()
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- toast checkpoint

func _build_toast() -> void:
	var tex: Texture2D = load(KIT2 + "toast/toast_checkpoint.png")
	_toast = TextureRect.new()
	_toast.texture = tex
	_toast.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE      # tidak menghalangi sentuhan joystick
	_toast.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_toast.stretch_mode = TextureRect.STRETCH_SCALE
	_toast.custom_minimum_size = Vector2(tex.get_size()) * ui_scale
	_toast.size = _toast.custom_minimum_size
	_toast.visible = false
	add_child(_toast)


# Sambungkan semua rune checkpoint yang ada di level
func _connect_checkpoints() -> void:
	for n in get_tree().current_scene.find_children("*", "", true, false):
		if n is RuneCheckpoint and not n.activated.is_connected(_on_checkpoint_activated):
			n.activated.connect(_on_checkpoint_activated)


func _on_checkpoint_activated(_checkpoint: RuneCheckpoint) -> void:
	show_checkpoint_toast()


# Toast turun dari atas, bertahan sebentar, lalu memudar
func show_checkpoint_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()                      # toast baru menggantikan yang sedang tampil

	var viewport_size := get_viewport().get_visible_rect().size
	var x := (viewport_size.x - _toast.size.x) / 2.0
	_toast.position = Vector2(x, toast_margin - 24.0)
	_toast.modulate.a = 0.0
	_toast.visible = true

	_toast_tween = create_tween().set_parallel(true)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_property(_toast, "position:y", toast_margin, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(toast_hold_time)
	_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.3)
	_toast_tween.chain().tween_callback(func(): _toast.visible = false)


# ---------------------------------------------------------------- gear, dim, settings

func _build_gear() -> void:
	_gear = TextureButton.new()
	_gear.texture_normal = _tex(KIT + "icon_buttons/iconbtn_settings_normal.png")
	_gear.texture_hover = _tex(KIT + "icon_buttons/iconbtn_settings_hover.png")
	_gear.texture_pressed = _tex(KIT + "icon_buttons/iconbtn_settings_pressed.png")
	_gear.focus_mode = Control.FOCUS_NONE
	_gear.scale = Vector2(ui_scale, ui_scale)
	_gear.pressed.connect(_play_click_sfx)
	_gear.pressed.connect(open_settings)
	add_child(_gear)


func _build_dim() -> void:
	_dim = ColorRect.new()
	_dim.color = DIM
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP           # menahan sentuhan ke belakang popup
	_dim.visible = false
	add_child(_dim)


func _build_settings() -> void:
	var w := 212.0
	_settings = _make_popup(Vector2(w, 172), "SETTINGS", "brown", close_settings)

	# Baris musik: ikon, tulisan, dan toggle
	_settings.add_child(_icon(_tex(KIT + "icons/icon_music_12.png"), Vector2(18, 44)))
	_settings.add_child(_label("MUSIC", Rect2(37, 40, 100, 20), CREAM, HORIZONTAL_ALIGNMENT_LEFT))

	_music_toggle = TextureButton.new()
	_music_toggle.toggle_mode = true
	_music_toggle.button_pressed = true          # musik menyala secara bawaan
	_music_toggle.texture_normal = _tex(KIT + "toggle/toggle_off.png")
	_music_toggle.texture_pressed = _tex(KIT + "toggle/toggle_on.png")
	_music_toggle.focus_mode = Control.FOCUS_NONE
	_music_toggle.position = Vector2(w - 19 - 44, 39)
	_music_toggle.pressed.connect(_play_click_sfx)
	_music_toggle.toggled.connect(_on_music_toggled)
	_settings.add_child(_music_toggle)

	# Garis pemisah
	var line := ColorRect.new()
	line.color = DIVIDER
	line.position = Vector2(14, 74)
	line.size = Vector2(w - 28, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_settings.add_child(line)

	# Tombol GUIDE membuka cara bermain. Tombol MENU sengaja belum dibuat (belum ada Main Menu).
	var guide_button := _button("neutral", "GUIDE", _tex(KIT + "icons/icon_guide_12.png"), Rect2(20, 90, w - 40, 28))
	guide_button.pressed.connect(_open_guide)
	_settings.add_child(guide_button)

	var exit_button := _button("danger", "EXIT", _tex(KIT + "icons/icon_exit_12.png"), Rect2(20, 126, w - 40, 28))
	exit_button.pressed.connect(_on_exit_pressed)
	_settings.add_child(exit_button)

	_register(_settings)


func open_settings() -> void:
	_pause_game()
	_show_popup(_settings)


func close_settings() -> void:
	_hide_popups()
	get_tree().paused = false


func _on_music_toggled(is_on: bool) -> void:
	_play_click_sfx()
	# Mematikan bus BGM (atau Master jika bus BGM belum ada).
	var bus_idx := AudioServer.get_bus_index("BGM")
	if bus_idx == -1:
		bus_idx = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus_idx, not is_on)


func _on_exit_pressed() -> void:
	_show_popup(_confirm)


# Jeda game dan reset joystick, supaya Rock tidak berjalan sendiri setelah game dilanjutkan
func _pause_game() -> void:
	var joystick := get_tree().current_scene.find_child("MobileControls", true, false)
	if joystick and joystick.has_method("reset_joystick"):
		joystick.reset_joystick()
		joystick.set("active_touch", -1)
		joystick.set("mouse_active", false)
	get_tree().paused = true


# Letakkan elemen sesuai ukuran layar saat ini
func _layout() -> void:
	var vp := get_viewport().get_visible_rect().size
	_gear.position = Vector2(vp.x - 26.0 * ui_scale - 16.0, 16.0)
	_dim.position = Vector2.ZERO
	_dim.size = vp
	for popup in _popups:
		_center(popup, vp)


func _center(popup: Control, vp: Vector2) -> void:
	popup.position = ((vp - popup.size * ui_scale) / 2.0).floor()


# ---------------------------------------------------------------- guide

func _build_guide() -> void:
	var w := 328.0
	# Tombol X di header kembali ke Settings, karena Guide dibuka dari sana
	_guide = _make_popup(Vector2(w, 188), "GUIDE", "brown", _show_popup.bind(_settings))

	# Isi panduan. Font hanya punya huruf, angka, dan tanda ! ' + , - . / : ?
	# (tanpa tanda kurung), jadi tulis dalam huruf kapital tanpa tanda lain.
	var yellow := Color("f2d36b")
	var lines := [
		[35, "HOW TO PLAY", yellow, 20],
		[62, "MOVE", yellow, 20],
		[75, "ANDROID: ANALOG STICK", CREAM, 28],
		[88, "PC: WASD", CREAM, 28],
		[101, "GOAL", yellow, 20],
		[114, "REACH THE END OF THE LEVEL", CREAM, 28],
		[127, "TIP", yellow, 20],
		[140, "ROOTS AND TRAPS HIDE IN THE GRASS", CREAM, 28],
		[153, "KEEP MOVING!", CREAM, 28],
	]
	for line in lines:
		_guide.add_child(_label(line[1], Rect2(line[3], line[0], w - 40, 13), line[2], HORIZONTAL_ALIGNMENT_LEFT, true))

	_register(_guide)


func _open_guide() -> void:
	_show_popup(_guide)


# ---------------------------------------------------------------- konfirmasi keluar, game over

func _build_confirm() -> void:
	var w := 200.0
	_confirm = _make_popup(Vector2(w, 109), "QUIT GAME?", "red")
	_confirm.add_child(_label("LEAVE THE GAME?", Rect2(0, 36, w, 14), CREAM, HORIZONTAL_ALIGNMENT_CENTER, true))
	_confirm.add_child(_label("PROGRESS WILL BE LOST", Rect2(0, 50, w, 14), Color("8b7f6e"), HORIZONTAL_ALIGNMENT_CENTER, true))

	var yes_button := _button("danger", "YES", _tex(KIT + "icons/icon_check_12.png"), Rect2(15, 72, 82, 28))
	yes_button.pressed.connect(show_game_over)
	_confirm.add_child(yes_button)

	var no_button := _button("neutral", "NO", _tex(KIT + "icons/icon_close_12.png"), Rect2(103, 72, 82, 28))
	no_button.pressed.connect(_show_popup.bind(_settings))      # batal: kembali ke Settings
	_confirm.add_child(no_button)

	_register(_confirm)


func _build_gameover() -> void:
	var w := 228.0
	_gameover = _make_popup(Vector2(w, 195), "GAME OVER", "red")

	# Gambar batu retak di atas alas gelap
	var backing := ColorRect.new()
	backing.color = Color("2e1d14")
	backing.position = Vector2((w - 76) / 2.0, 34)
	backing.size = Vector2(76, 62)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameover.add_child(backing)
	var rock := _tex(KIT2 + "popups_art/gameover_rock_cracked.png")
	_gameover.add_child(_icon(rock, backing.position + (backing.size - rock.get_size()) / 2.0))

	_gameover.add_child(_label("TRY AGAIN?", Rect2(0, 101, w, 14), Color("f2d36b"), HORIZONTAL_ALIGNMENT_CENTER, true))

	var retry_button := _button("primary", "RETRY", _tex(KIT2 + "icons/icon_retry_12.png"), Rect2(19, 121, w - 38, 28))
	retry_button.pressed.connect(_on_retry_pressed)
	_gameover.add_child(retry_button)

	# Tombol MENU belum dibuat (belum ada Main Menu), jadi EXIT memakai lebar penuh
	var exit_button := _button("danger", "EXIT", _tex(KIT + "icons/icon_exit_12.png"), Rect2(19, 157, w - 38, 28))
	exit_button.pressed.connect(_on_quit_pressed)
	_gameover.add_child(exit_button)

	_register(_gameover)


func show_game_over() -> void:
	_fade_bgm()
	_play_sfx_one_shot(_defeat_sfx)
	_pause_game()
	_show_popup(_gameover)


# Ulangi level dari awal: checkpoint, jebakan, dan posisi Rock kembali ke keadaan awal
func _on_retry_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


# Tutup aplikasi
func _on_quit_pressed() -> void:
	get_tree().quit()


# Tampilkan satu popup (yang lain disembunyikan) di atas layar yang digelapkan
func _show_popup(popup: Control) -> void:
	for p in _popups:
		p.visible = (p == popup)
	_dim.visible = true
	_layout()


func _hide_popups() -> void:
	for p in _popups:
		p.visible = false
	_dim.visible = false


func _register(popup: Control) -> void:
	_popups.append(popup)
	add_child(popup)


# ---------------------------------------------------------------- level cleared

func _build_cleared() -> void:
	var w := 228.0
	_cleared_popup = _make_popup(Vector2(w, 192), "LEVEL CLEARED", "green")

	# Baris bintang (3 bintang, diisi saat popup tampil)
	_stars_container = Control.new()
	_stars_container.size = Vector2(w, 32)
	_stars_container.position = Vector2(0, 32)
	_stars_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cleared_popup.add_child(_stars_container)

	# Waktu dan jumlah mati diisi saat popup muncul
	_info_label = _label("", Rect2(0, 68, w, 14), Color("f2d36b"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_cleared_popup.add_child(_info_label)
	_ability_label = _label("", Rect2(0, 86, w, 14), Color("5fe6e0"), HORIZONTAL_ALIGNMENT_CENTER, true)
	_cleared_popup.add_child(_ability_label)

	var line := ColorRect.new()
	line.color = DIVIDER
	line.position = Vector2(14, 106)
	line.size = Vector2(w - 28, 1)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cleared_popup.add_child(line)

	var retry_button := _button("primary", "RETRY", _tex(KIT2 + "icons/icon_retry_12.png"), Rect2(19, 116, w - 38, 28))
	retry_button.pressed.connect(_on_retry_pressed)
	_cleared_popup.add_child(retry_button)

	var exit_button := _button("danger", "EXIT", _tex(KIT + "icons/icon_exit_12.png"), Rect2(19, 152, w - 38, 28))
	exit_button.pressed.connect(_on_quit_pressed)
	_cleared_popup.add_child(exit_button)

	_register(_cleared_popup)


# Sambungkan semua Goal di level (Goal mendaftar ke group "goal")
func _connect_goals() -> void:
	for goal in get_tree().get_nodes_in_group("goal"):
		if goal.has_signal("reached") and not goal.reached.is_connected(show_level_cleared):
			goal.reached.connect(show_level_cleared)


# Hitung berapa kali Rock mati
func _connect_player() -> void:
	var player := get_tree().current_scene.find_child("player", true, false)
	if player and player.has_signal("died"):
		player.died.connect(_on_player_died)
	else:
		push_warning("ui_layer: Rock tidak punya sinyal 'died', jumlah mati tidak dihitung")


func _on_player_died() -> void:
	if not _level_done:
		_deaths += 1


func show_level_cleared() -> void:
	if _level_done:
		return
	_level_done = true
	var stars := GameFlow.calculate_stars(_deaths)
	GameFlow.mark_cleared(GameFlow.current_level, stars)
	_info_label.text = "TIME %s   DEATHS %d" % [_format_time(_elapsed), _deaths]
	if GameFlow.new_power == "earth_cycle":
		_ability_label.text = "NEW ABILITY: EARTH CYCLE"
		GameFlow.new_power = ""
	else:
		_ability_label.text = ""
	_show_stars(stars)
	_fade_bgm()
	_play_sfx_one_shot(_win_sfx)
	_pause_game()
	_show_popup(_cleared_popup)


## Tampilkan bintang di popup LEVEL CLEARED
func _show_stars(count: int) -> void:
	# Hapus bintang lama
	for c in _stars_container.get_children():
		c.queue_free()
	var star_full: Texture2D = _tex(KIT2 + "stars/star_big_full.png")
	var star_empty: Texture2D = _tex(KIT2 + "stars/star_big_empty.png")
	var sw := star_full.get_width()
	var gap := 4.0
	var total_w := sw * 3.0 + gap * 2.0
	var start_x := (_stars_container.size.x - total_w) * 0.5
	for i in 3:
		var s := TextureRect.new()
		s.texture = star_full if i < count else star_empty
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.position = Vector2(start_x + i * (sw + gap), 0)
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stars_container.add_child(s)


func _format_time(seconds: float) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), int(seconds) % 60]


# ---------------------------------------------------------------- bahan pembuat popup

# Panel popup dengan header berwarna ("brown", "red", atau "green") dan judul.
# Kalau on_close diisi, ada tombol X merah di pojok kanan header.
func _make_popup(psize: Vector2, title: String, header: String, on_close: Callable = Callable()) -> Control:
	var root := Control.new()
	root.size = psize
	root.scale = Vector2(ui_scale, ui_scale)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false

	root.add_child(_nine(_tex(KIT + "panels/panel_popup.png"), Rect2(Vector2.ZERO, psize), 5))
	var header_rect := Rect2(3, 3, psize.x - 6, 22)
	root.add_child(_nine(_tex(KIT2 + "panels/panel_header_%s.png" % header), header_rect, 4))
	root.add_child(_label(title, header_rect))

	if on_close.is_valid():
		var close_button := _button("danger", "", _tex(KIT + "icons/icon_close_12.png"), Rect2(psize.x - 23, 4, 19, 19))
		close_button.pressed.connect(on_close)
		root.add_child(close_button)
	return root


func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D


# Gambar yang bisa direnggangkan tanpa merusak tepinya (9-slice)
func _nine(tex: Texture2D, rect: Rect2, margin: int) -> NinePatchRect:
	var n := NinePatchRect.new()
	n.texture = tex
	n.patch_margin_left = margin
	n.patch_margin_top = margin
	n.patch_margin_right = margin
	n.patch_margin_bottom = margin
	n.position = rect.position
	n.size = rect.size
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return n


func _icon(tex: Texture2D, pos: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.position = pos
	r.size = tex.get_size()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


# small = true memakai font kecil 1x (untuk teks keterangan), selain itu font besar 2x
func _label(text: String, rect: Rect2, color: Color = CREAM, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_CENTER, small: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.clip_text = true      # ukuran label tetap, tidak membesar mengikuti panjang teks
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _font_small if small else _font)
	l.add_theme_font_size_override("font_size", 8 if small else 16)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

# Tombol dari gambar polos kit ("primary", "neutral", atau "danger") + teks + ikon
func _button(kind: String, text: String, icon: Texture2D, rect: Rect2) -> Button:
	var b := Button.new()
	b.position = rect.position
	b.size = rect.size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(_play_click_sfx)
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, _button_style(KIT + "buttons/btn_%s_%s.png" % [kind, state]))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	# Wadah untuk menyatukan ikon & teks berdampingan di tengah tombol
	var box := HBoxContainer.new()
	box.position = Vector2(2, 0)
	box.size = Vector2(rect.size.x - 4, rect.size.y - 2)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)

	if icon:
		var icon_rect := TextureRect.new()
		icon_rect.texture = icon
		icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(icon_rect)

	if text != "":
		var lbl := Label.new()
		lbl.text = text
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.add_theme_font_override("font", _font)
		lbl.add_theme_font_size_override("font_size", 16)
		lbl.add_theme_color_override("font_color", CREAM)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(lbl)

	return b


func _button_style(path: String) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _tex(path)
	sb.texture_margin_left = 4
	sb.texture_margin_right = 4
	sb.texture_margin_top = 4
	sb.texture_margin_bottom = 6
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	sb.content_margin_top = 0
	sb.content_margin_bottom = 2
	return sb


func _build_audio() -> void:
	var sfx_bus := &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"

	_ui_click_sfx = AudioStreamPlayer.new()
	_ui_click_sfx.name = "UIClickSfx"
	_ui_click_sfx.stream = load(UI_CLICK_SFX_PATH) as AudioStream
	_ui_click_sfx.bus = sfx_bus
	_ui_click_sfx.volume_db = click_volume_db
	_ui_click_sfx.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_ui_click_sfx)

	_win_sfx = _make_stinger("WinSfx", WIN_SFX_PATH, sfx_bus, win_volume_db)
	_defeat_sfx = _make_stinger("DefeatSfx", DEFEAT_SFX_PATH, sfx_bus, defeat_volume_db)


func _make_stinger(node_name: String, path: String, bus: StringName, vol_db: float = 0.0) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus
	p.volume_db = vol_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	if ResourceLoader.exists(path):
		p.stream = load(path) as AudioStream
	add_child(p)
	return p


## Minta BGMPlayer (node "BGM" di Main) untuk fade out.
func _fade_bgm() -> void:
	var bgm := get_tree().root.find_child("BGM", true, false)
	if bgm and bgm.has_method("fade_out"):
		bgm.fade_out()


## Putar sfx satu kali (tidak diulang), aman terhadap is_inside_tree.
func _play_sfx_one_shot(p: AudioStreamPlayer) -> void:
	if p and p.is_inside_tree() and p.stream:
		p.play()


func _play_click_sfx() -> void:
	if not is_inside_tree() or _ui_click_sfx == null or _ui_click_sfx.stream == null:
		return
	var root := get_tree().root
	if not is_instance_valid(root):
		return
	var p := AudioStreamPlayer.new()
	p.stream = _ui_click_sfx.stream
	p.bus = _ui_click_sfx.bus
	p.volume_db = click_volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.finished.connect(p.queue_free)
	root.add_child(p)
	if p.is_inside_tree():
		p.play()
