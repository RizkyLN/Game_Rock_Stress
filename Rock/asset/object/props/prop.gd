@tool
class_name Prop
extends StaticBody2D
## Satu scene untuk semua properti. Origin node = KAKI properti (cocok dengan Y-Sort).

@export var texture: Texture2D = preload("res://Rock/asset/object/TX Props with Shadow.png"):
	set(v):
		texture = v
		_refresh()

## Pilih nama properti di sini, nilai region, shift, dan collision terisi otomatis.
## Boleh diubah manual sesudahnya kalau ada yang kurang pas.
@export var preset := "(manual)":
	set(v):
		preset = v
		if PRESETS.has(v):
			var d: Array = PRESETS[v]
			region = d[0]
			sprite_shift = d[1]
			foot_size = d[2]
			foot_center = d[3]

## Kotak potongan dari atlas (sama seperti Region di Sprite2D)
@export var region := Rect2(227, 91, 37, 66):
	set(v):
		region = v
		_refresh()

## Geser gambar kalau bagian tengah benda tidak sama dengan tengah region
## (misalnya region ikut memuat bayangan di kanan, seperti batu rune: x = 5)
@export var sprite_shift := Vector2.ZERO:
	set(v):
		sprite_shift = v
		_refresh()

## Ukuran collision di kaki benda. Isi (0, 0) kalau benda hanya hiasan tanpa collision
@export var foot_size := Vector2(25, 15):
	set(v):
		foot_size = v
		_refresh()

## Pusat collision relatif ke kaki. y negatif = naik ke atas
@export var foot_center := Vector2(0, -8):
	set(v):
		foot_center = v
		_refresh()

# [region, sprite_shift, foot_size, foot_center]
const PRESETS := {
	"lantai_slab": [Rect2(32, 18, 39, 46), Vector2(3, 0), Vector2(0, 0), Vector2(0, 0)],
	"peti_tutup": [Rect2(96, 30, 37, 31), Vector2(2, 0), Vector2(30, 10), Vector2(0, -5)],
	"peti_kayu_besar": [Rect2(160, 18, 39, 46), Vector2(3, 0), Vector2(31, 15), Vector2(0, -7.5)],
	"rune_A": [Rect2(227, 9, 32, 52), Vector2(3, 0), Vector2(25, 15), Vector2(0, -7.5)],
	"bangku": [Rect2(292, 19, 63, 41), Vector2(3, 0), Vector2(55, 15), Vector2(0, -7.5)],
	"bangku_samping_A": [Rect2(387, 2, 32, 61), Vector2(3, 0), Vector2(26, 48), Vector2(0, -25)],
	"patung": [Rect2(445, 20, 46, 73), Vector2(5, 0), Vector2(36, 15), Vector2(0, -7.5)],
	"peti_terbuka": [Rect2(96, 76, 39, 49), Vector2(3, 0), Vector2(31, 15), Vector2(0, -7.5)],
	"pintu_ganda": [Rect2(27, 103, 49, 50), Vector2(4, 0), Vector2(37, 8), Vector2(0, -4)],
	"peti_kayu_kecil": [Rect2(163, 86, 31, 39), Vector2(2, 0), Vector2(24, 10), Vector2(0, -5)],
	"rune_B": [Rect2(227, 91, 37, 66), Vector2(5, 0), Vector2(25, 15), Vector2(0, -7.5)],
	"sarkofagus": [Rect2(288, 87, 67, 36), Vector2(1, 0), Vector2(62, 10), Vector2(0, -5)],
	"bangku_samping_B": [Rect2(387, 98, 31, 61), Vector2(2, 0), Vector2(26, 15), Vector2(0, -7.5)],
	"lentera_batu": [Rect2(453, 118, 32, 38), Vector2(5, 1), Vector2(20, 10), Vector2(0, -5)],
	"tong": [Rect2(162, 153, 31, 36), Vector2(1, 0), Vector2(26, 10), Vector2(0, -5)],
	"peti_mati_tegak": [Rect2(288, 158, 35, 57), Vector2(1, 0), Vector2(31, 15), Vector2(0, -7.5)],
	"daun_pintu_kiri": [Rect2(29, 166, 17, 53), Vector2(4, 0), Vector2(9, 6), Vector2(0, -3)],
	"daun_pintu_kanan": [Rect2(57, 166, 17, 53), Vector2(4, 0), Vector2(9, 6), Vector2(0, -3)],
	"papan_EAST": [Rect2(99, 160, 29, 32), Vector2(3, 0), Vector2(4, 4), Vector2(0, -2)],
	"rune_C": [Rect2(227, 183, 31, 38), Vector2(2, 0), Vector2(24, 10), Vector2(0, -5)],
	"pilar_tinggi": [Rect2(352, 174, 44, 77), Vector2(6, 0), Vector2(31, 15), Vector2(0, -7.5)],
	"pilar_rusak": [Rect2(416, 194, 35, 57), Vector2(1, 0), Vector2(31, 15), Vector2(0, -7.5)],
	"papan_WEST": [Rect2(96, 224, 30, 32), Vector2(1, 0), Vector2(4, 4), Vector2(0, -2)],
	"guci_A": [Rect2(165, 217, 23, 34), Vector2(1, 0), Vector2(19, 10), Vector2(0, -5)],
	"nisan_RIP": [Rect2(225, 239, 35, 41), Vector2(2, 0), Vector2(29, 15), Vector2(0, -7.5)],
	"nisan_kecil": [Rect2(289, 251, 32, 29), Vector2(1, 0), Vector2(28, 10), Vector2(0, -5)],
	"plaza_bundar": [Rect2(353, 269, 97, 72), Vector2(1, 0), Vector2(0, 0), Vector2(0, 0)],
	"pot": [Rect2(164, 288, 28, 27), Vector2(2, 0), Vector2(23, 10), Vector2(0, -5)],
	"salib": [Rect2(227, 303, 34, 40), Vector2(4, 0), Vector2(25, 15), Vector2(0, -7.5)],
	"balok_batu": [Rect2(288, 306, 46, 53), Vector2(7, 7), Vector2(31, 15), Vector2(0, -7.5)],
	"guci_B": [Rect2(165, 348, 23, 32), Vector2(1, 0), Vector2(19, 10), Vector2(0, -5)],
	"reruntuhan_melingkar": [Rect2(420, 359, 58, 49), Vector2(2, 0), Vector2(54, 15), Vector2(0, -7.5)],
	"batu_besar": [Rect2(3, 430, 60, 44), Vector2(2, 2), Vector2(56, 15), Vector2(0, -7.5)],
	"batu_kecil_1": [Rect2(10, 492, 12, 10), Vector2(1, 0), Vector2(0, 0), Vector2(0, 0)],
	"batu_kecil_2": [Rect2(40, 490, 17, 14), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)],
	"batu_kecil_3": [Rect2(68, 487, 25, 19), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)],
	"batu_kecil_4": [Rect2(100, 487, 25, 19), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)],
	"batu_sedang_1": [Rect2(162, 482, 29, 27), Vector2(1, 0), Vector2(25, 16), Vector2(0, -8)],
	"batu_sedang_2": [Rect2(130, 484, 29, 22), Vector2(1, 0), Vector2(25, 13), Vector2(0, -6.5)],
	"serpihan_1": [Rect2(231, 489, 18, 16), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)],
	"serpihan_2": [Rect2(263, 488, 19, 16), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)],
	"serpihan_3": [Rect2(289, 486, 31, 19), Vector2(0, 0), Vector2(0, 0), Vector2(0, 0)],
}

@onready var sprite: Sprite2D = $Sprite2D
@onready var shape_node: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	sprite.texture = texture
	sprite.centered = false
	sprite.region_enabled = true
	sprite.region_rect = region
	# bawah-tengah region tepat di origin, dibulatkan supaya tidak blur
	sprite.position = Vector2(-floorf(region.size.x / 2.0), -region.size.y) + sprite_shift

	shape_node.disabled = foot_size == Vector2.ZERO
	var rect := RectangleShape2D.new()   # dibuat baru, jadi tiap instance punya ukuran sendiri
	rect.size = foot_size
	shape_node.shape = rect
	shape_node.position = foot_center


func _validate_property(property: Dictionary) -> void:
	if property.name == "preset":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(["(manual)"] + PRESETS.keys())
