extends TextureRect
## Menggulir kabut pelan ke kiri tanpa putus (gambar kabut sudah dibuat bisa tersambung).

@export var speed: float = 12.0

func _process(delta: float) -> void:
	position.x -= speed * delta
	if position.x <= -1280.0:
		position.x += 1280.0
