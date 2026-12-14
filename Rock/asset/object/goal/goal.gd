@tool
extends Area2D
## Tujuan level. Urutan saat Rock menyentuh Goal:
##   1. Rock berhenti (tidak bisa digerakkan dan tidak bisa mati) lalu bergeser ke node "RockPoint"
##      (kalau tidak ada node itu, ke tengah area Goal).
##   2. Empat rune menyala berurutan (kalau ada node berawalan "Glow").
##   3. Setelah SEMUA rune menyala, scroll menghilang (kalau ada node "Scroll").
##   4. Jeda singkat, lalu sinyal "reached" -> popup LEVEL CLEARED (diurus ui_layer.gd,
##      yang mendengarkan semua node di group "goal").
##
## Goal polos (goal.tscn) tidak punya gambar, jadi langkah 2 dan 3 dilewati.
## goal_plaza.tscn memakai script yang sama dengan tambahan plaza, rune, dan scroll.
## "Scroll" harus AnimatedSprite2D dengan animasi "idle" dan "vanish".

signal reached
const GameFlow := preload("res://Rock/scenes/game_flow.gd")

## Jari-jari area tujuan (piksel)
@export var radius: float = 24.0:
	set(v):
		radius = v
		_apply_radius()
		queue_redraw()

## Jeda tambahan setelah semua efek selesai sebelum popup muncul (detik). 0 = langsung.
@export var effect_time: float = 0.0

@export_group("Rock")
## Rock dihentikan di Goal selama efek berjalan. Matikan kalau Rock tidak perlu dihentikan.
@export var freeze_player: bool = true
## Lama Rock bergeser ke tengah Goal (detik)
@export var center_time: float = 0.35

@export_group("Rune altar")
## Jeda antar simbol saat menyala berurutan (detik). 0 = semua serentak.
@export var rune_stagger: float = 0.1
## Lama tiap kedipan awal simbol (detik)
@export var rune_flicker_time: float = 0.08
## Lama simbol naik dari padam sampai menyala penuh (detik)
@export var rune_fade_time: float = 0.4

@export_group("Scroll")
## Kecepatan animasi scroll melayang. 1.0 normal, 0.5 setengah, 2.0 dua kali lebih cepat.
@export var scroll_idle_speed: float = 1.0
## Lama animasi scroll menghilang (detik). Bawaan aset: 1.0
@export var scroll_vanish_time: float = 1.0
## Scroll harus "dibaca" dulu (tekan interact) sebelum menghilang dan level selesai
@export var require_reading: bool = true
## Lama menahan tombol interact sampai scroll terbaca (detik)
@export var hold_time: float = 1.2
## Kecepatan cincin mundur saat tombol dilepas (kali lipat kecepatan mengisi)
@export var hold_release_speed: float = 2.0
## Tombol sentuh di layar (untuk HP). Di PC tidak muncul; centang ini untuk menguji dengan mouse.
@export var always_show_touch_button: bool = false
@export var touch_button_size: float = 120.0
@export var touch_button_margin: float = 40.0

const TOUCH_BTN_NORMAL := preload("res://Rock/asset/ui/ui_kit_part2/toast/touch_interact_normal.png")
const TOUCH_BTN_PRESSED := preload("res://Rock/asset/ui/ui_kit_part2/toast/touch_interact_pressed.png")
@export_group("Cerita")
## Teks ingatan pada scroll. Belum dipakai game, disiapkan untuk nanti.
@export_multiline var memory_text: String = ""
## Nama yang tampil di tab dialog ingatan
@export var memory_speaker: String = "SCROLL"
## Tema kotak dialog: "guide" atau "goddess"
@export_enum("guide", "goddess") var memory_theme: String = "guide"
## DEBUG: centang supaya dialog ingatan dan baris NEW ABILITY muncul setiap kali
## (walau kekuatan sudah dimiliki). Matikan lagi sebelum presentasi.
@export var always_show_memory: bool = false
## (Opsional) Potret sendiri untuk dialog ingatan. Kosongkan untuk potret bawaan tema.
@export_file("*.png") var memory_portrait: String = ""
@export var memory_portrait_frames: int = 1

@export_group("Audio")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var rune_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var scroll_vanish_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var scroll_charge_volume_db: float = -2.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var scroll_absorb_volume_db: float = 0.0

const RUNE_SFX_PATHS := [
	"res://Rock/asset/audio/sfx/objects/rune_goal/forceField_000.ogg",
	"res://Rock/asset/audio/sfx/objects/rune_goal/forceField_001.ogg",
	"res://Rock/asset/audio/sfx/objects/rune_goal/forceField_002.ogg",
	"res://Rock/asset/audio/sfx/objects/rune_goal/forceField_003.ogg",
	"res://Rock/asset/audio/sfx/objects/rune_goal/forceField_004.ogg",
]
const SCROLL_VANISH_SFX_PATH := "res://Rock/asset/audio/sfx/objects/scroll/Scroll Disappear.ogg"
const SCROLL_CHARGE_SFX_PATH := "res://Rock/asset/audio/sfx/objects/scroll/scroll_charge_loop.ogg"
const SCROLL_ABSORB_SFX_PATH := "res://Rock/asset/audio/sfx/objects/scroll/scroll_absorb.ogg"

var _reached := false
var _glows: Array[Sprite2D] = []
var _scroll: AnimatedSprite2D
var _rune_streams: Array[AudioStream] = []
var _scroll_vanish_stream: AudioStream
var _charge_sfx: AudioStreamPlayer
var _absorb_stream: AudioStream
var _prompt: AnimatedSprite2D
var _hold_ring: AnimatedSprite2D
var _hold_progress := 0.0
var _touch_layer: CanvasLayer
var _touch_btn: TextureRect
var _touch_finger := -1   # -1 = tidak ada jari, -2 = mouse
var _scroll_glow: AnimatedSprite2D
var _absorb_burst: AnimatedSprite2D
var _rock: Node2D


func _ready() -> void:
	_apply_radius()
	if Engine.is_editor_hint():
		return
	add_to_group("goal")

	for c in get_children():
		if c is Sprite2D and c.name.begins_with("Glow"):
			c.modulate.a = 0.0                  # simbol padam sampai Goal tercapai
			_glows.append(c as Sprite2D)

	_scroll = get_node_or_null("Scroll") as AnimatedSprite2D
	if _scroll:
		_scroll.speed_scale = scroll_idle_speed
		_scroll.play("idle")
	_prompt = get_node_or_null("InteractPrompt") as AnimatedSprite2D
	if _prompt:
		_prompt.visible = false
	_hold_ring = get_node_or_null("HoldRing") as AnimatedSprite2D
	if _hold_ring:
		_hold_ring.visible = false
		_hold_ring.animation = &"hold"
		_hold_ring.stop()
		_hold_ring.frame = 0 
		_build_touch_button()
	_scroll_glow = get_node_or_null("ScrollGlow") as AnimatedSprite2D
	if _scroll_glow:
		_scroll_glow.visible = false
	_absorb_burst = get_node_or_null("AbsorbBurst") as AnimatedSprite2D
	if _absorb_burst:
		_absorb_burst.visible = false

	for path in RUNE_SFX_PATHS:
		var stream := load(path) as AudioStream
		if stream:
			_rune_streams.append(stream)
	_scroll_vanish_stream = load(SCROLL_VANISH_SFX_PATH) as AudioStream
	if ResourceLoader.exists(SCROLL_ABSORB_SFX_PATH):
		_absorb_stream = load(SCROLL_ABSORB_SFX_PATH) as AudioStream
	if ResourceLoader.exists(SCROLL_CHARGE_SFX_PATH):
		_charge_sfx = AudioStreamPlayer.new()
		_charge_sfx.name = "ScrollChargeSfx"
		_charge_sfx.stream = load(SCROLL_CHARGE_SFX_PATH) as AudioStream
		_charge_sfx.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
		_charge_sfx.volume_db = scroll_charge_volume_db
		add_child(_charge_sfx)


func _apply_radius() -> void:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs and cs.shape is CircleShape2D:
		(cs.shape as CircleShape2D).radius = radius


# Titik tengah area sentuh Goal (posisi CollisionShape2D), dalam koordinat Goal
func _center_local() -> Vector2:
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	return cs.position if cs else Vector2.ZERO


# Titik tempat Rock berhenti: node "RockPoint" kalau ada, kalau tidak tengah area sentuh
func _rock_point_local() -> Vector2:
	var marker := get_node_or_null("RockPoint") as Node2D
	return marker.position if marker else _center_local()


# Penanda hijau hanya di editor
func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var center := _center_local()
	draw_circle(center, radius, Color(0.3, 0.9, 0.4, 0.25))
	draw_arc(center, radius, 0.0, TAU, 32, Color(0.3, 0.9, 0.4, 0.8), 1.0)


func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint() or _reached:
		return
	for body in get_overlapping_bodies():
		if body.has_method("can_be_hit") and body.can_be_hit():
			_run_sequence(body)
			return


func _run_sequence(body: Node2D) -> void:
	_rock = body
	_reached = true

	# 1. Rock berhenti dan bergeser ke tengah
	if freeze_player:
		await _freeze_and_center(body)

	# 2. Semua rune menyala berurutan, tunggu sampai yang terakhir selesai
	if not _glows.is_empty():
		_play_runes()
		await get_tree().create_timer(_rune_total_time()).timeout

	# 3. Rock membaca scroll (menunggu pemain), baru scroll menghilang
	if _scroll:
		if require_reading:
			await _wait_for_reading()
			_play_absorb_burst()      # tidak di-await: berjalan bersamaan dengan scroll menghilang
		await _play_scroll_vanish()
		if _scroll_glow:
			_scroll_glow.visible = false
		await _wait_absorb_burst()
		if require_reading:
			_grant_earth_cycle()
			await _show_memory()

	# 4. Jeda singkat lalu popup
	if effect_time > 0.0:
		await get_tree().create_timer(effect_time).timeout
	reached.emit()
	
# Pemain menahan interact sampai cincin penuh. Dilepas = cincin mundur.
func _wait_for_reading() -> void:
	# Tunggu tombol dilepas dulu, supaya tombol yang masih tertahan tidak langsung mengisi cincin
	while Input.is_action_pressed("interact"):
		await get_tree().process_frame
	_hold_progress = 0.0
	_show_prompt()
	if _scroll_glow:
		_scroll_glow.modulate.a = 0.35
		_scroll_glow.visible = true
		_scroll_glow.play(&"glow")
	while _hold_progress < 1.0:
		await get_tree().process_frame
		var step := get_process_delta_time() / maxf(hold_time, 0.05)
		var holding := Input.is_action_pressed("interact")
		if holding:
			_hold_progress += step
		else:
			_hold_progress -= step * hold_release_speed
		_hold_progress = clampf(_hold_progress, 0.0, 1.0)
		_update_hold_visual()
		if _charge_sfx:
			if holding and _hold_progress < 1.0:
				_charge_sfx.pitch_scale = lerpf(0.85, 1.35, _hold_progress)
				if not _charge_sfx.playing:
					_charge_sfx.play()
			elif _charge_sfx.playing:
				_charge_sfx.stop()
	if _charge_sfx and _charge_sfx.playing:
		_charge_sfx.stop()
	_hide_prompt()

func _show_prompt() -> void:
	if _touch_mode():
		_show_touch_button()      # HP: tombol sentuh (prompt "E INTERACT" tidak berguna di HP)
	elif _prompt:
		_prompt.visible = true
		_prompt.play(&"appear")


func _hide_prompt() -> void:
	if _prompt:
		_prompt.visible = false
	_hide_touch_button()


# Cincin mengikuti progres (12 frame), prompt berganti antara idle dan press
func _update_hold_visual() -> void:
	if _scroll_glow:
		_scroll_glow.modulate.a = lerpf(0.35, 1.0, _hold_progress)
	if _hold_ring:
		_hold_ring.visible = _hold_progress > 0.0
		_hold_ring.frame = clampi(int(_hold_progress * 12.0), 0, 11)
	if _prompt and not (_prompt.animation == &"appear" and _prompt.is_playing()):
		var want: StringName = &"press" if Input.is_action_pressed("interact") else &"idle"
		if _prompt.animation != want:
			_prompt.play(want)


# Rock tidak lagi membaca input dan tidak bisa kena jebakan, lalu digeser ke tengah Goal
func _freeze_and_center(body: Node2D) -> void:
	if body.has_method("stop_walk_sfx"):
		body.stop_walk_sfx()
	body.set_physics_process(false)          # berhenti membaca joystick dan keyboard
	body.set("velocity", Vector2.ZERO)
	body.set("grace", 99999.0)               # can_be_hit() jadi false: jebakan tidak bisa membunuh Rock
	if center_time > 0.0:
		var target := to_global(_rock_point_local())
		var tw := create_tween()
		tw.tween_property(body, "global_position", target, center_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished


# Total waktu sampai rune terakhir menyala penuh
func _rune_total_time() -> float:
	return rune_stagger * maxi(_glows.size() - 1, 0) + rune_flicker_time * 2.0 + rune_fade_time


# Simbol rune berkedip lalu menyala satu per satu. Semua waktu bisa diatur di Inspector.
func _play_runes() -> void:
	for i in _glows.size():
		var tw := create_tween()
		tw.tween_interval(rune_stagger * i)
		tw.tween_callback(_play_rune_sfx.bind(i, _glows[i].global_position))
		tw.tween_property(_glows[i], "modulate:a", 0.4, rune_flicker_time)
		tw.tween_property(_glows[i], "modulate:a", 0.0, rune_flicker_time)
		tw.tween_property(_glows[i], "modulate:a", 1.0, rune_fade_time) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _play_rune_sfx(index: int, world_pos: Vector2) -> void:
	if _rune_streams.is_empty():
		return
	_play_sfx_2d(_rune_streams[index % _rune_streams.size()], world_pos, rune_volume_db)


# Scroll memainkan animasi "vanish" sepanjang scroll_vanish_time, lalu disembunyikan
func _play_scroll_vanish() -> void:
	var frames := _scroll.sprite_frames
	var natural_time := frames.get_frame_count("vanish") / frames.get_animation_speed("vanish")
	_scroll.speed_scale = natural_time / maxf(scroll_vanish_time, 0.05)
	if _scroll_vanish_stream:
		_play_sfx_2d(_scroll_vanish_stream, _scroll.global_position, scroll_vanish_volume_db)
	_scroll.play("vanish")
	await _scroll.animation_finished
	_scroll.visible = false


func _play_sfx_2d(stream: AudioStream, world_pos: Vector2, vol_db: float = 0.0) -> void:
	if not is_inside_tree():
		return
	var p := AudioStreamPlayer2D.new()
	p.stream = stream
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	p.volume_db = vol_db
	p.global_position = world_pos
	p.finished.connect(p.queue_free)
	add_child(p)
	if p.is_inside_tree():
		p.play()

func _touch_mode() -> bool:
	return always_show_touch_button or DisplayServer.is_touchscreen_available()


func _build_touch_button() -> void:
	if Engine.is_editor_hint():
		return
	_touch_layer = CanvasLayer.new()
	_touch_layer.layer = 50
	_touch_layer.visible = false
	add_child(_touch_layer)
	_touch_btn = TextureRect.new()
	_touch_btn.texture = TOUCH_BTN_NORMAL
	_touch_btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_touch_btn.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_touch_btn.stretch_mode = TextureRect.STRETCH_SCALE
	_touch_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_touch_btn.size = Vector2(touch_button_size, touch_button_size)
	_touch_layer.add_child(_touch_btn)


func _show_touch_button() -> void:
	if _touch_layer == null:
		return
	var vs := get_viewport().get_visible_rect().size
	_touch_btn.position = vs - _touch_btn.size - Vector2(touch_button_margin, touch_button_margin)
	_touch_btn.texture = TOUCH_BTN_NORMAL
	_touch_layer.visible = true


func _hide_touch_button() -> void:
	if _touch_layer:
		_touch_layer.visible = false
	if _touch_finger != -1:
		_touch_finger = -1
		Input.action_release("interact")


func _touch_hit(pos: Vector2) -> bool:
	return Rect2(_touch_btn.position, _touch_btn.size).grow(12.0).has_point(pos)


# Tombol ditahan = action "interact" ditekan (sama seperti menahan E)
func _set_touch_hold(pressed: bool) -> void:
	_touch_btn.texture = TOUCH_BTN_PRESSED if pressed else TOUCH_BTN_NORMAL
	if pressed:
		Input.action_press("interact")
	else:
		Input.action_release("interact")


func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _touch_layer == null or not _touch_layer.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and _touch_finger == -1 and _touch_hit(event.position):
			_touch_finger = event.index
			_set_touch_hold(true)
			get_viewport().set_input_as_handled()
		elif not event.pressed and event.index == _touch_finger:
			_touch_finger = -1
			_set_touch_hold(false)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _touch_finger == -1 and _touch_hit(event.position):
			_touch_finger = -2
			_set_touch_hold(true)
			get_viewport().set_input_as_handled()
		elif not event.pressed and _touch_finger == -2:
			_touch_finger = -1
			_set_touch_hold(false)
			get_viewport().set_input_as_handled()

func _play_absorb_burst() -> void:
	_play_absorb_sfx()
	if _hold_ring:
		_hold_ring.visible = false
	if _absorb_burst == null:
		return
	_absorb_burst.visible = true
	_absorb_burst.frame = 0
	_absorb_burst.play(&"burst")


func _play_absorb_sfx() -> void:
	if _absorb_stream == null or not is_inside_tree():
		return
	var p := AudioStreamPlayer.new()
	p.name = "ScrollAbsorbSfx"
	p.stream = _absorb_stream
	p.bus = &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"
	p.volume_db = scroll_absorb_volume_db
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(p)
	p.play()
	var tw: Tween = p.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(1.3)
	tw.tween_property(p, "volume_db", -45.0, 1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(p.queue_free)


func _wait_absorb_burst() -> void:
	if _absorb_burst and _absorb_burst.is_playing():
		await _absorb_burst.animation_finished
	if _absorb_burst:
		_absorb_burst.visible = false

func _grant_earth_cycle() -> void:
	if always_show_memory or not GameFlow.has_power("earth_cycle"):
		GameFlow.new_power = "earth_cycle"
	GameFlow.set_power("earth_cycle", true)
	if _rock and _rock.has_method("refresh_power_mark"):
		_rock.refresh_power_mark()


# Dialog ingatan scroll. Halaman dipisah dengan satu baris kosong di Memory Text.
func _show_memory() -> void:
	if GameFlow.new_power != "earth_cycle":
		return                                  # sudah pernah dibaca: lewati
	var text := memory_text.strip_edges()
	if text.is_empty():
		return
	var pages: Array[String] = []
	for p in text.split("\n\n", false):
		pages.append(p.strip_edges())
	var box := DialogBox.create()
	box.name = "MemoryDialogBox"
	add_child(box)
	if memory_portrait != "":
		box.portrait_override_path = memory_portrait
		box.portrait_override_frames = maxi(memory_portrait_frames, 1)
	box.show_dialog(pages, memory_theme, memory_speaker, true, true)
	await box.finished
	box.queue_free()
