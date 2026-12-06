extends Node
## Memutar BGM secara looping di Main.
## Bisa di-fade out dari luar dengan memanggil fade_out(duration).

const BGM_PATH := "res://Rock/asset/audio/bgm/880094__tommasomotteran__underground-parking-lot-ambience-late-night-garage-atmosphere.ogg"

@export var bgm_path: String = BGM_PATH
@export var bgm_volume_db: float = 0.0
## Lama fade-out saat menang/kalah (detik)
@export var fade_out_duration: float = 1.5

var _bgm_player: AudioStreamPlayer
var _fade_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var target_bus := &"BGM" if AudioServer.get_bus_index("BGM") != -1 else &"Master"
	_bgm_player = _create_loop_player(bgm_path, target_bus, bgm_volume_db)


func _create_loop_player(path: String, target_bus: StringName, vol_db: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var stream := load(path) as AudioStream
	if stream == null:
		push_warning("BGMPlayer: gagal memuat %s" % path)
		return p
	p.stream = stream
	p.bus = target_bus
	p.volume_db = vol_db
	p.finished.connect(func():
		if is_instance_valid(p) and p.is_inside_tree():
			p.play()
	)
	add_child(p)
	if p.is_inside_tree():
		p.play()
	return p


## Fade out BGM secara halus, lalu stop. Dipanggil oleh ui_layer saat menang/kalah.
func fade_out(duration: float = fade_out_duration) -> void:
	if _bgm_player == null or not _bgm_player.playing:
		return
	if _fade_tween:
		_fade_tween.kill()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_bgm_player, "volume_db", -60.0, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_fade_tween.tween_callback(_bgm_player.stop)


## Naikkan volume kembali ke normal (misalnya saat retry).
func fade_in(duration: float = 0.5) -> void:
	if _bgm_player == null:
		return
	if _fade_tween:
		_fade_tween.kill()
	if not _bgm_player.playing and _bgm_player.is_inside_tree() and _bgm_player.stream:
		_bgm_player.volume_db = -60.0
		_bgm_player.play()
	_fade_tween = create_tween()
	_fade_tween.tween_property(_bgm_player, "volume_db", bgm_volume_db, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
