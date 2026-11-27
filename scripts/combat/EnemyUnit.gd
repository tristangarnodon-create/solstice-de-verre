extends CharacterBody2D
class_name EnemyUnit
## Ennemi ou Boss multi-phases avec télégraphes, posture brisable par Parade Parfaite,
## application des 5 Disciplines et déclenchement des 10 Réactions Mnésiques.

signal died(unit: EnemyUnit)
signal damaged(amount: int, is_crit: bool, world_pos: Vector2, label: String, color: Color)
signal phase_changed(new_phase: int, boss_name: String)

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HpBar
@onready var disc_badge: ColorRect = $DiscBadge
@onready var telegraph_ring: Polygon2D = $TelegraphRing

var unit_id: String = ""
var unit_name: String = "Écho"
var is_boss: bool = false
var max_hp: int = 400
var hp: int = 400
var atk: int = 45
var move_speed: float = 85.0
var phases: int = 1
var current_phase: int = 1

var posture: float = 100.0
var stagger_timer: float = 0.0
var primed_discipline: String = ""
var prime_timer: float = 0.0
var dot_timer: float = 0.0
var dot_dmg: int = 0

var atk_cooldown: float = 1.6
var windup_timer: float = 0.0
var is_winding_up: bool = false
var target_node: Node2D = null
var anim_timer: float = 0.0
var anim_frame: int = 0
var _hit_mat: ShaderMaterial


func _ready() -> void:
	add_to_group("enemies")
	telegraph_ring.visible = false
	disc_badge.visible = false
	var sh := load("res://shaders/pixel_hit_flash.gdshader")
	if sh:
		_hit_mat = ShaderMaterial.new()
		_hit_mat.shader = sh
		sprite.material = _hit_mat


func setup(data_id: String, boss_mode: bool = false, scale_mult: float = 1.0) -> void:
	unit_id = data_id
	is_boss = boss_mode
	var d: Dictionary = GameData.bosses_by_id.get(data_id, {}) if boss_mode else GameData.enemies_by_id.get(data_id, {})
	if d.is_empty():
		d = {"name": "Dissonance", "hp": 400, "atk": 45, "speed": 85, "phases": 1}
	unit_name = d.get("name", "Dissonance")
	max_hp = int(float(d.get("hp", 400)) * scale_mult)
	hp = max_hp
	atk = int(float(d.get("atk", 45)) * scale_mult)
	move_speed = float(d.get("speed", 85.0))
	phases = int(d.get("phases", 1))
	current_phase = 1
	posture = 100.0 if boss_mode else 45.0

	var tex_path := ("res://assets/pixel/bosses/%s_sheet.png" % data_id) if boss_mode else ("res://assets/pixel/enemies/%s_sheet.png" % data_id)
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
		sprite.hframes = 4
		sprite.vframes = 4
	if boss_mode:
		sprite.scale = Vector2(1.25, 1.25)
		hp_bar.size.x = 72
		hp_bar.position.x = -36
		hp_bar.position.y = -46
	_update_hp_ui()


func _physics_process(delta: float) -> void:
	if hp <= 0:
		return

	if prime_timer > 0.0:
		prime_timer -= delta
		if prime_timer <= 0.0:
			primed_discipline = ""
			disc_badge.visible = false

	if dot_timer > 0.0:
		dot_timer -= delta
		if int(dot_timer * 2.0) != int((dot_timer + delta) * 2.0):
			_apply_raw_damage(dot_dmg, false, "Brûlure", Color("#FF7844"))

	if stagger_timer > 0.0:
		stagger_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
		move_and_slide()
		telegraph_ring.visible = false
		_update_anim(delta, 3)
		return

	if target_node == null or not is_instance_valid(target_node):
		var players := get_tree().get_nodes_in_group("player")
		if not players.is_empty():
			target_node = players[0]

	if target_node == null:
		return

	var to_target := target_node.global_position - global_position
	var dist := to_target.length()
	sprite.flip_h = to_target.x < 0.0

	if is_winding_up:
		windup_timer -= delta
		telegraph_ring.visible = true
		var pulse := 0.35 + 0.35 * sin(windup_timer * 22.0)
		telegraph_ring.color = Color(0.95, 0.25, 0.25, pulse)
		velocity = Vector2.ZERO
		move_and_slide()
		_update_anim(delta, 2)
		if windup_timer <= 0.0:
			is_winding_up = false
			telegraph_ring.visible = false
			_execute_attack(dist)
		return

	atk_cooldown -= delta
	var attack_range := 76.0 if is_boss else 52.0
	if dist <= attack_range and atk_cooldown <= 0.0:
		is_winding_up = true
		windup_timer = 0.55 if is_boss else 0.45
		atk_cooldown = 1.65 if current_phase == 1 else 1.25
		return

	if dist > attack_range * 0.85:
		velocity = to_target.normalized() * move_speed
		_update_anim(delta, 1)
	else:
		velocity = Vector2.ZERO
		_update_anim(delta, 0)
	move_and_slide()


func _execute_attack(dist_to_player: float) -> void:
	var hit_radius := 90.0 if is_boss else 64.0
	if dist_to_player <= hit_radius and target_node and target_node.has_method("take_damage"):
		target_node.take_damage(atk, self)
	# Loi du Diurne : vérifier si un passant figé est blessé par l'onde ennemie
	for diurne in get_tree().get_nodes_in_group("diurnes"):
		if is_instance_valid(diurne) and global_position.distance_to(diurne.global_position) <= hit_radius:
			if diurne.has_method("hit_by_echo"):
				diurne.hit_by_echo(15)


func stagger_from_parry() -> void:
	stagger_timer = 2.0
	is_winding_up = false
	telegraph_ring.visible = false
	posture = 0.0
	_apply_raw_damage(int(max_hp * 0.05), true, "POSTURE BRISÉE!", Color("#F2E29B"))


func apply_hit(raw_dmg: int, discipline: String, is_crit: bool, knockback: Vector2) -> Dictionary:
	if hp <= 0:
		return {}
	velocity = knockback * (0.35 if is_boss else 1.0)
	var reaction_res := {}

	if primed_discipline == "":
		primed_discipline = discipline
		prime_timer = 8.0
		var col := Color(GameData.disciplines.get(discipline, {}).get("color", "#FFFFFF"))
		disc_badge.color = col
		disc_badge.visible = true
	elif primed_discipline != discipline:
		reaction_res = GameData.get_reaction(primed_discipline, discipline)
		primed_discipline = ""
		disc_badge.visible = false
		if not reaction_res.is_empty():
			var rx_dmg := int(float(raw_dmg) * float(reaction_res.get("mult", 1.5)))
			_apply_raw_damage(rx_dmg, true, reaction_res["name"], Color(reaction_res["color"]))
			if reaction_res.get("effect", "") == "dot_burn":
				dot_timer = 4.0
				dot_dmg = maxi(20, int(raw_dmg * 0.35))
			elif reaction_res.get("effect", "") in ["snare_gold", "white_hour_slow", "time_bind"]:
				stagger_timer = maxf(stagger_timer, 1.4)

	_apply_raw_damage(raw_dmg, is_crit, "", Color.WHITE)
	return reaction_res


func _apply_raw_damage(amount: int, is_crit: bool, label: String, col: Color) -> void:
	if hp <= 0:
		return
	var final_amt := maxi(1, amount)
	if stagger_timer > 0.0:
		final_amt = int(float(final_amt) * 1.25)
	hp = maxi(0, hp - final_amt)
	_update_hp_ui()
	_flash_hit()
	damaged.emit(final_amt, is_crit, global_position + Vector2(0, -24), label, col)

	# Transition de phase Boss
	if is_boss and phases > 1:
		var pct := float(hp) / float(max_hp)
		if current_phase == 1 and pct <= 0.55:
			current_phase = 2
			atk = int(float(atk) * 1.18)
			move_speed *= 1.15
			phase_changed.emit(2, unit_name)
		elif phases >= 3 and current_phase == 2 and pct <= 0.25:
			current_phase = 3
			atk = int(float(atk) * 1.18)
			phase_changed.emit(3, unit_name)

	if hp <= 0:
		remove_from_group("enemies")
		died.emit(self)
		queue_free()


func _update_hp_ui() -> void:
	if hp_bar:
		hp_bar.max_value = max_hp
		hp_bar.value = hp


func _flash_hit() -> void:
	if _hit_mat:
		_hit_mat.set_shader_parameter("flash_amount", 0.92)
		var tw := create_tween()
		tw.tween_property(_hit_mat, "shader_parameter/flash_amount", 0.0, 0.14)


func _update_anim(delta: float, row: int) -> void:
	anim_timer += delta
	if anim_timer >= 0.14:
		anim_timer = 0.0
		anim_frame = (anim_frame + 1) % 4
	if sprite.texture:
		var actual_row := 3 if (is_boss and current_phase >= 2 and row == 0) else row
		sprite.frame = actual_row * 4 + anim_frame
