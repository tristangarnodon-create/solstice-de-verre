extends CharacterBody2D
class_name EnemyUnit
## Ennemi ou Boss V3.0 Studio :
## - Échelles ajustées 64x64 (ennemi) & 112x112 (boss)
## - Barre de Posture dynamique & éclat doré "✦" de télégraphe de Parade Parfaite
## - 8 Boss chorégraphiés à salves radiales, charges et 2-3 phases.

signal died(unit: EnemyUnit)
signal damaged(amount: int, is_crit: bool, world_pos: Vector2, label: String, color: Color)
signal phase_changed(new_phase: int, boss_name: String)

@onready var sprite: Sprite2D = $Sprite2D
@onready var hp_bar: ProgressBar = $HpBar
@onready var disc_badge: ColorRect = $DiscBadge
@onready var telegraph_ring: Polygon2D = $TelegraphRing
@onready var parry_glint: Label = $ParryGlint

var unit_id: String = ""
var unit_name: String = "Écho"
var is_boss: bool = false
var behavior: String = "chaser"
var discipline: String = "dissonance"
var max_hp: int = 400
var hp: int = 400
var atk: int = 45
var move_speed: float = 85.0
var phases: int = 1
var current_phase: int = 1

var max_posture: float = 45.0
var posture: float = 45.0
var stagger_timer: float = 0.0
var primed_discipline: String = ""
var prime_timer: float = 0.0
var dot_timer: float = 0.0
var dot_dmg: int = 0
var def_debuff_timer: float = 0.0
var slow_timer: float = 0.0

var atk_cooldown: float = 1.6
var windup_timer: float = 0.0
var is_winding_up: bool = false
var dash_vec: Vector2 = Vector2.ZERO
var dash_active_timer: float = 0.0
var pattern_counter: int = 0

var target_node: Node2D = null
var anim_timer: float = 0.0
var anim_frame: int = 0
var _hit_mat: ShaderMaterial


func _ready() -> void:
	add_to_group("enemies")
	telegraph_ring.visible = false
	disc_badge.visible = false
	if parry_glint:
		parry_glint.visible = false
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
		d = {"name": "Dissonance", "hp": 400, "atk": 45, "speed": 85, "phases": 1, "behavior": "chaser", "discipline": "dissonance"}
	unit_name = str(d.get("name", "Dissonance"))
	behavior = str(d.get("behavior", "chaser"))
	discipline = str(d.get("discipline", "dissonance"))
	max_hp = int(float(d.get("hp", 400)) * scale_mult)
	hp = max_hp
	atk = int(float(d.get("atk", 45)) * scale_mult)
	move_speed = float(d.get("speed", 85.0))
	phases = int(d.get("phases", 1))
	current_phase = 1
	max_posture = 100.0 if boss_mode else 45.0
	posture = max_posture

	var tex_path := ("res://assets/pixel/bosses/%s_sheet.png" % data_id) if boss_mode else ("res://assets/pixel/enemies/%s_sheet.png" % data_id)
	if ResourceLoader.exists(tex_path):
		sprite.texture = load(tex_path)
		sprite.hframes = 4
		sprite.vframes = 4
	if boss_mode:
		sprite.scale = Vector2(1.25, 1.25)
		sprite.position = Vector2(0, -18)
		hp_bar.size.x = 104
		hp_bar.position = Vector2(-52, -78)
		disc_badge.position = Vector2(-6, -90)
		if parry_glint:
			parry_glint.position = Vector2(-16, -118)
	else:
		sprite.scale = Vector2(1.15, 1.15)
		sprite.position = Vector2(0, -14)
		hp_bar.size.x = 52
		hp_bar.position = Vector2(-26, -46)
		disc_badge.position = Vector2(-6, -58)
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
		var prev_dot: float = dot_timer
		dot_timer = maxf(0.0, dot_timer - delta)
		if int(dot_timer * 2.0) != int(prev_dot * 2.0) and dot_timer > 0.0:
			_apply_raw_damage(dot_dmg, false, "Brûlure", Color("#FF7844"))
		if dot_timer <= 0.0 and hp > 0 and dot_dmg > 0:
			var burst_dmg: int = dot_dmg * 2
			dot_dmg = 0
			_apply_raw_damage(burst_dmg, true, "Explosion Verre Noir", Color("#FF7844"))

	if def_debuff_timer > 0.0:
		def_debuff_timer = maxf(0.0, def_debuff_timer - delta)
	if slow_timer > 0.0:
		slow_timer = maxf(0.0, slow_timer - delta)

	if stagger_timer > 0.0:
		stagger_timer -= delta
		velocity = velocity.move_toward(Vector2.ZERO, 400.0 * delta)
		move_and_slide()
		telegraph_ring.visible = true
		telegraph_ring.color = Color(1.0, 0.86, 0.35, 0.30 + 0.25 * sin(stagger_timer * 18.0))
		if parry_glint:
			parry_glint.visible = false
		if stagger_timer <= 0.0:
			posture = max_posture
			telegraph_ring.visible = false
		_update_anim(delta, 3)
		return

	if dash_active_timer > 0.0:
		dash_active_timer -= delta
		velocity = dash_vec * 290.0
		move_and_slide()
		_update_anim(delta, 1)
		if target_node and global_position.distance_to(target_node.global_position) <= 32.0:
			if target_node.has_method("take_damage"):
				target_node.take_damage(atk, self)
			dash_active_timer = 0.0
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
		if parry_glint:
			parry_glint.visible = (windup_timer <= 0.28)
			parry_glint.scale = Vector2.ONE * (1.1 + 0.3 * sin(windup_timer * 32.0))
		velocity = Vector2.ZERO
		move_and_slide()
		_update_anim(delta, 2)
		if windup_timer <= 0.0:
			is_winding_up = false
			telegraph_ring.visible = false
			if parry_glint:
				parry_glint.visible = false
			_execute_attack(to_target, dist)
		return

	atk_cooldown -= delta
	var attack_range := 220.0 if (behavior == "ranged_turret" or (is_boss and pattern_counter % 2 == 1)) else (96.0 if is_boss else 58.0)
	if dist <= attack_range and atk_cooldown <= 0.0:
		is_winding_up = true
		windup_timer = 0.65 if is_boss else 0.48
		atk_cooldown = 1.55 if current_phase == 1 else 1.15
		if is_boss:
			AudioManager.play_sfx("boss_telegraph")
		return

	var eff_speed: float = move_speed * (0.60 if slow_timer > 0.0 else 1.0)
	if behavior == "ranged_turret" and dist < 130.0:
		velocity = -to_target.normalized() * eff_speed * 0.7
		_update_anim(delta, 1)
	elif dist > attack_range * 0.85:
		velocity = to_target.normalized() * eff_speed
		_update_anim(delta, 1)
	else:
		velocity = Vector2.ZERO
		_update_anim(delta, 0)
	move_and_slide()


func _execute_attack(to_target: Vector2, dist_to_player: float) -> void:
	pattern_counter += 1
	var dir := to_target.normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN

	if is_boss:
		if unit_id in ["julien_delacroix", "hadrien_rostand", "eclipse_de_verre"] and pattern_counter % 2 == 1:
			var count := 5 if current_phase == 1 else 8
			for i in range(count):
				var ang := (-0.55 + (1.1 * float(i) / maxf(1.0, float(count - 1)))) if count == 5 else (TAU * float(i) / float(count))
				var pdir := dir.rotated(ang) if count == 5 else Vector2(cos(ang), sin(ang))
				_spawn_enemy_proj(pdir, 230.0, int(atk * 0.75))
			return
		elif unit_id in ["viktorien_orlov", "isolde_keren", "dissonance_quai"] and pattern_counter % 2 == 1:
			dash_vec = dir
			dash_active_timer = 0.34 if unit_id == "dissonance_quai" else 0.38
			return
		elif unit_id in ["pere_malachie", "cassien_vane"] and pattern_counter % 2 == 1:
			var count := 4 if current_phase == 1 else 6
			for i in range(count):
				var ang := -0.60 + (1.20 * float(i) / maxf(1.0, float(count - 1)))
				_spawn_enemy_proj(dir.rotated(ang), 215.0, int(atk * 0.72))
			return
		elif pattern_counter % 3 == 0:
			for i in range(6 + current_phase * 2):
				var a := TAU * float(i) / float(6 + current_phase * 2)
				_spawn_enemy_proj(Vector2(cos(a), sin(a)), 200.0, int(atk * 0.7))
	elif behavior == "ranged_turret" or behavior == "aoe_caster":
		_spawn_enemy_proj(dir, 220.0, atk)
		return
	elif behavior == "dasher":
		dash_vec = dir
		dash_active_timer = 0.30
		return

	var hit_radius := 102.0 if is_boss else 66.0
	if dist_to_player <= hit_radius and target_node and target_node.has_method("take_damage"):
		target_node.take_damage(atk, self)
	for diurne in get_tree().get_nodes_in_group("diurnes"):
		if is_instance_valid(diurne) and global_position.distance_to(diurne.global_position) <= hit_radius:
			if diurne.has_method("hit_by_echo"):
				diurne.hit_by_echo(15)


func _spawn_enemy_proj(dir: Vector2, spd: float, dmg: int) -> void:
	var proj := CombatProjectile.new()
	proj.setup(global_position + dir * 16.0, dir, spd, dmg, false, discipline, false, 1)
	get_parent().add_child(proj)


func stagger_from_parry() -> void:
	stagger_timer = 2.2
	is_winding_up = false
	dash_active_timer = 0.0
	telegraph_ring.visible = false
	if parry_glint:
		parry_glint.visible = false
	posture = 0.0
	_apply_raw_damage(int(max_hp * 0.05), true, "POSTURE BRISÉE!", Color("#F2E29B"))


func apply_def_debuff(duration: float = 6.0) -> void:
	def_debuff_timer = maxf(def_debuff_timer, duration)


func extend_debuffs(mult: float = 1.20) -> void:
	if dot_timer > 0.0:
		dot_timer *= mult
	if stagger_timer > 0.0:
		stagger_timer *= mult
	if def_debuff_timer > 0.0:
		def_debuff_timer *= mult
	if slow_timer > 0.0:
		slow_timer *= mult


func apply_hit(raw_dmg: int, disc: String, is_crit: bool, knockback: Vector2, posture_dmg: float = 8.0, rx_dmg_bonus: float = 0.0) -> Dictionary:
	if hp <= 0:
		return {}
	velocity = knockback * (0.28 if is_boss else 1.0)
	var reaction_res := {}

	if stagger_timer <= 0.0:
		posture = maxf(0.0, posture - posture_dmg)
		if posture <= 0.0:
			stagger_from_parry()

	if primed_discipline == "":
		primed_discipline = disc
		prime_timer = 8.0
		var col := Color(GameData.disciplines.get(disc, {}).get("color", "#FFFFFF"))
		disc_badge.color = col
		disc_badge.visible = true
	elif primed_discipline != disc:
		reaction_res = GameData.get_reaction(primed_discipline, disc)
		primed_discipline = ""
		disc_badge.visible = false
		if not reaction_res.is_empty():
			var eff_id: String = str(reaction_res.get("effect", ""))
			var rx_dmg := int(float(raw_dmg) * float(reaction_res.get("mult", 1.5)) * (1.0 + rx_dmg_bonus))
			if eff_id == "true_dmg":
				rx_dmg = int(float(rx_dmg) * 1.25)
				if stagger_timer <= 0.0:
					posture = maxf(0.0, posture - max_posture * 0.15)
				_apply_raw_damage(rx_dmg, true, "%s (Brut)" % str(reaction_res["name"]), Color(reaction_res["color"]))
			else:
				_apply_raw_damage(rx_dmg, true, reaction_res["name"], Color(reaction_res["color"]))
			if eff_id == "dot_burn":
				dot_timer = 5.0
				dot_dmg = maxi(20, int(raw_dmg * 0.35))
			elif eff_id == "burst_shatter":
				if stagger_timer <= 0.0:
					posture = maxf(0.0, posture - max_posture * 0.35)
					if posture <= 0.0:
						stagger_from_parry()
			elif eff_id == "snare_gold":
				stagger_timer = maxf(stagger_timer, 2.5)
			elif eff_id == "time_bind":
				extend_debuffs(1.35)
				slow_timer = maxf(slow_timer, 3.0)
			elif eff_id == "white_hour_slow":
				slow_timer = maxf(slow_timer, 3.0)
			elif eff_id == "aoe_shock":
				velocity = knockback * (0.55 if is_boss else 1.8)

	_apply_raw_damage(raw_dmg, is_crit, "", Color.WHITE)
	return reaction_res


func _apply_raw_damage(amount: int, is_crit: bool, label: String, col: Color) -> void:
	if hp <= 0:
		return
	var final_amt := maxi(1, amount)
	if stagger_timer > 0.0:
		final_amt = int(float(final_amt) * 1.25)
	if def_debuff_timer > 0.0:
		final_amt = int(float(final_amt) * 1.20)
	hp = maxi(0, hp - final_amt)
	_update_hp_ui()
	_flash_hit()
	damaged.emit(final_amt, is_crit, global_position + Vector2(0, -28), label, col)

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
