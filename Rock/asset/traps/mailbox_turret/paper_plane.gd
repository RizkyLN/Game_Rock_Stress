extends Area2D
## Pesawat kertas: terbang lurus dan cepat, memakai frame 16 arah (tanpa rotasi sprite).
## Kena Rock = Rock mati (die). Kena dinding/pohon/properti = pesawat hilang.
## Scene: Area2D (script ini)
##   |- Fly        : Sprite2D          texture = paper_plane_16dir_spritesheet.png, Hframes 16, Vframes 2
##   |- HitFx      : AnimatedSprite2D  (dibuat otomatis dari hit_sheet)
##   `- CollisionShape2D (lingkaran kecil, radius ~5)

## Kecepatan terbang (piksel/detik)
@export var speed := 500.0
## Jarak terbang maksimum sebelum pesawat hilang (piksel)
@export var max_distance := 720.0
## paper_plane_hit_spritesheet.png (4 frame 24x24)
@export var hit_sheet: Texture2D
## Selang pergantian pose sayap (detik)
@export var flap_interval := 0.06

var direction := Vector2.RIGHT                  # diisi oleh kotak pos sebelum add_child
var _dist := 0.0
var _flap_t := 0.0
var _dead := false
var _dir_idx := 0

@onready var fly: Sprite2D = $Fly
@onready var hit_fx: AnimatedSprite2D = $HitFx


func _ready() -> void:
	fly.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	fly.offset = Vector2(0, 5)                  # pusat pesawat ada di (16,11) pada frame 32x32
	hit_fx.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	hit_fx.visible = false
	hit_fx.sprite_frames = _build_hit_frames()
	var a := wrapf(direction.angle(), 0.0, TAU)         # 0 = kanan, searah jarum jam
	_dir_idx = int(round(a / (TAU / 16.0))) % 16
	fly.frame_coords = Vector2i(_dir_idx, 0)
	body_entered.connect(_on_body_entered)


func _build_hit_frames() -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	sf.add_animation("hit")
	sf.set_animation_speed("hit", 14.0)
	sf.set_animation_loop("hit", false)
	if hit_sheet:
		for i in 4:
			var t := AtlasTexture.new()
			t.atlas = hit_sheet
			t.region = Rect2(i * 24, 0, 24, 24)
			sf.add_frame("hit", t)
	return sf


func _physics_process(delta: float) -> void:
	if _dead:
		return
	var step := direction * speed * delta
	global_position += step
	_dist += step.length()
	_flap_t += delta
	if _flap_t >= flap_interval:                 # kepakan sayap
		_flap_t = 0.0
		fly.frame_coords.y = 1 - fly.frame_coords.y
	if _dist >= max_distance:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if _dead:
		return
	# Rock yang sedang mati atau kebal sesaat: pesawat lewat saja
	if body.has_method("can_be_hit") and not body.can_be_hit():
		return
	_dead = true
	set_deferred("monitoring", false)
	fly.visible = false
	if body.has_method("die"):
		body.die(global_position - direction * 16.0)   # Rock terlontar searah terbang pesawat
	if hit_sheet:
		hit_fx.visible = true
		hit_fx.play("hit")
		await hit_fx.animation_finished
	queue_free()
