extends CharacterBody2D
class_name PlayerController
## Contrôleur Action-RPG 2D Skill-Based : équipe de 1..4 personnages commutables,
## combo 3 coups, Esquive Parfaite, Parade Parfaite, 5 Disciplines, 3 Carburants & Contrecoup.

signal hp_changed(team_hp: Dictionary)
signal active_char_changed(char_id: String, index: int)
signal fuel_changed(fuel_id: String, overheat: float, backlash_left: float)
signal ultimate_cutin(char_data: Dictionary)
signal reaction_triggered(reaction: Dictionary, world_pos: Vector2)
signal perfect_action(kind: String, world_pos: Vector2)
signal player_defeated

@onready var sprite: Sprite2D = $Sprite2D
@onready var attack_area: Area2D = $AttackArea
@onready var hurt_box: Area2D = $HurtBox
@onready var aura_ring: Polygon2D = $AuraRing

var team_ids: Array[String] = []
var active_idx: int = 0
var team_hp: Dictionary = {}
var team_max_hp: Dictionary = {}
var team_energy: Dictionary = {}
var skill_cooldowns: Dictionary = {}

var current_fuel: String = "eclats" # eclats | combustion | extraction
var overheat: float = 0.0
var backlash_timer: float = 0.0

var facing: Vector2 = Vector2.RIGHT
var state: String = "idle" # idle, walk, dash, parry, attack, skill, ultimate, hurt, ko
var anim_timer: float = 0.0
var anim_frame: int = 0

var combo_step: int = 0
var combo_reset_timer: float = 0.0
var action_lock_timer: float = 0.0
var dodge_timer: float = 0.0
var dodge_cooldown: float = 0.0
var perfect_dodge_window: float = 0.0
var parry_window: float = 0.0
var parry_cooldown: float = 0.0
var invuln_timer: float = 0.0

var _sheet_cache: Dictionary = {}
var _hit_flash_mat: ShaderMaterial


func _ready() -> void:
	var sh := load("res://shaders/pixel_hit_flash.gdshader")
	if sh:
		_hit_flash_mat = ShaderMaterial.new()
		_hit_flash_mat.shader = sh
		sprite.material = _hit_flash_mat
	init_team(ProgressionManager.state.get("active_team", ["seraphine"]))


func init_team(ids: Array) -> void:
	team_ids.clear()
	team_hp.clear()
	team_max_hp.clear()
	team_energy.clear()
	skill_cooldowns.clear()
	for cid in ids:
		var s_cid := str(cid)
		team_ids.append(s_cid)
		var st := ProgressionManager.get_effective_stats(s_cid)
		team_max_hp[s_cid] = int(st["hp"])
		team_hp[s_cid] = int(st["hp"])
		team_energy[s_cid] = 40.0
		skill_cooldowns[s_cid] = 0.0
	if team_ids.is_empty():
		team_ids.append("seraphine")
		team_max_hp["seraphine"] = 1180
		team_hp["seraphine"] = 1180
		team_energy["seraphine"] = 40.0
		skill_cooldowns["seraphine"] = 0.0
	active_idx = 0
	_load_active_sprite()
	active_char_changed.emit(get_active_id(), active_idx)
	hp_changed.emit(team_hp)


func get_active_id() -> String:
	if team_ids.is_empty():
		return "seraphine"
	return team_ids[clampi(active_idx, 0, team_ids.size() - 1)]


func get_active_char() -> Dictionary:
	return GameData.get_character(get_active_id())


func get_active_stats() -> Dictionary:
	return ProgressionManager.get_effective_stats(get_active_id())


func _load_active_sprite() -> void:
	var c := get_active_char()
	var path: String = c.get("assets", {}).get("spritesheet", "")
	if path == "":
		return
	if not _sheet_cache.has(path) and ResourceLoader.exists(path):
		_sheet_cache[path] = load(path)
	if _sheet_cache.has(path):
		sprite.texture = _sheet_cache[path]
		sprite.hframes = 6
		sprite.vframes = 7
		sprite.frame = 0
	var disc_col := Color(GameData.disciplines.get(c.get("discipline", "reliure"), {}).get("color", "#C8D4E6"))
	aura_ring.color = Color(disc_col.r, disc_col.g, disc_col.b, 0.28)


func _physics_process(delta: float) -> void:
	# Cooldowns & timers
	for cid in skill_cooldowns.keys():
		if skill_cooldowns[cid] > 0.0:
			skill_cooldowns[cid] = maxf(0.0, skill_cooldowns[cid] - delta)
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0
	if dodge_cooldown > 0.0:
		dodge_cooldown -= delta
	if parry_cooldown > 0.0:
		parry_cooldown -= delta
	if perfect_dodge_window > 0.0:
		perfect_dodge_window -= delta
	if parry_window > 0.0:
		parry_window -= delta
	if invuln_timer > 0.0:
		invuln_timer -= delta

	# Gestion Surcharge / Contrecoup
	if backlash_timer > 0.0:
		backlash_timer -= delta
		if backlash_timer <= 0.0:
			AudioManager.set_backlash_muffle(false)
			overheat = 0.0
	elif current_fuel != "combustion" and overheat > 0.0:
		overheat = maxf(0.0, overheat - delta * 12.0)
	fuel_changed.emit(current_fuel, overheat, backlash_timer)

	if action_lock_timer > 0.0:
		action_lock_timer -= delta
		if dodge_timer > 0.0:
			dodge_timer -= delta
			velocity = facing * 340.0
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 900.0 * delta)
		move_and_slide()
		_update_animation(delta)
		return

	# Déplacement 8 directions
	var move_vec := InputManager.get_move_vector()
	var spd_mult := float(get_active_stats().get("spd", 1.0))
	if backlash_timer > 0.0:
		spd_mult *= 0.85
	var base_speed := 175.0 * spd_mult
	velocity = move_vec * base_speed
	if move_vec.length() > 0.1:
		facing = move_vec.normalized()
		sprite.flip_h = facing.x < -0.05
		state = "walk"
	else:
		state = "idle"
	move_and_slide()
	attack_area.position = facing * 26.0

	_handle_combat_inputs()
	_update_animation(delta)


func _handle_combat_inputs() -> void:
	if Input.is_action_just_pressed("cycle_fuel"):
		cycle_fuel()
	if Input.is_action_just_pressed("dodge") and dodge_cooldown <= 0.0:
		perform_dodge()
		return
	if Input.is_action_just_pressed("parry") and parry_cooldown <= 0.0:
		perform_parry()
		return
	if Input.is_action_just_pressed("ultimate"):
		perform_ultimate()
		return
	if Input.is_action_just_pressed("skill"):
		perform_skill()
		return
	if Input.is_action_just_pressed("attack"):
		perform_attack()
		return
	for i in range(4):
		if Input.is_action_just_pressed("switch_%d" % (i + 1)):
			switch_to(i)
			return


func cycle_fuel() -> void:
	var order := ["eclats", "combustion", "extraction"]
	var idx := (order.find(current_fuel) + 1) % order.size()
	current_fuel = order[idx]
	AudioManager.play_sfx("fuel_switch")
	fuel_changed.emit(current_fuel, overheat, backlash_timer)


func switch_to(idx: int) -> void:
	if idx < 0 or idx >= team_ids.size() or idx == active_idx:
		return
	var target_id := team_ids[idx]
	if int(team_hp.get(target_id, 0)) <= 0:
		return
	active_idx = idx
	_load_active_sprite()
	active_char_changed.emit(target_id, active_idx)
	# Attaque d'entrée fluide au switch
	AudioManager.play_sfx("attack_slash")
	_strike_enemies(1.15, 42.0, false)


func perform_dodge() -> void:
	var move_vec := InputManager.get_move_vector()
	if move_vec.length() > 0.1:
		facing = move_vec.normalized()
		sprite.flip_h = facing.x < -0.05
	var alaric_bonus := 0.06 if ("alaric" in team_ids) else 0.0
	dodge_timer = 0.19
	action_lock_timer = 0.21
	dodge_cooldown = 0.55
	perfect_dodge_window = 0.18 + alaric_bonus
	invuln_timer = 0.22
	state = "dash"
	anim_frame = 0
	AudioManager.play_sfx("dodge_whoosh")


func perform_parry() -> void:
	var alaric_bonus := 0.06 if ("alaric" in team_ids) else 0.0
	parry_window = 0.18 + alaric_bonus
	parry_cooldown = 0.70
	action_lock_timer = 0.22
	state = "parry"
	anim_frame = 0
	AudioManager.play_sfx("ui_click")


func perform_attack() -> void:
	var c := get_active_char()
	var mults: Array = c.get("kit", {}).get("combo", {}).get("multipliers", [0.85, 1.0, 1.45])
	var mult := float(mults[combo_step % mults.size()])
	combo_step = (combo_step + 1) % 3
	combo_reset_timer = 1.05
	action_lock_timer = 0.18
	state = "attack"
	anim_frame = combo_step * 2
	AudioManager.play_sfx("attack_heavy" if combo_step == 0 else "attack_slash")
	var atk_range := 76.0 if c.get("range", "melee") == "ranged" else 52.0
	_strike_enemies(mult, atk_range, combo_step == 0)


func perform_skill() -> void:
	var cid := get_active_id()
	if float(skill_cooldowns.get(cid, 0.0)) > 0.0:
		return
	var c := get_active_char()
	var sk: Dictionary = c.get("kit", {}).get("skill", {})
	var cd := float(sk.get("cooldown", 5.0))
	var prog := ProgressionManager.get_char_progress(cid)
	if int(prog.get("constellation", 0)) >= 1:
		cd *= 0.85
	skill_cooldowns[cid] = cd
	action_lock_timer = 0.28
	state = "skill"
	anim_frame = 0
	AudioManager.play_sfx("skill_cast")
	var mult := float(sk.get("mult", 1.9))
	if int(prog.get("constellation", 0)) >= 1:
		mult *= 1.2
	_strike_enemies(mult, 95.0, true)

	# Soin pour les persos Support
	if c.get("role", "") == "Support":
		_heal_team(int(float(team_max_hp[cid]) * 0.18))


func perform_ultimate() -> void:
	var cid := get_active_id()
	if float(team_energy.get(cid, 0.0)) < 100.0:
		return
	team_energy[cid] = 0.0
	var c := get_active_char()
	var ult: Dictionary = c.get("kit", {}).get("ultimate", {})
	action_lock_timer = 0.45
	invuln_timer = 0.90
	state = "ultimate"
	anim_frame = 0
	AudioManager.play_sfx("ultimate_cutin")
	ultimate_cutin.emit(c)
	_strike_enemies(float(ult.get("mult", 4.5)), 150.0, true)
	if c.get("role", "") == "Support":
		_heal_team(int(float(team_max_hp[cid]) * 0.30))
		if backlash_timer > 0.0:
			backlash_timer = 0.0
			AudioManager.set_backlash_muffle(false)


func _strike_enemies(skill_mult: float, radius: float, is_heavy: bool) -> void:
	var c := get_active_char()
	var st := get_active_stats()
	var fuel_cfg: Dictionary = GameData.fuels.get(current_fuel, {})
	var fuel_dmg := float(fuel_cfg.get("dmg_mult", 1.0))
	var energy_mult := float(fuel_cfg.get("energy_gain", 1.0))
	var disc: String = c.get("discipline", "reliure")

	var hit_any := false
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			continue
		var d := global_position.distance_to(body.global_position)
		if d <= radius:
			hit_any = true
			var is_crit := randf() < float(st.get("crit_rate", 0.08))
			var crit_m := float(st.get("crit_dmg", 1.5)) if is_crit else 1.0
			var dmg := int(float(st["atk"]) * skill_mult * fuel_dmg * crit_m)
			if body.has_method("apply_hit"):
				var rx: Dictionary = body.apply_hit(dmg, disc, is_crit, (body.global_position - global_position).normalized() * (130.0 if is_heavy else 55.0))
				if not rx.is_empty():
					reaction_triggered.emit(rx, body.global_position)
					AudioManager.play_sfx("reaction_trigger")
					# Bonus C2/Passif sur réaction
					if rx.get("effect", "") == "heal_pulse":
						_heal_team(80)
					elif rx.get("effect", "") == "energy_refund":
						_add_energy_all(15.0)
			if is_heavy:
				AudioManager.play_sfx("hit_impact")

	if hit_any:
		var cid := get_active_id()
		team_energy[cid] = minf(100.0, float(team_energy.get(cid, 0.0)) + (11.0 * energy_mult))
		var heat := float(fuel_cfg.get("overheat_per_hit", 0.0))
		if heat > 0.0 and backlash_timer <= 0.0:
			overheat += heat
			if overheat >= 100.0:
				overheat = 100.0
				backlash_timer = 6.0
				AudioManager.set_backlash_muffle(true)
				AudioManager.play_sfx("backlash_trigger")


func _add_energy_all(amt: float) -> void:
	for cid in team_ids:
		team_energy[cid] = minf(100.0, float(team_energy.get(cid, 0.0)) + amt)


func _heal_team(amt: int) -> void:
	for cid in team_ids:
		var cur := int(team_hp.get(cid, 0))
		if cur > 0:
			team_hp[cid] = mini(int(team_max_hp[cid]), cur + amt)
	hp_changed.emit(team_hp)


func take_damage(raw_dmg: int, attacker: Node2D = null) -> void:
	if parry_window > 0.0:
		# PARADE PARFAITE !
		parry_window = 0.0
		invuln_timer = 0.45
		AudioManager.play_sfx("perfect_parry")
		perfect_action.emit("PARADE PARFAITE", global_position)
		_add_energy_all(22.0)
		if attacker and is_instance_valid(attacker) and attacker.has_method("stagger_from_parry"):
			attacker.stagger_from_parry()
		return

	if perfect_dodge_window > 0.0:
		# ESQUIVE PARFAITE -> Heure Blanche ralentie 1.2s !
		perfect_dodge_window = 0.0
		invuln_timer = 0.65
		AudioManager.play_sfx("perfect_dodge")
		perfect_action.emit("ESQUIVE PARFAITE", global_position)
		_add_energy_all(18.0)
		Engine.time_scale = 0.35
		get_tree().create_timer(0.42, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
		return

	if invuln_timer > 0.0:
		return

	var st := get_active_stats()
	var def_val := float(st.get("def", 80))
	if current_fuel == "extraction":
		def_val *= 0.80
	var reduced := maxi(8, int(float(raw_dmg) * (100.0 / (100.0 + def_val))))
	var cid := get_active_id()
	team_hp[cid] = maxi(0, int(team_hp.get(cid, 0)) - reduced)
	invuln_timer = 0.40
	state = "hurt"
	action_lock_timer = 0.16
	AudioManager.play_sfx("player_hurt")
	_flash_hit()
	hp_changed.emit(team_hp)

	if int(team_hp[cid]) <= 0:
		# Bascule auto vers un allié vivant sinon défaite
		for i in range(team_ids.size()):
			if int(team_hp.get(team_ids[i], 0)) > 0:
				switch_to(i)
				return
		state = "ko"
		player_defeated.emit()


func _flash_hit() -> void:
	if _hit_flash_mat:
		_hit_flash_mat.set_shader_parameter("flash_amount", 0.9)
		var tw := create_tween()
		tw.tween_property(_hit_flash_mat, "shader_parameter/flash_amount", 0.0, 0.18)


func _update_animation(delta: float) -> void:
	anim_timer += delta
	var fps := 12.0 if state in ["walk", "attack", "skill", "ultimate"] else 7.0
	if anim_timer >= 1.0 / fps:
		anim_timer = 0.0
		anim_frame = (anim_frame + 1) % 6

	var row := 0
	var col := anim_frame
	match state:
		"idle":
			row = 0
		"walk":
			row = 1
		"dash":
			row = 2
			col = anim_frame % 3
		"parry":
			row = 2
			col = 3 + (anim_frame % 3)
		"attack":
			row = 3
		"skill":
			row = 4
		"ultimate":
			row = 5
		"hurt":
			row = 6
			col = anim_frame % 2
		"ko":
			row = 6
			col = 2 + mini(2, anim_frame)

	sprite.frame = row * 6 + col
