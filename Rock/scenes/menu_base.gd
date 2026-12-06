extends Control
## Dasar layar menu ROCK: latar rumput, musik, suara klik, tombol gear, dan popup
## SETTINGS dan GUIDE. Dipakai main_menu.gd dan level_select.gd lewat extends path.
##
## Urutan di _ready milik layar turunan:
##   setup_base()  -> buat isi layar  -> setup_overlay()  -> sambungkan size_changed -> atur posisi

const UI := preload("res://Rock/asset/ui/ui_helpers.gd")
const MENU_BGM_PATH := "res://Rock/asset/audio/bgm/main_menu_audio.ogg"

## Pembesaran gambar UI. Pakai bilangan bulat supaya piksel tetap tajam.
@export var ui_scale: int = 2
## Putar musik latar di layar menu
@export var play_bgm: bool = true
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bgm_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var click_volume_db: float = 0.0

var _bg: Control
var _gear: TextureButton
var _dim: ColorRect
var _settings: Control
var _guide: Control
var _click: AudioStreamPlayer
var _popups: Array[Control] = []


# Latar, suara klik, dan musik. Dipanggil PERTAMA supaya latar ada di belakang isi layar.
func setup_base() -> void:
	_bg = UI.make_background(ui_scale)
	add_child(_bg)
	_click = UI.make_click_player(self)
	_click.volume_db = click_volume_db
	if play_bgm and ResourceLoader.exists("res://bgm_player.gd"):
		var root := get_tree().root
		var menu_bgm := root.get_node_or_null("MenuBGM")
		if menu_bgm == null:
			menu_bgm = Node.new()
			menu_bgm.name = "MenuBGM"
			menu_bgm.set_script(load("res://bgm_player.gd"))
			menu_bgm.set("bgm_path", MENU_BGM_PATH)
			menu_bgm.set("bgm_volume_db", bgm_volume_db)
			root.add_child.call_deferred(menu_bgm)


# Gear, layar gelap, dan popup. Dipanggil TERAKHIR supaya ada di atas isi layar.
func setup_overlay() -> void:
	_gear = UI.texture_button(UI.KIT + "icon_buttons/iconbtn_settings", ui_scale)
	_gear.pressed.connect(open_settings)
	connect_click(_gear)
	add_child(_gear)

	_dim = ColorRect.new()
	_dim.color = UI.DIM
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP     # menahan sentuhan ke belakang popup
	_dim.visible = false
	add_child(_dim)

	_settings = UI.make_settings_popup(ui_scale, close_popups)
	_guide = UI.make_guide_popup(ui_scale, close_popups)
	for p in [_settings, _guide]:
		_connect_buttons_recursive(p)
		_popups.append(p)
		add_child(p)


# Suara klik setiap kali tombol ditekan (aman saat pindah scene)
func connect_click(button: BaseButton) -> void:
	button.pressed.connect(func():
		UI.play_click_sfx(self, click_volume_db)
	)


func _connect_buttons_recursive(node: Node) -> void:
	if node is BaseButton:
		connect_click(node as BaseButton)
	for child in node.get_children():
		_connect_buttons_recursive(child)


func open_settings() -> void:
	_show_popup(_settings)


func open_guide() -> void:
	_show_popup(_guide)


func close_popups() -> void:
	for p in _popups:
		p.visible = false
	_dim.visible = false


func _show_popup(popup: Control) -> void:
	for p in _popups:
		p.visible = (p == popup)
	_dim.visible = true
	layout_base(get_viewport_rect().size)


# Esc menutup popup yang sedang terbuka
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _dim and _dim.visible:
		close_popups()
		get_viewport().set_input_as_handled()


# Atur posisi bagian bersama sesuai ukuran layar saat ini
func layout_base(vp: Vector2) -> void:
	UI.layout_background(_bg, vp, ui_scale)
	_gear.position = Vector2(vp.x - 26.0 * ui_scale - 16.0, 16.0)
	_dim.position = Vector2.ZERO
	_dim.size = vp
	for p in _popups:
		p.position = ((vp - p.size * ui_scale) / 2.0).floor()
