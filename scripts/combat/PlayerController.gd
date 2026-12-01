extends CharacterBody2D
class_name PlayerController
## Contrôleur Action-RPG 2D V3.0 Studio :
## - Projectiles réels + arcs SlashVFX pixel art + Hitstop 0.04s + 3 fantômes de dash
## - Esquive Parfaite (slow-mo), Parade Parfaite (brise-posture), Combo/Style & Tutoriel
## - Application des 24 Passifs, Constellations C1-C6, Sets 2p/4p et Bénédictions Faille.

signal hp_changed(team_hp: Dictionary)
signal active_char_changed(char_id: String, index: int)
signal fuel_changed(fuel_id: String, overheat: float, backlash_left: float)
signal ultimate_cutin(char_data: Dictionary)
signal reaction_triggered(reaction: Dictionary, world_pos: Vector2)
signal perfect_action(kind: String, world_pos: Vector2)
signal combo_hit(hits: int)
signal action_performed(kind: String)
signal camera_shake(amount: float)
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
var switch_resonance_cd: Dictionary = {}
var rift_perks: Array = []

var current_fuel: String = "eclats" # eclats | combustion | extraction
var overheat: float = 0.0
var backlash_timer: float = 0.0
var alba_immune_used: bool = false
var darius_save_cd: float = 0.0
var c6_crit_buff: float = 0.0
var c2_atk_buff: float = 0.0
var aurelia_stacks: int = 0
var shield_hp: int = 0
var reaction_atk_buff: float = 0.0
var meridien_haste_timer: float = 0.0
var quai13_next_ally_ready: bool = false
var quai13_atk_buff: float = 0.0
var lanterne_atk_buff: float = 0.0
var poussiere_or_cd: float = 0.0
var seraphine_atk_buff: float = 0.0
var viktorien_atk_buff: float = 0.0

var facing: Vector2 = Vector2.RIGHT
var state: String = "idle"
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
var _hitstop_active: bool = false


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
	switch_resonance_cd.clear()
	alba_immune_used = false
	overheat = 0.0
	backlash_timer = 0.0
	darius_save_cd = 0.0
	c6_crit_buff = 0.0
	c2_atk_buff = 0.0
	aurelia_stacks = 0
	shield_hp = 0
	reaction_atk_buff = 0.0
	meridien_haste_timer = 0.0
	quai13_next_ally_ready = false
	quai13_atk_buff = 0.0
	lanterne_atk_buff = 0.0
	poussiere_or_cd = 0.0
	seraphine_atk_buff = 0.0
	viktorien_atk_buff = 0.0
	state = "idle"
	action_lock_timer = 0.0
	invuln_timer = 0.0
	AudioManager.set_backlash_muffle(false)
	for cid in ids:
		var s_cid := str(cid)
		team_ids.append(s_cid)
		var st := ProgressionManager.get_effective_stats(s_cid)
		team_max_hp[s_cid] = int(st["hp"])
		team_hp[s_cid] = int(st["hp"])
		team_energy[s_cid] = 45.0
		skill_cooldowns[s_cid] = 0.0
		switch_resonance_cd[s_cid] = 0.0
	if team_ids.is_empty():
		team_ids.append("seraphine")
		team_max_hp["seraphine"] = 1180
		team_hp["seraphine"] = 1180
		team_energy["seraphine"] = 45.0
		skill_cooldowns["seraphine"] = 0.0
		switch_resonance_cd["seraphine"] = 0.0
	active_idx = 0
	_load_active_sprite()
	_refresh_fuel_aura()
	active_char_changed.emit(get_active_id(), active_idx)
	hp_changed.emit(team_hp)


func get_active_id() -> String:
	return "seraphine" if team_ids.is_empty() else team_ids[clampi(active_idx, 0, team_ids.size() - 1)]


func get_active_char() -> Dictionary:
	return GameData.get_character(get_active_id())


func get_active_stats() -> Dictionary:
	return ProgressionManager.get_effective_stats(get_active_id())


func _load_active_sprite() -> void:
	var c := get_active_char()
	var path: String = str(c.get("assets", {}).get("spritesheet", ""))
	if path != "" and not _sheet_cache.has(path) and ResourceLoader.exists(path):
		_sheet_cache[path] = load(path)
	if _sheet_cache.has(path):
		sprite.texture = _sheet_cache[path]
		sprite.hframes = 6
		sprite.vframes = 7
		sprite.frame = 0
	_refresh_fuel_aura()


func _refresh_fuel_aura() -> void:
	var fcol := Color(GameData.fuels.get(current_fuel, {}).get("color", "#A6C0F0"))
	aura_ring.color = Color(fcol.r, fcol.g, fcol.b, 0.44 if current_fuel != "eclats" else 0.25)


func _nearest_enemy_dir() -> Vector2:
	var best_d := 340.0
	var best_dir := facing
	for e in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(e):
			continue
		var dist := global_position.distance_to(e.global_position)
		if dist < best_d:
			best_d = dist
			best_dir = (e.global_position - global_position).normalized()
	return best_dir


func _physics_process(delta: float) -> void:
	for cid in skill_cooldowns.keys():
		if skill_cooldowns[cid] > 0.0:
			skill_cooldowns[cid] = maxf(0.0, skill_cooldowns[cid] - delta)
	for cid in switch_resonance_cd.keys():
		if switch_resonance_cd[cid] > 0.0:
			switch_resonance_cd[cid] = maxf(0.0, switch_resonance_cd[cid] - delta)
	if combo_reset_timer > 0.0:
		combo_reset_timer -= delta
		if combo_reset_timer <= 0.0:
			combo_step = 0
	for t_ref in ["dodge_cooldown", "parry_cooldown", "perfect_dodge_window", "parry_window", "invuln_timer", "darius_save_cd", "c6_crit_buff", "c2_atk_buff", "reaction_atk_buff", "meridien_haste_timer", "quai13_atk_buff", "lanterne_atk_buff", "poussiere_or_cd", "seraphine_atk_buff", "viktorien_atk_buff"]:
		if get(t_ref) > 0.0:
			set(t_ref, maxf(0.0, float(get(t_ref)) - delta))

	if backlash_timer > 0.0:
		backlash_timer -= delta
		if backlash_timer <= 0.0:
			AudioManager.set_backlash_muffle(false)
			overheat = 0.0
	elif current_fuel != "combustion" and overheat > 0.0:
		overheat = maxf(0.0, overheat - delta * 14.0)
	fuel_changed.emit(current_fuel, overheat, backlash_timer)

	if action_lock_timer > 0.0:
		action_lock_timer -= delta
		if dodge_timer > 0.0:
			dodge_timer -= delta
			velocity = facing * 380.0
		else:
			velocity = velocity.move_toward(Vector2.ZERO, 950.0 * delta)
		move_and_slide()
		_update_animation(delta)
		return

	var move_vec := InputManager.get_move_vector()
	var spd_mult := float(get_active_stats().get("spd", 1.0))
	if meridien_haste_timer > 0.0:
		spd_mult += 0.15
	if get_active_id() == "kaelen" and current_fuel == "combustion":
		spd_mult += 0.16
	if backlash_timer > 0.0:
		spd_mult *= 0.85
	velocity = move_vec * (186.0 * spd_mult)
	if move_vec.length() > 0.1:
		facing = move_vec.normalized()
		sprite.flip_h = facing.x < -0.05
		state = "walk"
	else:
		state = "idle"
	move_and_slide()
	attack_area.position = facing * 28.0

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
	current_fuel = order[(order.find(current_fuel) + 1) % order.size()]
	AudioManager.play_sfx("fuel_switch")
	_refresh_fuel_aura()
	fuel_changed.emit(current_fuel, overheat, backlash_timer)
	action_performed.emit("fuel")


func switch_to(idx: int) -> void:
	if idx < 0 or idx >= team_ids.size() or idx == active_idx:
		return
	var target_id: String = team_ids[idx]
	if int(team_hp.get(target_id, 0)) <= 0:
		return
	active_idx = idx
	_load_active_sprite()
	if quai13_next_ally_ready:
		quai13_next_ally_ready = false
		quai13_atk_buff = 8.0
	active_char_changed.emit(get_active_id(), active_idx)
	if float(switch_resonance_cd.get(target_id, 0.0)) <= 0.0:
		switch_resonance_cd[target_id] = 4.0
		invuln_timer = maxf(invuln_timer, 0.35)
		team_energy[target_id] = minf(100.0, float(team_energy.get(target_id, 0.0)) + 10.0)
		var dcol := Color(GameData.disciplines.get(get_active_char().get("discipline", "reliure"), {}).get("color", "#FFE27A"))
		AudioManager.play_sfx("skill_cast")
		_spawn_vfx("reaction_burst", global_position, dcol, 0.0, 1.55)
		perfect_action.emit("RELAIS MNÉSIQUE !", global_position)
		_strike_enemies(1.45, 108.0, true)
	else:
		AudioManager.play_sfx("attack_slash")
		_strike_enemies(1.15, 64.0, false)


func perform_dodge() -> void:
	if dodge_cooldown > 0.0:
		return
	var move_vec := InputManager.get_move_vector()
	if move_vec.length() > 0.1:
		facing = move_vec.normalized()
		sprite.flip_h = facing.x < -0.05
	var alaric_bonus := 0.06 if ("alaric" in team_ids) else 0.0
	dodge_timer = 0.20
	action_lock_timer = 0.21
	dodge_cooldown = 0.52
	perfect_dodge_window = 0.19 + alaric_bonus
	invuln_timer = 0.24
	state = "dash"
	anim_frame = 0
	AudioManager.play_sfx("dodge_whoosh")
	_spawn_vfx("slash_arc", global_position, Color(0.65, 0.85, 1.0, 0.55), facing.angle() + PI, 0.9)
	_spawn_dash_afterimages()
	action_performed.emit("dodge")


func _spawn_dash_afterimages() -> void:
	if sprite.texture == null or get_parent() == null:
		return
	var disc: String = str(get_active_char().get("discipline", "reliure"))
	var dcol := Color(GameData.disciplines.get(disc, {}).get("color", "#7CC6FE"))
	for k in range(3):
		var ghost := Sprite2D.new()
		ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ghost.texture = sprite.texture
		ghost.hframes = 6
		ghost.vframes = 7
		ghost.frame = sprite.frame
		ghost.flip_h = sprite.flip_h
		ghost.scale = sprite.scale
		ghost.global_position = sprite.global_position - facing * float(k * 10)
		ghost.modulate = Color(dcol.r, dcol.g, dcol.b, 0.52 - float(k) * 0.12)
		get_parent().add_child(ghost)
		var tw := create_tween()
		tw.tween_property(ghost, "modulate:a", 0.0, 0.22)
		tw.tween_callback(ghost.queue_free)


func perform_parry() -> void:
	if parry_cooldown > 0.0:
		return
	var alaric_bonus := 0.06 if ("alaric" in team_ids) else 0.0
	parry_window = 0.21 + alaric_bonus
	parry_cooldown = 0.65
	action_lock_timer = 0.22
	state = "parry"
	anim_frame = 0
	AudioManager.play_sfx("ui_click")
	_spawn_vfx("reaction_burst", global_position + facing * 14.0, Color("#F2E29B"), 0.0, 0.8)
	action_performed.emit("parry")


func perform_attack() -> void:
	var c := get_active_char()
	var aim := _nearest_enemy_dir()
	facing = aim
	sprite.flip_h = aim.x < -0.05
	var cid := get_active_id()
	var c_lvl: int = int(ProgressionManager.get_char_progress(cid).get("constellation", 0))
	var mults: Array = c.get("kit", {}).get("combo", {}).get("multipliers", [0.85, 1.0, 1.45])
	var mult := float(mults[combo_step % mults.size()]) * (1.12 if c_lvl >= 3 else 1.0)
	var is_third := (combo_step == 2)
	combo_step = (combo_step + 1) % 3
	combo_reset_timer = 1.15
	action_lock_timer = 0.17 * (0.78 if meridien_haste_timer > 0.0 else 1.0)
	state = "attack"
	anim_frame = combo_step * 2
	var disc: String = str(c.get("discipline", "reliure"))
	var dcol := Color(GameData.disciplines.get(disc, {}).get("color", "#FFFFFF"))

	if c.get("range", "melee") == "ranged" or (c.get("range", "melee") == "mid" and is_third):
		AudioManager.play_sfx("projectile_fire")
		var proj_spd: float = 360.0 * (1.12 if c_lvl >= 3 else 1.0)
		_fire_projectile(aim, mult, proj_spd, 2 if is_third else 1, "normal")
	else:
		AudioManager.play_sfx("attack_heavy" if is_third else "attack_slash")
		_spawn_vfx("slash_arc", global_position + aim * 26.0, dcol, aim.angle(), 1.2 if is_third else 0.95)
		var atk_rad: float = 72.0 * (1.12 if c_lvl >= 3 else 1.0)
		_strike_enemies(mult, atk_rad, is_third, "normal")
	action_performed.emit("attack")


func perform_skill() -> void:
	var cid := get_active_id()
	if float(skill_cooldowns.get(cid, 0.0)) > 0.0:
		return
	var c := get_active_char()
	var sk: Dictionary = c.get("kit", {}).get("skill", {})
	var cd := float(sk.get("cooldown", 5.0))
	var prog := ProgressionManager.get_char_progress(cid)
	var c_lvl: int = int(prog.get("constellation", 0))
	if c_lvl >= 1:
		cd *= 0.85
	skill_cooldowns[cid] = cd
	action_lock_timer = 0.26 * (0.78 if meridien_haste_timer > 0.0 else 1.0)
	state = "skill"
	anim_frame = 0
	AudioManager.play_sfx("skill_cast")
	var mult: float = float(sk.get("mult", 1.9)) * (1.2 if c_lvl >= 1 else 1.0) * (1.18 if c_lvl >= 3 else 1.0)
	var disc: String = str(c.get("discipline", "reliure"))
	var dcol := Color(GameData.disciplines.get(disc, {}).get("color", "#FFFFFF"))
	_spawn_vfx("reaction_burst", global_position, dcol, 0.0, 1.45)

	if c.get("range", "melee") == "ranged":
		var aim := _nearest_enemy_dir()
		for ang_off in [-0.22, 0.0, 0.22]:
			_fire_projectile(aim.rotated(ang_off), mult * 0.65, 390.0, 2, "skill")
	else:
		_strike_enemies(mult, 114.0, true, "skill")

	if c.get("role", "") == "Support":
		var heal_pct := 0.22 if (cid == "iris" and "seraphine" in team_ids) else 0.18
		_heal_team(int(float(team_max_hp[cid]) * heal_pct))
	action_performed.emit("skill")


func perform_ultimate() -> void:
	var cid := get_active_id()
	if float(team_energy.get(cid, 0.0)) < 100.0:
		return
	team_energy[cid] = 0.0
	var c := get_active_char()
	var ult: Dictionary = c.get("kit", {}).get("ultimate", {})
	var prog := ProgressionManager.get_char_progress(cid)
	var c_lvl := int(prog.get("constellation", 0))
	action_lock_timer = 0.44
	invuln_timer = 0.95
	state = "ultimate"
	anim_frame = 0
	AudioManager.play_sfx("ultimate_cutin")
	ultimate_cutin.emit(c)
	camera_shake.emit(8.5)
	if c_lvl >= 6:
		c6_crit_buff = 12.0

	var disc: String = str(c.get("discipline", "reliure"))
	var dcol := Color(GameData.disciplines.get(disc, {}).get("color", "#FFFFFF"))
	_spawn_vfx("reaction_burst", global_position, dcol, 0.0, 2.3)
	if c_lvl >= 6:
		var prime_disc: String = "echo_pur" if disc != "echo_pur" else "reliure"
		for body in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(body) and not body.is_queued_for_deletion() and global_position.distance_to(body.global_position) <= 185.0:
				var cur_p: String = str(body.get("primed_discipline"))
				if cur_p == "" or cur_p == disc:
					body.set("primed_discipline", prime_disc)
					body.set("prime_timer", 8.0)
	_strike_enemies(float(ult.get("mult", 4.5)) * (1.18 if c_lvl >= 5 else 1.0), 185.0, true, "ultimate")
	if int(get_active_stats().get("active_sets", {}).get("set_quai_13", 0)) >= 4:
		quai13_next_ally_ready = true

	if disc == "horlogerie":
		for body in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(body) and global_position.distance_to(body.global_position) <= 340.0:
				body.set("stagger_timer", maxf(float(body.get("stagger_timer")), 1.8))

	if c.get("role", "") == "Support":
		_heal_team(int(float(team_max_hp[cid]) * 0.32))
		if backlash_timer > 0.0:
			backlash_timer = 0.0
			AudioManager.set_backlash_muffle(false)
	if cid == "iris":
		for k in skill_cooldowns.keys():
			skill_cooldowns[k] = 0.0
	action_performed.emit("ultimate")


func _compute_damage(skill_mult: float, target_is_boss: bool, attack_kind: String = "normal", target_primed: bool = false) -> Dictionary:
	var cid := get_active_id()
	var st := get_active_stats()
	var active_sets: Dictionary = st.get("active_sets", {})
	var fuel_cfg: Dictionary = GameData.fuels.get(current_fuel, {})
	var fuel_dmg := float(fuel_cfg.get("dmg_mult", 1.0))

	var final_mult := skill_mult
	if attack_kind == "skill":
		final_mult *= (1.0 + float(st.get("skill_dmg_bonus", 0.0)))
	elif attack_kind == "ultimate":
		final_mult *= (1.0 + float(st.get("ult_dmg_bonus", 0.0)))

	var atk_val := float(st["atk"])
	if c2_atk_buff > 0.0:
		atk_val *= 1.15
	if reaction_atk_buff > 0.0:
		atk_val *= 1.15
	if quai13_atk_buff > 0.0:
		atk_val *= 1.30
	if lanterne_atk_buff > 0.0:
		atk_val *= 1.16
	if seraphine_atk_buff > 0.0:
		atk_val *= 1.18
	if viktorien_atk_buff > 0.0:
		atk_val *= 1.30
	if cid == "maelis" and shield_hp > 0:
		atk_val *= 1.18
	if cid == "celeste" and int(team_hp.get(cid, 0)) < int(team_max_hp.get(cid, 1)) * 0.5:
		atk_val *= 1.28
	if cid == "hadrien" and current_fuel == "extraction":
		atk_val *= 1.22
	if cid == "aurelia":
		atk_val *= (1.0 + 0.12 * float(aurelia_stacks))
	if (cid == "soren" or cid == "maelis") and ("soren" in team_ids and "maelis" in team_ids):
		atk_val *= 1.15
	if (cid == "seraphine" or cid == "iris") and ("seraphine" in team_ids and "iris" in team_ids):
		atk_val *= 1.20
	if target_is_boss and cid == "veronica":
		atk_val *= 1.30
	elif target_is_boss and cid == "eleonore":
		atk_val *= 1.20
	for pk in rift_perks:
		if "ATQ" in str(pk):
			atk_val *= 1.15

	var crit_rate := float(st.get("crit_rate", 0.08))
	if cid == "julien":
		crit_rate += 0.15
	if cid == "kaelen" and current_fuel == "combustion":
		crit_rate += 0.15
	for pk in rift_perks:
		if "Crit" in str(pk):
			crit_rate += 0.15
	var is_crit := randf() < crit_rate
	var crit_bonus := 0.40 if c6_crit_buff > 0.0 else 0.0
	if cid == "isolde" and target_primed:
		crit_bonus += 0.25
	if current_fuel == "combustion" and int(active_sets.get("set_cendre_aube", 0)) >= 4:
		crit_bonus += 0.35
	var crit_m := (float(st.get("crit_dmg", 1.5)) + crit_bonus) if is_crit else 1.0

	var dmg := int(atk_val * final_mult * fuel_dmg * crit_m)
	return {"dmg": dmg, "crit": is_crit}


func _grant_shield(base_amt: int) -> void:
	var st := get_active_stats()
	var mult := 1.0 + float(st.get("heal_bonus", 0.0))
	if "yuna" in team_ids:
		mult *= 1.20
	var final_amt := maxi(1, int(float(base_amt) * mult))
	shield_hp = maxi(shield_hp, final_amt)


func _fire_projectile(dir: Vector2, skill_mult: float, spd: float, pierce: int, attack_kind: String = "normal") -> void:
	var c := get_active_char()
	var res := _compute_damage(skill_mult, false, attack_kind)
	var proj := CombatProjectile.new()
	proj.setup(global_position + dir * 18.0, dir, spd, int(res["dmg"]), true, str(c.get("discipline", "echo_pur")), bool(res["crit"]), pierce, skill_mult, attack_kind)
	get_parent().add_child(proj)


func _handle_reaction_effects(rx: Dictionary, body: Node2D, _disc: String) -> void:
	var rx_key: String = str(rx.get("key", rx.get("name", "")))
	ProgressionManager.record_reaction_discovered(rx_key)
	reaction_triggered.emit(rx, body.global_position)
	AudioManager.play_sfx("reaction_trigger")
	_spawn_vfx("reaction_burst", body.global_position, Color(rx.get("color", "#FFFFFF")), 0.0, 1.6)
	var cid := get_active_id()
	var st := get_active_stats()
	var active_sets: Dictionary = st.get("active_sets", {})
	if "aurelia" in team_ids and ("transmutation" in rx_key):
		aurelia_stacks = mini(3, aurelia_stacks + 1)
	if "seraphine" in team_ids and ("reliure" in rx_key):
		seraphine_atk_buff = 8.0
	if "orphee" in team_ids and ("echo_pur" in rx_key):
		_add_energy_all(8.0)
	var eff_name: String = str(rx.get("effect", ""))
	if eff_name == "heal_pulse":
		_heal_team(maxi(90, int(float(team_max_hp.get(cid, 1200)) * 0.08)))
	elif eff_name == "energy_refund":
		_add_energy_all(15.0)
		for k in skill_cooldowns.keys():
			skill_cooldowns[k] = maxf(0.0, float(skill_cooldowns[k]) - 1.5)
	elif eff_name == "shield_team":
		_grant_shield(int(float(team_max_hp.get(cid, 1000)) * 0.14))
		reaction_atk_buff = 8.0
	elif eff_name == "aoe_shock":
		var shock_dmg := int(float(st["atk"]) * 1.15 * (1.0 + float(st.get("reaction_bonus", 0.0))))
		for other in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(other) and not other.is_queued_for_deletion() and body.global_position.distance_to(other.global_position) <= 155.0:
				if other.has_method("_apply_raw_damage"):
					other._apply_raw_damage(shock_dmg, true, "Onde Temporelle", Color(rx.get("color", "#B888FF")))
				if other is CharacterBody2D:
					var push_dir: Vector2 = (other.global_position - body.global_position).normalized()
					if push_dir != Vector2.ZERO:
						(other as CharacterBody2D).velocity = push_dir * (85.0 if bool(other.get("is_boss")) else 220.0)
	elif eff_name == "white_hour_slow":
		for other in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(other) and not other.is_queued_for_deletion() and body.global_position.distance_to(other.global_position) <= 220.0:
				other.set("slow_timer", maxf(float(other.get("slow_timer")), 3.0))
	var debuff_dur := 7.2 if ("malachie" in team_ids) else 6.0
	if int(active_sets.get("set_fil_argent", 0)) >= 4 and ("reliure" in rx_key) and body.has_method("apply_def_debuff"):
		body.apply_def_debuff(debuff_dur)
	if "malachie" in team_ids and body.has_method("extend_debuffs"):
		body.extend_debuffs(1.20)
	if int(active_sets.get("set_valserose", 0)) >= 4 and ("transmutation" in rx_key):
		team_energy[cid] = minf(100.0, float(team_energy.get(cid, 0.0)) + 6.0)


func _try_poussiere_or_proc(body: Node2D, st: Dictionary) -> void:
	var active_sets: Dictionary = st.get("active_sets", {})
	if int(active_sets.get("set_poussiere_or", 0)) >= 4 and poussiere_or_cd <= 0.0 and is_instance_valid(body) and body.has_method("_apply_raw_damage"):
		poussiere_or_cd = 10.0
		body._apply_raw_damage(int(float(st["atk"]) * 1.40), true, "Réplique d'Or", Color("#C9AE74"))


func handle_projectile_hit(body: Node2D, skill_mult: float, disc: String, is_reflected: bool, base_damage_override: int, attack_kind: String, knockback: Vector2) -> void:
	if not is_instance_valid(body) or not body.has_method("apply_hit"):
		return
	var st := get_active_stats()
	var dmg := base_damage_override
	var crit := true
	var is_primed := str(body.get("primed_discipline")) != ""
	if not is_reflected:
		var res := _compute_damage(skill_mult, bool(body.get("is_boss")), attack_kind, is_primed)
		dmg = int(res["dmg"])
		crit = bool(res["crit"])
	var rx: Dictionary = body.apply_hit(dmg, disc, crit, knockback, (35.0 if is_reflected else 6.0), float(st.get("reaction_bonus", 0.0)))
	if not rx.is_empty():
		_handle_reaction_effects(rx, body, disc)
	_try_poussiere_or_proc(body, st)
	_on_hit_success(1)


func _strike_enemies(skill_mult: float, radius: float, is_heavy: bool, attack_kind: String = "normal") -> void:
	var c := get_active_char()
	var c_lvl: int = int(ProgressionManager.get_char_progress(get_active_id()).get("constellation", 0))
	var disc: String = str(c.get("discipline", "reliure"))
	var st := get_active_stats()
	var rx_bonus := float(st.get("reaction_bonus", 0.0))
	var hits := 0
	var had_crit := false
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body) or body.is_queued_for_deletion():
			continue
		if global_position.distance_to(body.global_position) <= radius:
			hits += 1
			var is_primed := str(body.get("primed_discipline")) != ""
			var res := _compute_damage(skill_mult, bool(body.get("is_boss")), attack_kind, is_primed)
			if bool(res["crit"]):
				had_crit = true
			if body.has_method("apply_hit"):
				var posture_dmg: float = 18.0 if is_heavy else 6.0
				if attack_kind == "ultimate":
					posture_dmg = 24.0 * (1.30 if (c_lvl >= 5 and bool(body.get("is_boss"))) else 1.0)
				var rx: Dictionary = body.apply_hit(int(res["dmg"]), disc, bool(res["crit"]), (body.global_position - global_position).normalized() * (135.0 if is_heavy else 55.0), posture_dmg, rx_bonus)
				if not rx.is_empty():
					_handle_reaction_effects(rx, body, disc)
				_try_poussiere_or_proc(body, st)
	if hits > 0:
		if is_heavy or had_crit:
			AudioManager.play_sfx("hit_impact")
			camera_shake.emit(5.0 if is_heavy else 3.5)
			_trigger_hitstop(0.04)
		_on_hit_success(hits)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	_hitstop_active = false


func _trigger_hitstop(duration: float = 0.04) -> void:
	if _hitstop_active or Engine.time_scale < 0.9:
		return
	_hitstop_active = true
	Engine.time_scale = 0.08
	get_tree().create_timer(duration, true, false, true).timeout.connect(func():
		Engine.time_scale = 1.0
		if is_instance_valid(self):
			_hitstop_active = false
	)


func _on_hit_success(hits: int) -> void:
	combo_hit.emit(hits)
	var cid := get_active_id()
	var st := get_active_stats()
	var fuel_cfg: Dictionary = GameData.fuels.get(current_fuel, {})
	var energy_mult := float(fuel_cfg.get("energy_gain", 1.0)) * float(st.get("energy_recharge", 1.0))
	if cid == "alba":
		energy_mult += 0.18
	for pk in rift_perks:
		if "Ultime" in str(pk):
			energy_mult += 0.20
	team_energy[cid] = minf(100.0, float(team_energy.get(cid, 0.0)) + (11.0 * hits * energy_mult))
	var heat := float(fuel_cfg.get("overheat_per_hit", 0.0))
	if heat > 0.0 and backlash_timer <= 0.0:
		overheat += heat
		if overheat >= 100.0:
			if cid == "alba" and not alba_immune_used:
				alba_immune_used = true
				overheat = 0.0
				perfect_action.emit("ÂME ARTIFICIELLE (Contrecoup annulé!)", global_position)
				return
			overheat = 100.0
			var prog := ProgressionManager.get_char_progress(cid)
			backlash_timer = 3.9 if int(prog.get("constellation", 0)) >= 4 else 6.0
			AudioManager.set_backlash_muffle(true)
			AudioManager.play_sfx("backlash_trigger")


func _add_energy_all(amt: float) -> void:
	for cid in team_ids:
		team_energy[cid] = minf(100.0, float(team_energy.get(cid, 0.0)) + amt)


func _heal_team(amt: int) -> void:
	var st := get_active_stats()
	var mult := 1.0 + float(st.get("heal_bonus", 0.0))
	var final_heal := maxi(1, int(float(amt) * mult))
	for cid in team_ids:
		var cur := int(team_hp.get(cid, 0))
		if cur > 0:
			team_hp[cid] = mini(int(team_max_hp[cid]), cur + final_heal)
	if int(st.get("active_sets", {}).get("set_lanterne", 0)) >= 4:
		lanterne_atk_buff = 8.0
	hp_changed.emit(team_hp)


func take_damage(raw_dmg: int, attacker: Node2D = null) -> String:
	var cid := get_active_id()
	var prog := ProgressionManager.get_char_progress(cid)
	var st := get_active_stats()
	if parry_window > 0.0:
		parry_window = 0.0
		invuln_timer = 0.55
		AudioManager.play_sfx("perfect_parry")
		ProgressionManager.record_stat("parries_total", 1)
		perfect_action.emit("PARADE PARFAITE!", global_position)
		camera_shake.emit(6.5)
		_trigger_hitstop(0.05)
		_spawn_vfx("reaction_burst", global_position, Color("#F2E29B"), 0.0, 1.9)
		_add_energy_all(25.0)
		if int(prog.get("constellation", 0)) >= 2:
			c2_atk_buff = 8.0
			_add_energy_all(10.0)
		if "eliott" in team_ids:
			_grant_shield(int(float(team_max_hp.get(cid, 1000)) * 0.14))
		if cid == "viktorien":
			viktorien_atk_buff = 8.0
		if int(st.get("active_sets", {}).get("set_porcelaine", 0)) >= 4:
			var wave_dmg := int(float(st.get("def", 80)) * 1.8)
			for body in get_tree().get_nodes_in_group("enemies"):
				if is_instance_valid(body) and global_position.distance_to(body.global_position) <= 150.0 and body.has_method("_apply_raw_damage"):
					body._apply_raw_damage(wave_dmg, true, "Onde Kintsugi", Color("#F5EFE8"))
		if attacker and is_instance_valid(attacker) and attacker.has_method("stagger_from_parry"):
			attacker.stagger_from_parry()
		return "parried"

	if perfect_dodge_window > 0.0:
		perfect_dodge_window = 0.0
		invuln_timer = 0.72
		AudioManager.play_sfx("perfect_dodge")
		ProgressionManager.record_stat("dodges_total", 1)
		perfect_action.emit("ESQUIVE PARFAITE!", global_position)
		_add_energy_all(18.0)
		if cid == "lyra":
			skill_cooldowns[cid] = maxf(0.0, float(skill_cooldowns.get(cid, 0.0)) - 2.5)
		if int(st.get("active_sets", {}).get("set_meridien", 0)) >= 4:
			meridien_haste_timer = 6.0
		if int(prog.get("constellation", 0)) >= 2:
			c2_atk_buff = 8.0
			_add_energy_all(10.0)
		Engine.time_scale = 0.35
		get_tree().create_timer(0.42, true, false, true).timeout.connect(func(): Engine.time_scale = 1.0)
		return "dodged"

	if invuln_timer > 0.0:
		return "invuln"

	var def_val := float(st.get("def", 80))
	if cid == "soren" and ("soren" in team_ids and "maelis" in team_ids):
		def_val *= 1.20
	if current_fuel == "extraction":
		def_val *= 0.80
	var reduced := maxi(8, int(float(raw_dmg) * (100.0 / (100.0 + def_val))))
	if "cassien" in team_ids and cid != "cassien" and int(team_hp.get("cassien", 0)) > int(team_max_hp.get("cassien", 1)) * 0.4:
		reduced = int(float(reduced) * 0.85)
	if cid == "dante" and velocity.length() < 15.0:
		reduced = int(float(reduced) * 0.75)
	for pk in rift_perks:
		if "Souffle" in str(pk):
			reduced = int(float(reduced) * 0.88)
			break
	if shield_hp > 0:
		var absorbed := mini(shield_hp, reduced)
		shield_hp -= absorbed
		reduced -= absorbed

	team_hp[cid] = maxi(0, int(team_hp.get(cid, 0)) - reduced)
	if "darius" in team_ids and darius_save_cd <= 0.0 and int(team_hp[cid]) > 0 and float(team_hp[cid]) < float(team_max_hp[cid]) * 0.30:
		darius_save_cd = 25.0
		team_hp[cid] = mini(int(team_max_hp[cid]), int(team_hp[cid]) + int(float(team_max_hp[cid]) * 0.18))
		perfect_action.emit("SERMENT DE DARIUS (+PV)", global_position)

	invuln_timer = 0.42
	if cid == "viktorien":
		viktorien_atk_buff = 8.0
	else:
		state = "hurt"
		action_lock_timer = 0.16
	AudioManager.play_sfx("player_hurt")
	camera_shake.emit(4.0)
	_flash_hit()
	hp_changed.emit(team_hp)

	if int(team_hp[cid]) <= 0:
		for i in range(team_ids.size()):
			if int(team_hp.get(team_ids[i], 0)) > 0:
				switch_to(i)
				return "hit"
		state = "ko"
		player_defeated.emit()
	return "hit"


func _spawn_vfx(vfx_type: String, pos: Vector2, col: Color, rot: float, scl: float) -> void:
	var vfx := SlashVFX.new()
	vfx.setup_vfx(vfx_type, pos, col, rot, scl)
	get_parent().add_child(vfx)


func _flash_hit() -> void:
	if _hit_flash_mat:
		_hit_flash_mat.set_shader_parameter("flash_amount", 0.92)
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
		"idle": row = 0
		"walk": row = 1
		"dash":
			row = 2
			col = anim_frame % 3
		"parry":
			row = 2
			col = 3 + (anim_frame % 3)
		"attack": row = 3
		"skill": row = 4
		"ultimate": row = 5
		"hurt":
			row = 6
			col = anim_frame % 2
		"ko":
			row = 6
			col = 2 + mini(2, anim_frame)
	sprite.frame = row * 6 + col
