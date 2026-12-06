extends CharacterBody2D

## Dipancarkan saat Rock muncul lagi di titik respawn. Jebakan memakainya untuk mereset diri.
signal respawned
## Dipancarkan saat Rock mati. Dipakai ui_layer.gd untuk menghitung jumlah mati.
signal died

# Lembar animasi batu (96 x 88 per frame, kecuali zzz 40 x 48)
const MC_DIR := "res://Rock/asset/player/mc_anim/"
const DUST_SHEET_PATH  := "res://Rock/asset/player/mc_dust_particle_sheet.png"
const WALK_SFX_PATH    := "res://Rock/asset/audio/sfx/player/rock_walk.ogg"
const RESPAWN_SFX_PATH := "res://Rock/asset/audio/sfx/player/rock_respawn.ogg"
const DEAD_SFX_PATH    := "res://Rock/asset/audio/sfx/player/rock_dead.ogg"
const FRAME_SIZE := Vector2(96, 88)
# Titik di dalam frame: dasar batu (kaki) dan pusat batu (batu berputar mengelilingi pusat ini)
const FRAME_BASE := Vector2(48, 70)
const FRAME_CENTER := Vector2(48, 49)
# Posisi gambar "zzz" dihitung dari pojok kiri atas frame
const ZZZ_OFFSET := Vector2(54, 0)

@export var speed: float = 100

## Kecepatan lontaran awal saat kena jebakan, dan seberapa cepat lontaran melambat
@export var knockback_speed: float = 260.0
@export var knockback_decel: float = 700.0
## Lama sejak kena jebakan sampai Rock muncul lagi di checkpoint (detik)
@export var death_time: float = 1.0
## Setelah muncul lagi, Rock kebal sesaat supaya tidak mati berulang di titik respawn (detik)
@export var grace_time: float = 0.8

## Pembesaran gambar batu (gambar aslinya besar, jadi dikecilkan)
@export var art_scale: float = 0.5
## Posisi dasar batu (kaki) di dalam node player. Collision memakai titik ini sebagai acuan.
@export var art_base_position: Vector2 = Vector2(-1, 10)
## Lama diam sebelum batu tertidur (detik)
@export var sleep_delay: float = 5.0

@export_group("Audio")
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var walk_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var respawn_volume_db: float = 0.0
@export_range(-40.0, 12.0, 0.5, "suffix:dB") var dead_volume_db: float = 0.0

@export_group("Debug")
## Kebal dari semua jebakan (tidak bisa mati), tetap bisa menyentuh Goal
@export var god_mode: bool = false
## Tampilkan jejak partikel debu dan tanah saat Rock berjalan
@export var walk_particles_enabled: bool = true

# Dicari lewat nama, karena Rock sekarang ada di dalam Level
@onready var joystick = get_tree().current_scene.find_child("MobileControls", true, false)

# Titik dan level tempat Rock kembali saat menyentuh jebakan
var respawn_position: Vector2
var respawn_level: int = 0

# Status tangga: diatur oleh zona tangga (stairs_zone)
var on_stairs: bool = false
var stair_slope: float = 0.0

# 0 = tanah bawah, 1 = tanah atas
var level: int = 0

# Status mati: input diabaikan, Rock hanya meluncur karena lontaran
var is_dead: bool = false
var grace: float = 0.0
var knock_velocity: Vector2 = Vector2.ZERO
var _push_velocity: Vector2 = Vector2.ZERO
var _push_timer: float = 0.0
var _push_ignore_walls: bool = false
var _is_dragged: bool = false
var _drag_ignore_walls: bool = false
var sprite_scale: Vector2

# Animasi batu
var sprite: AnimatedSprite2D
var _zzz: AnimatedSprite2D
var _idle_time := 0.0          # lama batu diam tanpa input
var _sleeping := false
var _sleep_id := 0             # penanda supaya urutan tidur yang basi dibatalkan
var _walk_sfx: AudioStreamPlayer
var _respawn_sfx: AudioStreamPlayer
var _dead_sfx: AudioStreamPlayer
var _dust_particles: CPUParticles2D
var _dirt_particles: CPUParticles2D
var _is_moving := false


func _ready():
	_build_particles()
	_build_animation()
	_build_audio()
	# Ambil posisi start_point sebagai titik awal
	var start = get_tree().current_scene.find_child("start_point", true, false)
	if start:
		respawn_position = start.global_position
	else:
		respawn_position = global_position
		push_warning("start_point tidak ditemukan, memakai posisi awal player")
	global_position = respawn_position
	set_level(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		god_mode = not god_mode
		print("God Mode: %s" % ("ON" if god_mode else "OFF"))


func _physics_process(delta):

	if grace > 0.0:
		grace -= delta

	# Saat mati: meluncur mengikuti lontaran, melambat, tanpa input
	if is_dead:
		stop_walk_sfx()
		_set_walk_particles(false)
		velocity = knock_velocity
		move_and_slide()
		knock_velocity = knock_velocity.move_toward(Vector2.ZERO, knockback_decel * delta)
		return

	if _is_dragged:
		stop_walk_sfx()
		_set_walk_particles(false)
		return

	if _push_timer > 0.0:
		_push_timer -= delta
		stop_walk_sfx()
		_set_walk_particles(false)
		velocity = _push_velocity
		move_and_slide()
		if _push_timer <= 0.0:
			_push_velocity = Vector2.ZERO
			if _push_ignore_walls:
				_push_ignore_walls = false
				set_level(level)
		return

	var direction = Input.get_vector(
		"move_left",
		"move_right",
		"move_up",
		"move_down"
	)

	if joystick and joystick.direction.length() > 0.15:
		direction = joystick.direction

	velocity = direction.normalized() * speed

	# Di tangga, gerak ke samping ikut menggeser Rock naik atau turun
	if on_stairs:
		velocity.y += velocity.x * stair_slope
		velocity = velocity.limit_length(speed)

	_is_moving = direction.length() > 0.0
	if _is_moving:
		if _walk_sfx and _walk_sfx.is_inside_tree() and _walk_sfx.stream and not _walk_sfx.playing:
			_walk_sfx.play()
	else:
		stop_walk_sfx()

	_update_animation(delta, _is_moving)
	move_and_slide()
	_set_walk_particles(walk_particles_enabled and velocity.length() > 5.0)


# Dipanggil zona tangga saat Rock masuk
func enter_stairs(slope: float):
	on_stairs = true
	stair_slope = slope


# Dipanggil zona tangga saat Rock keluar
func exit_stairs():
	on_stairs = false
	stair_slope = 0.0


# Mengatur level: tanah bawah (0) atau tanah atas (1)
# z_index tidak diubah lagi, supaya urutan tampil dipegang Y-Sort
func set_level(new_level: int):
	level = new_level
	if level == 1:
		collision_mask = 1 | 4   # menabrak layer 1 dan 3
	else:
		collision_mask = 1 | 2   # menabrak layer 1 dan 2


# Dipanggil checkpoint: simpan posisi dan level saat itu
func set_respawn(new_position: Vector2, new_level: int = -1):
	respawn_position = new_position
	respawn_level = level if new_level < 0 else new_level


# Dipanggil jebakan pendorong: melontarkan Rock ke satu arah dan opsional menembus tembok
func push(dir: Vector2, push_speed: float, duration: float, ignore_walls: bool = true) -> void:
	if is_dead or dir.length_squared() < 0.001:
		return
	_sleeping = false
	_sleep_id += 1
	_zzz.visible = false
	_zzz.stop()
	on_stairs = false
	stair_slope = 0.0
	_push_velocity = dir.normalized() * push_speed
	_push_timer = duration
	_push_ignore_walls = ignore_walls
	if ignore_walls:
		collision_mask = 0


# Dipanggil sapu pendorong saat mulai menyeret Rock
func start_drag(ignore_walls: bool = true) -> void:
	if is_dead:
		return
	_is_dragged = true
	_drag_ignore_walls = ignore_walls
	_sleeping = false
	_sleep_id += 1
	_zzz.visible = false
	_zzz.stop()
	on_stairs = false
	stair_slope = 0.0
	velocity = Vector2.ZERO
	if ignore_walls:
		collision_mask = 0


# Dipanggil sapu pendorong setiap frame untuk menggeser Rock mengikuti sapu
func drag_move(step: Vector2) -> void:
	if not _is_dragged or is_dead:
		return
	if _drag_ignore_walls:
		global_position += step
	else:
		move_and_collide(step)


# Dipanggil saat sapu selesai mendorong atau direset
func stop_drag() -> void:
	if not _is_dragged:
		return
	_is_dragged = false
	if _drag_ignore_walls:
		_drag_ignore_walls = false
		set_level(level)


# Dipanggil jebakan: Rock terlontar menjauhi jebakan sambil berguling,
# menghilang, lalu muncul lagi di titik respawn
func die(from_position: Vector2 = Vector2.ZERO):
	if god_mode or not can_be_hit():
		return
	is_dead = true
	_push_timer = 0.0
	_push_velocity = Vector2.ZERO
	_is_dragged = false
	if _push_ignore_walls or _drag_ignore_walls:
		_push_ignore_walls = false
		_drag_ignore_walls = false
		set_level(level)
	stop_walk_sfx()
	if _dead_sfx and _dead_sfx.is_inside_tree() and _dead_sfx.stream:
		_dead_sfx.play()
	died.emit()
	on_stairs = false
	stair_slope = 0.0

	# Batu yang sedang tidur langsung terbangun untuk berguling
	_sleeping = false
	_sleep_id += 1
	_zzz.visible = false
	_zzz.stop()
	sprite.play("idle")

	var away := global_position - from_position
	if away.length() < 1.0:
		away = Vector2.DOWN
	away = away.normalized()
	knock_velocity = away * knockback_speed

	# Berguling dan memudar (hanya gambar yang berputar, collision tidak ikut)
	var spin: float = 1.0 if away.x >= 0.0 else -1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(sprite, "rotation", spin * TAU * 2.0, 0.7) \
		.as_relative().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite, "modulate:a", 0.0, 0.3) \
		.set_delay(maxf(0.0, death_time - 0.4))

	await get_tree().create_timer(death_time).timeout
	_reappear()


# Muncul lagi di titik respawn dengan animasi respawn (lubang terbuka, batu muncul)
func _reappear():
	global_position = respawn_position
	_push_timer = 0.0
	_push_velocity = Vector2.ZERO
	_push_ignore_walls = false
	_is_dragged = false
	_drag_ignore_walls = false
	set_level(respawn_level)
	velocity = Vector2.ZERO
	knock_velocity = Vector2.ZERO
	respawned.emit()   # jebakan di level ikut kembali ke keadaan awal
	sprite.rotation = 0.0
	sprite.modulate.a = 1.0
	sprite.scale = sprite_scale
	if _respawn_sfx and _respawn_sfx.is_inside_tree() and _respawn_sfx.stream:
		_respawn_sfx.play()
	sprite.play("respawn")
	await sprite.animation_finished
	is_dead = false
	grace = grace_time
	_idle_time = 0.0
	sprite.play("idle")


# Dipakai jebakan: apakah Rock boleh kena hit sekarang?
func can_be_hit() -> bool:
	return not is_dead and grace <= 0.0


# Dipakai checkpoint: true jika Rock sedang didorong/diseret sapu pendorong
func is_being_pushed() -> bool:
	return _is_dragged or _push_timer > 0.0


# Pindah langsung ke titik respawn tanpa efek (cadangan)
func respawn():
	velocity = Vector2.ZERO
	_push_timer = 0.0
	_push_velocity = Vector2.ZERO
	_push_ignore_walls = false
	_is_dragged = false
	_drag_ignore_walls = false
	global_position = respawn_position
	set_level(respawn_level)
	respawned.emit()
	sprite.rotation = 0.0
	sprite.modulate.a = 1.0
	sprite.play("idle")


# ---------------------------------------------------------------- animasi batu

# Sprite lama (satu gambar diam) disembunyikan, diganti AnimatedSprite2D dari lembar animasi
func _build_animation() -> void:
	var old := get_node_or_null("Sprite2D")
	if old:
		old.visible = false

	sprite = AnimatedSprite2D.new()
	sprite.name = "MCAnim"
	sprite.sprite_frames = _make_frames()
	sprite.centered = false
	sprite.offset = -FRAME_CENTER
	sprite_scale = Vector2(art_scale, art_scale)
	sprite.scale = sprite_scale
	# Pusat batu ditaruh supaya dasar batu jatuh tepat di art_base_position
	sprite.position = art_base_position - Vector2(0.0, (FRAME_BASE.y - FRAME_CENTER.y) * art_scale)
	add_child(sprite)

	# Tulisan "zzz" saat tidur, ikut skala dan posisi gambar batu
	_zzz = AnimatedSprite2D.new()
	_zzz.name = "Zzz"
	_zzz.sprite_frames = _make_zzz_frames()
	_zzz.centered = false
	_zzz.position = ZZZ_OFFSET - FRAME_CENTER
	_zzz.visible = false
	sprite.add_child(_zzz)

	sprite.play("idle")


func _make_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "idle", "mc_idle_sheet.png", 4, 3.0, true, FRAME_SIZE)
	_add_animation(frames, "sleep_down", "mc_sleep_down_sheet.png", 6, 6.0, false, FRAME_SIZE)
	_add_animation(frames, "sleep_loop", "mc_sleep_loop_sheet.png", 6, 4.0, true, FRAME_SIZE)
	_add_animation(frames, "wake", "mc_wake_sheet.png", 4, 10.0, false, FRAME_SIZE)
	_add_animation(frames, "respawn", "mc_respawn_sheet.png", 12, 12.0, false, FRAME_SIZE)
	return frames


func _make_zzz_frames() -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation("default")
	_add_animation(frames, "zzz", "mc_zzz_sheet.png", 8, 8.0, true, Vector2(40, 48))
	return frames


# Potong lembar animasi (frame berjajar ke kanan) menjadi satu animasi
func _add_animation(frames: SpriteFrames, anim: String, file: String, count: int, fps: float, loop: bool, size: Vector2) -> void:
	var tex: Texture2D = load(MC_DIR + file)
	frames.add_animation(anim)
	frames.set_animation_speed(anim, fps)
	frames.set_animation_loop(anim, loop)
	for i in count:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(Vector2(i * size.x, 0.0), size)
		frames.add_frame(anim, atlas)


# Diam cukup lama -> tidur. Ada input apa pun -> bangun.
# Saat berjalan, animasi berjalan belum ada, jadi idle tetap dimainkan.
func _update_animation(delta: float, has_input: bool) -> void:
	if has_input:
		_idle_time = 0.0
		if _sleeping:
			_wake_up()
		return
	_idle_time += delta
	if not _sleeping and _idle_time >= sleep_delay:
		_fall_asleep()


func _fall_asleep() -> void:
	_sleeping = true
	_sleep_id += 1
	var id := _sleep_id
	sprite.play("sleep_down")
	await sprite.animation_finished
	if id != _sleep_id:
		return
	sprite.play("sleep_loop")
	_zzz.visible = true
	_zzz.play("zzz")


func _wake_up() -> void:
	_sleeping = false
	_sleep_id += 1
	_zzz.visible = false
	_zzz.stop()
	sprite.play("wake")
	await sprite.animation_finished
	if not is_dead and not _sleeping:
		sprite.play("idle")


func _build_particles() -> void:
	if not ResourceLoader.exists(DUST_SHEET_PATH):
		return
	var tex := load(DUST_SHEET_PATH) as Texture2D
	if tex == null:
		return

	var mat := CanvasItemMaterial.new()
	mat.particles_animation = true
	mat.particles_anim_h_frames = 6
	mat.particles_anim_v_frames = 2
	mat.particles_anim_loop = false

	# Baris 0: kepulan debu (dust puff)
	_dust_particles = _make_walk_particle_node("DustParticles", tex, mat, 16, 0.7, Vector2(0, -4), 4.0, 12.0, 0.0)
	add_child(_dust_particles)

	# Baris 1: serpihan tanah & rumput (dirt & grass specks)
	_dirt_particles = _make_walk_particle_node("DirtParticles", tex, mat, 20, 0.85, Vector2(0, 6), 8.0, 20.0, 0.5)
	add_child(_dirt_particles)


func _make_walk_particle_node(
	node_name: String,
	tex: Texture2D,
	mat: CanvasItemMaterial,
	amt: int,
	life: float,
	grav: Vector2,
	v_min: float,
	v_max: float,
	anim_row_offset: float
) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = node_name
	p.texture = tex
	p.material = mat
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.position = art_base_position
	p.z_index = 0
	p.local_coords = false
	p.emitting = false
	p.amount = amt
	p.lifetime = life
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(8.0, 3.0)
	p.direction = Vector2.ZERO
	p.spread = 180.0
	p.gravity = grav
	p.initial_velocity_min = v_min
	p.initial_velocity_max = v_max
	p.damping_min = 12.0
	p.damping_max = 20.0
	p.scale_amount_min = 0.45
	p.scale_amount_max = 0.65
	p.anim_offset_min = anim_row_offset
	p.anim_offset_max = anim_row_offset
	p.anim_speed_min = 0.5
	p.anim_speed_max = 0.5
	return p


func _set_walk_particles(active: bool) -> void:
	if _dust_particles:
		_dust_particles.emitting = active
	if _dirt_particles:
		_dirt_particles.emitting = active


func _build_audio() -> void:
	var sfx_bus := &"SFX" if AudioServer.get_bus_index("SFX") != -1 else &"Master"

	_walk_sfx = AudioStreamPlayer.new()
	_walk_sfx.name = "WalkSfx"
	_walk_sfx.stream = load(WALK_SFX_PATH) as AudioStream
	_walk_sfx.bus = sfx_bus
	_walk_sfx.volume_db = walk_volume_db
	_walk_sfx.finished.connect(_on_walk_sfx_finished)
	add_child(_walk_sfx)

	_respawn_sfx = AudioStreamPlayer.new()
	_respawn_sfx.name = "RespawnSfx"
	_respawn_sfx.stream = load(RESPAWN_SFX_PATH) as AudioStream
	_respawn_sfx.bus = sfx_bus
	_respawn_sfx.volume_db = respawn_volume_db
	add_child(_respawn_sfx)

	_dead_sfx = AudioStreamPlayer.new()
	_dead_sfx.name = "DeadSfx"
	_dead_sfx.stream = load(DEAD_SFX_PATH) as AudioStream
	_dead_sfx.bus = sfx_bus
	_dead_sfx.volume_db = dead_volume_db
	add_child(_dead_sfx)


func stop_walk_sfx() -> void:
	_is_moving = false
	if _walk_sfx and _walk_sfx.playing:
		_walk_sfx.stop()


func _on_walk_sfx_finished() -> void:
	if _is_moving and not is_dead and _walk_sfx and _walk_sfx.is_inside_tree() and _walk_sfx.stream:
		_walk_sfx.play()
