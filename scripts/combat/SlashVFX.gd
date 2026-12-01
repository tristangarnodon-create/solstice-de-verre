extends Sprite2D
class_name SlashVFX
## Effet visuel animé pixel art (arc de lame, explosion de réaction, anneau de parade).

var anim_t: float = 0.0
var duration: float = 0.28
var total_frames: int = 4


func setup_vfx(vfx_type: String, pos: Vector2, col: Color, rot: float = 0.0, scl: float = 1.2) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	global_position = pos
	rotation = rot
	scale = Vector2(scl, scl)
	modulate = col
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var p := "res://assets/pixel/vfx/%s.png" % vfx_type
	if ResourceLoader.exists(p):
		texture = load(p)
		hframes = 4
		vframes = 1
		frame = 0


func _process(delta: float) -> void:
	anim_t += delta
	var progress := anim_t / maxf(0.05, duration)
	if progress >= 1.0:
		queue_free()
		return
	frame = mini(total_frames - 1, int(progress * total_frames))
	modulate.a = 1.0 - progress * 0.65
