extends Area2D
class_name CombatProjectile
## Projectile pixel art V4.0 :
## - Gère les attaques à distance joueur et ennemies
## - Renvoyé sur Parade Parfaite du joueur (vitesse x1.8, dégâts x2.2, or étincelant, gros dégâts de posture)
## - Peut frapper les passants Diurnes figés (Loi du Diurne).

var direction: Vector2 = Vector2.RIGHT
var speed: float = 340.0
var damage: int = 80
var from_player: bool = true
var is_reflected: bool = false
var discipline: String = "echo_pur"
var is_crit: bool = false
var life: float = 2.2
var pierce: int = 1
var skill_mult: float = 1.0
var attack_kind: String = "normal"
var hit_targets: Array = []

var sprite: Sprite2D


func setup(pos: Vector2, dir: Vector2, spd: float, dmg: int, player_owned: bool, disc: String, crit: bool = false, p_pierce: int = 1, p_skill_mult: float = 1.0, p_attack_kind: String = "normal") -> void:
	global_position = pos
	direction = dir.normalized()
	speed = spd
	damage = dmg
	from_player = player_owned
	discipline = disc
	is_crit = crit
	pierce = p_pierce
	skill_mult = p_skill_mult
	attack_kind = p_attack_kind
	rotation = direction.angle()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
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
			if not is_instance_valid(body) or body.is_queued_for_deletion() or body in hit_targets:
				continue
			if global_position.distance_to(body.global_position) <= 26.0:
				hit_targets.append(body)
				var players := get_tree().get_nodes_in_group("player")
				if not players.is_empty() and players[0].has_method("handle_projectile_hit"):
					players[0].handle_projectile_hit(body, skill_mult, discipline, is_reflected, damage, attack_kind, direction * 45.0)
				elif body.has_method("apply_hit"):
					var rx: Dictionary = body.apply_hit(damage, discipline, is_crit or is_reflected, direction * 45.0, (35.0 if is_reflected else 6.0))
					if not rx.is_empty():
						ProgressionManager.record_reaction_discovered(str(rx.get("key", rx.get("name", ""))))
						if not players.is_empty():
							players[0].reaction_triggered.emit(rx, body.global_position)
							AudioManager.play_sfx("reaction_trigger")
				pierce -= 1
				if pierce <= 0:
					queue_free()
					return
	else:
		for p in get_tree().get_nodes_in_group("player"):
			if is_instance_valid(p) and global_position.distance_to(p.global_position) <= 22.0:
				var outcome := "hit"
				if p.has_method("take_damage"):
					outcome = str(p.take_damage(damage, null))
				if outcome == "parried":
					# Parade Réflective : renvoie le projectile sur l'ennemi le plus proche en or étincelant !
					from_player = true
					is_reflected = true
					is_crit = true
					hit_targets.clear()
					speed *= 1.8
					damage = int(float(damage) * 2.2)
					life = 2.0
					pierce = 2
					var best_dir := -direction
					var best_dist := 9999.0
					for body in get_tree().get_nodes_in_group("enemies"):
						if is_instance_valid(body) and not body.is_queued_for_deletion():
							var d := global_position.distance_to(body.global_position)
							if d < best_dist:
								best_dist = d
								best_dir = (body.global_position - global_position).normalized()
					direction = best_dir
					rotation = direction.angle()
					if sprite:
						sprite.modulate = Color("#FFE27A")
						sprite.scale = Vector2(1.4, 1.4)
					return
				queue_free()
				return

		for di in get_tree().get_nodes_in_group("diurnes"):
			if is_instance_valid(di) and global_position.distance_to(di.global_position) <= 20.0:
				if di.has_method("hit_by_echo"):
					di.hit_by_echo(10)
				queue_free()
				return
