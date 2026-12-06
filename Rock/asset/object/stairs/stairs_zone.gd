extends Area2D

# Kemiringan tangga: berapa piksel Y berubah untuk 1 piksel gerak ke kanan.
# 0 = tangga lurus, 0.5 = naik ke kiri, -0.5 = naik ke kanan.
@export var slope: float = 0.5


func _ready():
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


# Arah menuju tanah atas, dihitung dari kemiringan
func _get_up_direction() -> Vector2:
	if slope > 0.0:
		return Vector2.LEFT
	elif slope < 0.0:
		return Vector2.RIGHT
	return Vector2.UP


func _on_body_entered(body):
	if body.has_method("enter_stairs"):
		body.enter_stairs(slope)


func _on_body_exited(body):
	if body.has_method("exit_stairs"):
		body.exit_stairs()

	if body.has_method("set_level"):
		var offset = body.global_position - global_position
		# Abaikan kalau Rock sudah jauh (misalnya baru respawn)
		if offset.length() > 160.0:
			return
		if offset.dot(_get_up_direction()) > 0.0:
			body.set_level(1)
		else:
			body.set_level(0)
