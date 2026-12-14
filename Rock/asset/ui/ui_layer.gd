extends CanvasLayer
## Lapisan UI ROCK: dipasang sekali di main.tscn (anak langsung dari Main).
## Semua tombol, toast, dan popup (SETTINGS, GUIDE, QUIT GAME?, GAME OVER, LEVEL CLEARED)
## sudah tersusun sebagai node nyata di ui_layer.tscn sehingga langsung terlihat di
## preview Godot Editor (klik ikon mata pada popup untuk melihat/menggeser posisinya).

const KIT2 := "res://Rock/asset/ui/ui_kit_part2/"
const GameFlow := preload("res://Rock/scenes/game_flow.gd")
const UI_CLICK_SFX_PATH := "res://Rock/asset/audio/sfx/ui/UI Click.ogg"
const WIN_SFX_PATH    := "res://Rock/asset/audio/sfx/ui/winning.ogg"
const DEFEAT_SFX_PATH := "res://Rock/asset/audio/sfx/ui/defeat.ogg"

## Lama toast CHECKPOINT tetap terlihat (detik)
@export var toast_hold_time: float = 1.6

@export_group("Audio")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var click_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var win_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var defeat_volume_db: float = 0.0

@onready var _toast: TextureRect = $ToastCheckpoint
@onready var _gear: TextureButton = $GearButton
@onready var _dim: ColorRect = $Dim
@onready var _settings: Control = $SettingsPopup
@onready var _music_toggle: TextureButton = $SettingsPopup/MusicToggle
@onready var _guide: Control = $GuidePopup
@onready var _confirm: Control = $ConfirmPopup
@onready var _gameover: Control = $GameOverPopup
@onready var _cleared_popup: Control = $LevelClearedPopup
@onready var _stars_container: Control = $LevelClearedPopup/StarsContainer
@onready var _info_label: Label = $LevelClearedPopup/InfoLabel
@onready var _ability_label: Label = $LevelClearedPopup/AbilityLabel

var _toast_tween: Tween
var _toast_base_y: float = 12.0
var _level_done := false
var _elapsed := 0.0
var _deaths := 0
var _popups: Array[Control] = []
var _ui_click_sfx: AudioStreamPlayer
var _win_sfx: AudioStreamPlayer
var _defeat_sfx: AudioStreamPlayer


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_audio()
	_wire_ui()
	_connect_checkpoints()
	_connect_player()
	_connect_goals.call_deferred()


func _wire_ui() -> void:
	if _toast:
		_toast_base_y = _toast.position.y
		_toast.visible = false

	if _gear:
		_gear.pressed.connect(_play_click_sfx)
		_gear.pressed.connect(open_settings)

	_popups = []
	for p in [_settings, _guide, _confirm, _gameover, _cleared_popup]:
		if p:
			_popups.append(p)
			_connect_click_recursive(p)

	# Pastikan semua popup tertutup saat game mulai (meski user lupa menyembunyikannya di editor)
	_hide_popups()

	# Sambungkan tombol-tombol SettingsPopup
	if _settings:
		var btn_close := _settings.get_node_or_null("BtnClose") as BaseButton
		if btn_close:
			btn_close.pressed.connect(close_settings)
		if _music_toggle:
			var bus_idx := AudioServer.get_bus_index("BGM")
			if bus_idx == -1:
				bus_idx = AudioServer.get_bus_index("Master")
			_music_toggle.button_pressed = not AudioServer.is_bus_mute(bus_idx)
			_music_toggle.toggled.connect(_on_music_toggled)
		var btn_guide := _settings.get_node_or_null("BtnGuide") as BaseButton
		if btn_guide:
			btn_guide.pressed.connect(_open_guide)
		var btn_exit := _settings.get_node_or_null("BtnExit") as BaseButton
		if btn_exit:
			btn_exit.pressed.connect(_on_exit_pressed)

	# Sambungkan tombol GuidePopup
	if _guide:
		var btn_close := _guide.get_node_or_null("BtnClose") as BaseButton
		if btn_close:
			btn_close.pressed.connect(_show_popup.bind(_settings))

	# Sambungkan tombol ConfirmPopup
	if _confirm:
		var btn_yes := _confirm.get_node_or_null("BtnYes") as BaseButton
		if btn_yes:
			btn_yes.pressed.connect(show_game_over)
		var btn_no := _confirm.get_node_or_null("BtnNo") as BaseButton
		if btn_no:
			btn_no.pressed.connect(_show_popup.bind(_settings))

	# Sambungkan tombol GameOverPopup
	if _gameover:
		var btn_retry := _gameover.get_node_or_null("BtnRetry") as BaseButton
		if btn_retry:
			btn_retry.pressed.connect(_on_retry_pressed)
		var btn_back := _gameover.get_node_or_null("BtnBack") as BaseButton
		if btn_back:
			btn_back.pressed.connect(_on_back_to_level_select)
		var btn_exit := _gameover.get_node_or_null("BtnExit") as BaseButton
		if btn_exit:
			btn_exit.pressed.connect(_on_quit_pressed)

	# Sambungkan tombol LevelClearedPopup
	if _cleared_popup:
		var btn_retry := _cleared_popup.get_node_or_null("BtnRetry") as BaseButton
		if btn_retry:
			btn_retry.pressed.connect(_on_retry_pressed)
		var btn_back := _cleared_popup.get_node_or_null("BtnBack") as BaseButton
		if btn_back:
			btn_back.pressed.connect(_on_back_to_level_select)
		var btn_exit := _cleared_popup.get_node_or_null("BtnExit") as BaseButton
		if btn_exit:
			btn_exit.pressed.connect(_on_quit_pressed)


func _connect_click_recursive(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).pressed.connect(_play_click_sfx)
	for child in node.get_children():
		_connect_click_recursive(child)


# Hitung lama bermain (hanya saat game berjalan)
func _process(delta: float) -> void:
	if not get_tree().paused and not _level_done:
		_elapsed += delta


# Esc (untuk pengujian di PC): buka Settings, tutup Settings, atau batal keluar
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if (_gameover and _gameover.visible) or (_cleared_popup and _cleared_popup.visible):
		pass
	elif (_confirm and _confirm.visible) or (_guide and _guide.visible):
		_show_popup(_settings)
	elif _settings and _settings.visible:
		close_settings()
	else:
		open_settings()
	get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- toast checkpoint

func _connect_checkpoints() -> void:
	for n in get_tree().current_scene.find_children("*", "", true, false):
		if n is RuneCheckpoint and not n.activated.is_connected(_on_checkpoint_activated):
			n.activated.connect(_on_checkpoint_activated)


func _on_checkpoint_activated(_checkpoint: RuneCheckpoint) -> void:
	show_checkpoint_toast()


func show_checkpoint_toast() -> void:
	if _toast == null:
		return
	if _toast_tween:
		_toast_tween.kill()

	_toast.position.y = _toast_base_y - 24.0
	_toast.modulate.a = 0.0
	_toast.visible = true

	_toast_tween = create_tween().set_parallel(true)
	_toast_tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	_toast_tween.tween_property(_toast, "position:y", _toast_base_y, 0.25) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.chain().tween_interval(toast_hold_time)
	_toast_tween.chain().tween_property(_toast, "modulate:a", 0.0, 0.3)
	_toast_tween.chain().tween_callback(func(): _toast.visible = false)


# ---------------------------------------------------------------- settings, guide, confirm, game over

func open_settings() -> void:
	_pause_game()
	_show_popup(_settings)


func close_settings() -> void:
	_hide_popups()
	get_tree().paused = false


func _on_music_toggled(is_on: bool) -> void:
	var bus_idx := AudioServer.get_bus_index("BGM")
	if bus_idx == -1:
		bus_idx = AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus_idx, not is_on)


func _open_guide() -> void:
	_show_popup(_guide)


func _on_exit_pressed() -> void:
	_show_popup(_confirm)


func _pause_game() -> void:
	var joystick := get_tree().current_scene.find_child("MobileControls", true, false)
	if joystick and joystick.has_method("reset_joystick"):
		joystick.reset_joystick()
		joystick.set("active_touch", -1)
		joystick.set("mouse_active", false)
	get_tree().paused = true


func show_game_over() -> void:
	_fade_bgm()
	_play_sfx_one_shot(_defeat_sfx)
	_pause_game()
	_show_popup(_gameover)


func _on_retry_pressed() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_back_to_level_select() -> void:
	GameFlow.go_level_select(get_tree())


func _on_quit_pressed() -> void:
	get_tree().quit()


func _show_popup(popup: Control) -> void:
	if popup == null:
		return
	for p in _popups:
		p.visible = (p == popup)
	if _dim:
		_dim.visible = true


func _hide_popups() -> void:
	for p in _popups:
		p.visible = false
	if _dim:
		_dim.visible = false


# ---------------------------------------------------------------- level cleared

func _connect_goals() -> void:
	for goal in get_tree().get_nodes_in_group("goal"):
		if goal.has_signal("reached") and not goal.reached.is_connected(show_level_cleared):
			goal.reached.connect(show_level_cleared)
	for boss in get_tree().get_nodes_in_group("boss"):
		if boss.has_signal("defeated") and not boss.defeated.is_connected(_on_boss_defeated):
			boss.defeated.connect(_on_boss_defeated)


func _on_boss_defeated() -> void:
	if _level_done:
		return
	var player := get_tree().current_scene.find_child("player", true, false)
	if player:
		if player.has_method("stop_walk_sfx"):
			player.stop_walk_sfx()
		player.set_physics_process(false)
		player.set("velocity", Vector2.ZERO)
		player.set("grace", 99999.0)
	await get_tree().create_timer(0.45).timeout
	show_level_cleared()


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
	if _info_label:
		_info_label.text = "TIME %s   DEATHS %d" % [_format_time(_elapsed), _deaths]
	if _ability_label:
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


func _show_stars(count: int) -> void:
	if _stars_container == null:
		return
	var star_full := load(KIT2 + "stars/star_big_full.png") as Texture2D
	var star_empty := load(KIT2 + "stars/star_big_empty.png") as Texture2D
	var children := _stars_container.get_children()
	for i in children.size():
		var s := children[i] as TextureRect
		if s:
			s.texture = star_full if i < count else star_empty


func _format_time(seconds: float) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), int(seconds) % 60]


# ---------------------------------------------------------------- audio

func _build_audio() -> void:
	var sfx_bus := &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"

	_ui_click_sfx = AudioStreamPlayer.new()
	_ui_click_sfx.name = "UIClickSfx"
	if ResourceLoader.exists(UI_CLICK_SFX_PATH):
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


func _fade_bgm() -> void:
	var bgm := get_tree().root.find_child("BGM", true, false)
	if bgm and bgm.has_method("fade_out"):
		bgm.fade_out()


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
