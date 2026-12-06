@tool
class_name SapuFrames
## Membangun SpriteFrames untuk Sapu dari sprite sheets 8 arah (E, SE, S, SW, W, NW, N, NE).
## Mendukung kind = "sprite" (sapu utama) dan kind = "shadow" (bayangan di tanah).

const DIRS := ["E", "SE", "S", "SW", "W", "NW", "N", "NE"]
const FRAME := Vector2i(172, 183)
const ANCHOR := Vector2(86, 123)
const BASE_PATH := "res://Rock/asset/traps/sapu/sapu_%s_%s.png"

const ANIMS := {
	"idle": [1, true, 1.0],
	"wake": [13, false, 25.0],
	"chase": [14, true, 20.0],
	"attack": [35, false, 25.0]
}

static func build(kind := "sprite") -> SpriteFrames:
	var sf := SpriteFrames.new()
	sf.remove_animation("default")
	for an in ANIMS:
		var path: String = BASE_PATH % [an, kind]
		if not ResourceLoader.exists(path):
			continue
		var tex := load(path) as Texture2D
		if tex == null:
			continue
		for r in DIRS.size():
			var anim_name := "%s_%s" % [an, DIRS[r]]
			var count: int = int(ANIMS[an][0])
			var loop: bool = bool(ANIMS[an][1])
			var fps: float = float(ANIMS[an][2])
			sf.add_animation(anim_name)
			sf.set_animation_speed(anim_name, fps)
			sf.set_animation_loop(anim_name, loop)
			for c in count:
				var at := AtlasTexture.new()
				at.atlas = tex
				at.region = Rect2(c * FRAME.x, r * FRAME.y, FRAME.x, FRAME.y)
				sf.add_frame(anim_name, at)
	return sf
