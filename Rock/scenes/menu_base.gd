extends Control
## Dasar layar menu ROCK: latar rumput, musik, suara klik, tombol gear, dan popup
## SETTINGS dan GUIDE. Semua node UI sudah dibuat di scene (.tscn) agar tampil di
## preview Godot Editor dan posisinya bebas diatur manual tanpa ditimpa script.

const UI := preload("res://Rock/asset/ui/ui_helpers.gd")
const MENU_BGM_PATH := "res://Rock/asset/audio/bgm/main_menu_audio.ogg"

## Putar musik latar di layar menu
@export var play_bgm: bool = true
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var bgm_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var click_volume_db: float = 0.0

var _gear: TextureButton
var _dim: ColorRect
var _settings: Control
var _guide: Control
var _click: AudioStreamPlayer
var _popups: Array[Control] = []


func setup_base() -> void:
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


func setup_overlay() -> void:
	_gear = get_node_or_null("GearButton") as TextureButton
	if _gear:
		_gear.pressed.connect(open_settings)
		connect_click(_gear)

	_dim = get_node_or_null("Dim") as ColorRect
	if _dim:
		_dim.visible = false

	_settings = get_node_or_null("SettingsPopup") as Control
	if _settings:
		_settings.visible = false
		var close_s := _settings.get_node_or_null("BtnClose") as BaseButton
		if close_s:
			close_s.pressed.connect(close_popups)
		var toggle := _settings.get_node_or_null("MusicToggle") as TextureButton
		if toggle:
			toggle.button_pressed = UI.music_enabled()
			toggle.toggled.connect(UI.set_music_enabled)
		_connect_buttons_recursive(_settings)
		_popups.append(_settings)

	_guide = get_node_or_null("GuidePopup") as Control
	if _guide:
		_guide.visible = false
		var close_g := _guide.get_node_or_null("BtnClose") as BaseButton
		if close_g:
			close_g.pressed.connect(close_popups)
		_connect_buttons_recursive(_guide)
		_popups.append(_guide)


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
	if _settings:
		_show_popup(_settings)


func open_guide() -> void:
	if _guide:
		_show_popup(_guide)


func close_popups() -> void:
	for p in _popups:
		p.visible = false
	if _dim:
		_dim.visible = false


func _show_popup(popup: Control) -> void:
	for p in _popups:
		p.visible = (p == popup)
	if _dim:
		_dim.visible = true


# Esc menutup popup yang sedang terbuka
func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and _dim and _dim.visible:
		close_popups()
		get_viewport().set_input_as_handled()
