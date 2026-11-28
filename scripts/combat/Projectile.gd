extends Area2D
class_name CombatProjectile
## Projectile pixel art pour attaques à distance (joueur ou boss/ennemis).
## Peut être intercepté/bloqué par la Parade Parfaite du joueur.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 340.0
var damage: int = 80
var from_player: bool = true
var discipline: String = "echo_pur"
var is_crit: bool = false
var life: float = 2.2
var pierce: int = 1
var hit_targets: Array = []

var sprite: Sprite2D


func setup(pos: Vector2, dir: Vector2, spd: float, dmg: int, player_owned: bool, disc: String, crit: bool = false, p_pierce: int = 1) -> void:
	global_position = pos
	direction = dir.normalized()
	speed = spd
	damage = dmg
	from_player = player_owned
	discipline = disc
	is_crit = crit
	pierce = p_pierce
	rotation = direction.angle()


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tex_path := "res://assets/pixel/vfx/proj_%s.png" % discipline
	if not ResourceLoader.exists(tex_path):
		tex_path = "res://assets/pixel/vfx/proj_echo_pur.png"
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
	if not from_player:
		sprite.modulate = Color(1.0, 0.45, 0.45)
	add_child(sprite)

	var shape := CollisionShape2D.new()
	var cs := CircleShape2D.new()
	cs.radius = 10.0
	shape.shape = cs
	add_child(shape)


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		queue_free()
		return

	if from_player:
		for body in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body) or body in hit_targets:
				continue
			if global_position.distance_to(body.global_position) <= 26.0:
				hit_targets.append(body)
				if body.has_method("apply_hit"):
					var rx: Dictionary = body.apply_hit(damage, discipline, is_crit, direction * 45.0)
					var arena := get_tree().current_scene
					if not rx.is_empty():
						var players := get_tree().get_nodes_in_group("player")
						if not players.is_empty():
							players[0].reaction_triggered.emit(rx, body.global_position)
							AudioManager.play_sfx("reaction_trigger")
				pierce -= 1
				if pierce <= 0:
					queue_free()
					return
	else:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and global_position.distance_to(p.global_position) <= 20.0:
				if p.has_method("take_damage"):
					p.take_damage(damage, null)
				queue_free()
				return
