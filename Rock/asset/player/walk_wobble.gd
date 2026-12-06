extends Node
## Goyang jalan batu: saat Rock bergerak, badannya miring kiri-kanan bergantian sambil sedikit
## terangkat (seperti batu yang "berjalan" tanpa kaki). Hanya memakai kode, tanpa gambar baru.
##
## Pasang sebagai anak langsung node `player` di player.tscn (Add Child Node -> Node, beri nama
## WalkWobble, lalu pasang script ini). Semua angka bisa diatur di Inspector.
##
## Yang diubah hanya rotasi dan ketinggian sprite. Animasi idle, tidur, bangun, guling saat mati,
## dan respawn tidak terganggu. Saat Rock mati atau tidur, goyangan berhenti sendiri.

## Nyalakan atau matikan goyangan
@export var enabled: bool = true
## Kemiringan maksimum ke kiri dan kanan (derajat). 0 = tidak miring, hanya naik-turun.
@export_range(0.0, 20.0, 0.5, "suffix:°") var tilt_deg: float = 7.0
## Tinggi terangkat saat badan tegak (piksel). 0 = tidak naik-turun, hanya miring.
@export_range(0.0, 8.0, 0.1, "suffix:px") var hop_px: float = 2.5
## Berapa kali ayunan kiri-kanan penuh per detik pada kecepatan jalan penuh
@export_range(0.5, 8.0, 0.1) var cycle_hz: float = 2.0
## Seberapa cepat goyangan muncul saat mulai jalan dan reda saat berhenti
@export_range(1.0, 30.0, 0.5) var blend_speed: float = 12.0

var _player: CharacterBody2D
var _sprite: Node2D
var _base_y := 0.0
var _phase := 0.0
var _amount := 0.0        # 0 = diam, 1 = goyangan penuh


func _ready() -> void:
	_player = get_parent() as CharacterBody2D
	if _player == null:
		push_warning("WalkWobble harus menjadi anak langsung node player")


func _physics_process(delta: float) -> void:
	if _player == null:
		return

	# Sprite dibuat oleh player.gd di _ready miliknya (setelah _ready node ini), jadi dicari belakangan
	if _sprite == null:
		_sprite = _player.get("sprite") as Node2D
		if _sprite == null:
			return
		_base_y = _sprite.position.y

	# Mati atau tidur: goyangan berhenti. Rotasi dibiarkan, karena dipegang efek guling dan respawn.
	if _player.get("is_dead") or _player.get("_sleeping") or not enabled:
		_amount = 0.0
		_sprite.position.y = _base_y
		return

	# Bergerak kalau kecepatan nyata (bukan sekadar menekan joystick ke arah dinding)
	var speed_limit := maxf(float(_player.get("speed")), 1.0)
	var speed_ratio := clampf(_player.velocity.length() / speed_limit, 0.0, 1.0)
	var moving := speed_ratio > 0.05

	_amount = move_toward(_amount, 1.0 if moving else 0.0, delta * blend_speed)
	if moving:
		_phase += delta * cycle_hz * TAU * speed_ratio

	var s := sin(_phase)
	_sprite.rotation = s * deg_to_rad(tilt_deg) * _amount
	# Paling tinggi saat tegak (s = 0), paling rendah saat miring penuh
	_sprite.position.y = _base_y - hop_px * (1.0 - absf(s)) * _amount
