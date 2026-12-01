extends Node
## État global du joueur : monnaies, roster des 24 personnages, Constellations C0->C6,
## Éveil, Reliques, Éclats de Mémoire, progression des 4 Actes, Affinité, Cycle Jour/Heure Blanche et Endgame.

signal state_changed
signal currency_changed

var state: Dictionary = {}
var active_rift_run: Dictionary = {"floor": 1, "perks": [], "last_heal_floor": 0}
var current_act: int:
	get:
		return int(state.get("current_act", 1))


func _ready() -> void:
	if SaveManager.has_save():
		var loaded := SaveManager.load_game()
		if not loaded.is_empty():
			state = loaded
			_migrate_state_defaults()
			return
	init_new_game()


func init_new_game() -> void:
	state = {
		"pearls": 1920, # Assez pour 12 tirages initiaux dès l'arrivée au Hub après l'intro
		"silver_shards": 60,
		"mnemonic_ink": 40,
		"current_act": 1,
		"completed_chapters": [],
		"completed_affinity": [],
		"collected_secrets": [],
		"affinity_points": {},
		"active_team": ["seraphine"],
		"owned_chars": {},
		"memory_inventory": [
			{"uid": "mem_init_1", "set_id": "set_fil_argent", "slot": "Fragment", "level": 1, "atk_flat": 18, "hp_flat": 80},
			{"uid": "mem_init_2", "set_id": "set_fil_argent", "slot": "Sceau", "level": 1, "atk_flat": 12, "hp_flat": 120},
		],
		"gacha": {
			"ssr_pity": 0,
			"sr_pity": 0,
			"spark": {},
			"history": [],
		},
		"is_white_hour": true,
		"endgame": {
			"rift_best_floor": 0,
			"boss_ranks": {},
		},
		"tutorial_done": false,
		"selected_district": "grande_verriere",
		"stats": {
			"combats_won": 0,
			"parries_total": 0,
			"dodges_total": 0,
			"pulls_total": 0,
			"reactions_discovered": [],
			"shop_buys": 0,
		},
		"claimed_missions": [],
	}
	# Séraphine Valmont offerte dès le début
	_ensure_char_owned("seraphine")
	save_now()
	state_changed.emit()


func _migrate_state_defaults() -> void:
	if not state.has("owned_chars") or typeof(state["owned_chars"]) != TYPE_DICTIONARY:
		state["owned_chars"] = {}
	if not (state["owned_chars"] as Dictionary).has("seraphine"):
		_ensure_char_owned("seraphine")
	if not state.has("active_team") or state["active_team"].is_empty():
		state["active_team"] = ["seraphine"]
	if not state.has("endgame"):
		state["endgame"] = {"rift_best_floor": 0, "boss_ranks": {}}
	if not state.has("gacha"):
		state["gacha"] = {"ssr_pity": 0, "sr_pity": 0, "spark": {}, "history": []}
	if not state.has("stats"):
		state["stats"] = {"combats_won": 0, "parries_total": 0, "dodges_total": 0, "pulls_total": 0, "reactions_discovered": [], "shop_buys": 0}
	var raw_rx: Array = state["stats"].get("reactions_discovered", [])
	var norm_rx: Array = []
	for r in raw_rx:
		var nk := _normalize_reaction_key(str(r))
		if nk != "" and not (nk in norm_rx):
			norm_rx.append(nk)
	state["stats"]["reactions_discovered"] = norm_rx
	if not state.has("claimed_missions"):
		state["claimed_missions"] = []


func _normalize_reaction_key(raw_key: String) -> String:
	if raw_key == "":
		return ""
	if GameData.reactions.has(raw_key):
		return raw_key
	if "+" in raw_key:
		var parts := raw_key.split("+")
		if parts.size() == 2:
			var pair: Array[String] = [parts[0], parts[1]]
			pair.sort()
			var sorted_key: String = pair[0] + "+" + pair[1]
			if GameData.reactions.has(sorted_key):
				return sorted_key
	for k in GameData.reactions.keys():
		if str(GameData.reactions[k].get("name", "")) == raw_key:
			return str(k)
	return raw_key


func record_stat(key: String, delta: int = 1) -> void:
	if not state.has("stats"):
		_migrate_state_defaults()
	var st: Dictionary = state["stats"]
	st[key] = int(st.get(key, 0)) + delta
	state_changed.emit()


func record_reaction_discovered(rx_name: String) -> void:
	var norm := _normalize_reaction_key(rx_name)
	if norm == "":
		return
	if not state.has("stats"):
		_migrate_state_defaults()
	var disc: Array = state["stats"].get("reactions_discovered", [])
	if not (norm in disc):
		disc.append(norm)
		state["stats"]["reactions_discovered"] = disc
		save_now()
		state_changed.emit()


func save_now() -> void:
	SaveManager.save_game(state)


func import_state(data: Dictionary) -> void:
	state = data
	_migrate_state_defaults()
	save_now()
	state_changed.emit()
	currency_changed.emit()


func _ensure_char_owned(char_id: String) -> Dictionary:
	if not state.has("owned_chars") or typeof(state["owned_chars"]) != TYPE_DICTIONARY:
		state["owned_chars"] = {}
	var owned: Dictionary = state["owned_chars"]
	if not owned.has(char_id):
		owned[char_id] = {
			"level": 1,
			"awakening": 0,
			"constellation": 0,
			"relic_level": 1,
			"relic_refine": 0,
			"memories": {"Fragment": "", "Sceau": "", "Pendule": "", "Écho": ""},
		}
	return owned[char_id]


func is_char_owned(char_id: String) -> bool:
	return state.get("owned_chars", {}).has(char_id)


func get_char_progress(char_id: String) -> Dictionary:
	return state.get("owned_chars", {}).get(char_id, {})


func grant_character_pull(char_id: String) -> Dictionary:
	var owned: Dictionary = state["owned_chars"]
	var is_new := not owned.has(char_id)
	var bonus_shards := 0
	if is_new:
		_ensure_char_owned(char_id)
		if state["active_team"].size() < 4 and not (char_id in state["active_team"]):
			state["active_team"].append(char_id)
		bonus_shards = 5
	else:
		var prog: Dictionary = owned[char_id]
		var c_lvl := int(prog.get("constellation", 0))
		if c_lvl < 6:
			prog["constellation"] = c_lvl + 1
			bonus_shards = 15
		else:
			bonus_shards = 60 # Doublon au-delà de C6 -> Éclats d'Argent massifs

	add_silver_shards(bonus_shards)
	state_changed.emit()
	return {
		"is_new": is_new,
		"constellation": int(owned[char_id]["constellation"]),
		"bonus_shards": bonus_shards,
	}


func get_effective_stats(char_id: String) -> Dictionary:
	var base_char := GameData.get_character(char_id)
	if base_char.is_empty():
		return {"hp": 1000, "atk": 120, "def": 80, "spd": 1.0, "crit_rate": 0.08, "crit_dmg": 1.5}
	var st: Dictionary = base_char["stats"]
	var prog := get_char_progress(char_id)
	var lvl: int = int(prog.get("level", 1))
	var awk: int = int(prog.get("awakening", 0))
	var const_lvl: int = int(prog.get("constellation", 0))
	var rel_lvl: int = int(prog.get("relic_level", 1))

	var awk_mult: float = 1.0 + awk * float(base_char.get("awakening_bonus_per_rank", 0.10))
	var lvl_mult: float = 1.0 + float(lvl - 1) * 0.045
	var c_mult: float = 1.0 + float(const_lvl) * 0.04

	var relic: Dictionary = GameData.relics_by_owner.get(char_id, {})
	var relic_atk: float = float(relic.get("base_atk", 30)) + float(rel_lvl - 1) * float(relic.get("atk_per_level", 6))
	var rel_refine: int = int(prog.get("relic_refine", 0))
	var relic_sig_bonus: float = 0.15 + 0.03 * float(rel_refine)

	var mem_atk := 0.0
	var mem_hp := 0.0
	var mem_sets := {}
	var equipped: Dictionary = prog.get("memories", {})
	for slot in equipped.keys():
		var uid: String = equipped[slot]
		if uid == "":
			continue
		for m in state.get("memory_inventory", []):
			if m["uid"] == uid:
				mem_atk += float(m.get("atk_flat", 0)) * (1.0 + 0.15 * float(m.get("level", 1) - 1))
				mem_hp += float(m.get("hp_flat", 0)) * (1.0 + 0.15 * float(m.get("level", 1) - 1))
				var sid: String = m.get("set_id", "")
				mem_sets[sid] = int(mem_sets.get(sid, 0)) + 1

	var set_atk_pct := 0.18 if int(mem_sets.get("set_fil_argent", 0)) >= 2 else 0.0
	var set_crit_pct := 0.12 if int(mem_sets.get("set_cendre_aube", 0)) >= 2 else 0.0
	var set_hp_pct := 0.15 if int(mem_sets.get("set_porcelaine", 0)) >= 2 else 0.0
	var set_def_pct := 0.24 if int(mem_sets.get("set_porcelaine", 0)) >= 2 else 0.0
	var skill_dmg_bonus := relic_sig_bonus + (0.20 if int(mem_sets.get("set_valserose", 0)) >= 2 else 0.0)
	var energy_recharge := 1.20 if int(mem_sets.get("set_meridien", 0)) >= 2 else 1.0
	var ult_dmg_bonus := relic_sig_bonus + (0.25 if int(mem_sets.get("set_quai_13", 0)) >= 2 else 0.0)
	var heal_bonus := 0.22 if int(mem_sets.get("set_lanterne", 0)) >= 2 else 0.0
	var reaction_bonus: float = (0.15 if int(mem_sets.get("set_poussiere_or", 0)) >= 2 else 0.0) + (0.25 if const_lvl >= 4 else 0.0)

	var hp_val := int((float(st["hp"]) * lvl_mult * awk_mult * c_mult + mem_hp) * (1.0 + set_hp_pct))
	var atk_val := int(((float(st["atk"]) * lvl_mult * awk_mult * c_mult) + relic_atk + mem_atk) * (1.0 + set_atk_pct))
	var def_val := int(float(st["def"]) * lvl_mult * awk_mult * c_mult * (1.0 + set_def_pct))

	return {
		"hp": hp_val,
		"atk": atk_val,
		"def": def_val,
		"spd": float(st["spd"]),
		"crit_rate": float(st["crit_rate"]) + set_crit_pct,
		"crit_dmg": float(st["crit_dmg"]),
		"constellation": const_lvl,
		"awakening": awk,
		"level": lvl,
		"active_sets": mem_sets,
		"skill_dmg_bonus": skill_dmg_bonus,
		"ult_dmg_bonus": ult_dmg_bonus,
		"energy_recharge": energy_recharge,
		"heal_bonus": heal_bonus,
		"reaction_bonus": reaction_bonus,
		"relic_refine": rel_refine,
		"relic_sig_bonus": relic_sig_bonus,
	}


# --- Monnaies & Pity ---
func add_pearls(amount: int) -> void:
	state["pearls"] = max(0, int(state.get("pearls", 0)) + amount)
	currency_changed.emit()


func spend_pearls(amount: int) -> bool:
	var cur := int(state.get("pearls", 0))
	if cur < amount:
		return false
	state["pearls"] = cur - amount
	currency_changed.emit()
	return true


func add_silver_shards(amount: int) -> void:
	state["silver_shards"] = max(0, int(state.get("silver_shards", 0)) + amount)
	currency_changed.emit()


func spend_silver_shards(amount: int) -> bool:
	var cur := int(state.get("silver_shards", 0))
	if cur < amount:
		return false
	state["silver_shards"] = cur - amount
	currency_changed.emit()
	return true


func buy_shop_item(item_id: String) -> Dictionary:
	match item_id:
		"pearls_160":
			if not spend_silver_shards(30):
				return {"ok": false, "error": "Éclats d'Argent insuffisants (30 requis)."}
			add_pearls(160)
			record_stat("shop_buys", 1)
			save_now()
			return {"ok": true, "msg": "+160 Perles de Verre acquises !"}
		"pearls_1600":
			if not spend_silver_shards(250):
				return {"ok": false, "error": "Éclats d'Argent insuffisants (250 requis)."}
			add_pearls(1600)
			record_stat("shop_buys", 1)
			save_now()
			return {"ok": true, "msg": "+1 600 Perles de Verre acquises !"}
		"ink_40":
			if not spend_silver_shards(15):
				return {"ok": false, "error": "Éclats d'Argent insuffisants (15 requis)."}
			add_mnemonic_ink(40)
			record_stat("shop_buys", 1)
			save_now()
			return {"ok": true, "msg": "+40 Encre Mnésique acquise !"}
		"rare_memory":
			if not spend_silver_shards(40):
				return {"ok": false, "error": "Éclats d'Argent insuffisants (40 requis)."}
			var sets := GameData.memory_sets
			var sid: String = str(sets[randi() % sets.size()]["id"]) if not sets.is_empty() else "set_fil_argent"
			var slots := ["Fragment", "Sceau", "Pendule", "Écho"]
			var slot: String = slots[randi() % slots.size()]
			var item := {
				"uid": "mem_rare_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999],
				"set_id": sid,
				"slot": slot,
				"level": 2,
				"atk_flat": randi_range(24, 38),
				"hp_flat": randi_range(100, 180),
			}
			state["memory_inventory"].append(item)
			record_stat("shop_buys", 1)
			save_now()
			state_changed.emit()
			return {"ok": true, "msg": "Éclat Rare [%s] forgé (+%d ATQ / +%d PV) !" % [slot, int(item["atk_flat"]), int(item["hp_flat"])]}
	return {"ok": false, "error": "Article inconnu."}


func add_mnemonic_ink(amount: int) -> void:
	state["mnemonic_ink"] = max(0, int(state.get("mnemonic_ink", 0)) + amount)
	currency_changed.emit()


func get_ssr_pity() -> int:
	return int(state["gacha"].get("ssr_pity", 0))


func set_ssr_pity(v: int) -> void:
	state["gacha"]["ssr_pity"] = v


func get_sr_pity() -> int:
	return int(state["gacha"].get("sr_pity", 0))


func set_sr_pity(v: int) -> void:
	state["gacha"]["sr_pity"] = v


func get_spark_points(banner_id: String) -> int:
	return int(state["gacha"]["spark"].get(banner_id, 0))


func add_spark_points(banner_id: String, delta: int) -> void:
	var cur := get_spark_points(banner_id)
	state["gacha"]["spark"][banner_id] = max(0, cur + delta)


func record_gacha_history(banner_id: String, char_id: String, rarity: String) -> void:
	var hist: Array = state["gacha"].get("history", [])
	hist.push_front({"banner": banner_id, "char_id": char_id, "rarity": rarity})
	if hist.size() > 60:
		hist.resize(60)
	state["gacha"]["history"] = hist


# --- Améliorations & Équipe ---
func level_up_character(char_id: String) -> bool:
	if not is_char_owned(char_id):
		return false
	var prog := get_char_progress(char_id)
	var lvl := int(prog.get("level", 1))
	if lvl >= 60:
		return false
	var cost := 8 + lvl * 2
	if int(state.get("mnemonic_ink", 0)) < cost:
		return false
	state["mnemonic_ink"] = int(state["mnemonic_ink"]) - cost
	prog["level"] = lvl + 1
	save_now()
	state_changed.emit()
	currency_changed.emit()
	return true


func awaken_character(char_id: String) -> bool:
	if not is_char_owned(char_id):
		return false
	var prog := get_char_progress(char_id)
	var awk := int(prog.get("awakening", 0))
	if awk >= 5:
		return false
	var cost := 20 + awk * 15
	if int(state.get("silver_shards", 0)) < cost:
		return false
	state["silver_shards"] = int(state["silver_shards"]) - cost
	prog["awakening"] = awk + 1
	save_now()
	state_changed.emit()
	currency_changed.emit()
	return true


func upgrade_relic(char_id: String) -> bool:
	if not is_char_owned(char_id):
		return false
	var prog := get_char_progress(char_id)
	var rl := int(prog.get("relic_level", 1))
	if rl >= 40:
		return false
	var cost := 12 + rl * 3
	if int(state.get("silver_shards", 0)) < cost:
		return false
	var next_rl := rl + 1
	state["silver_shards"] = int(state["silver_shards"]) - cost
	prog["relic_level"] = next_rl
	prog["relic_refine"] = maxi(int(prog.get("relic_refine", 0)), clampi(int(float(next_rl) / 8.0), 0, 5))
	save_now()
	state_changed.emit()
	currency_changed.emit()
	return true


func toggle_team_member(char_id: String) -> void:
	if not is_char_owned(char_id):
		return
	var team: Array = state["active_team"]
	if char_id in team:
		if team.size() > 1:
			team.erase(char_id)
	elif team.size() < 4:
		team.append(char_id)
	save_now()
	state_changed.emit()


func set_team_leader(char_id: String) -> bool:
	if not is_char_owned(char_id):
		return false
	var team: Array = state["active_team"]
	if char_id in team:
		team.erase(char_id)
	elif team.size() >= 4:
		team.pop_back()
	team.push_front(char_id)
	save_now()
	state_changed.emit()
	return true


func grant_memory_shard(set_id: String = "") -> Dictionary:
	var sets := GameData.memory_sets
	if sets.is_empty():
		return {}
	if set_id == "":
		set_id = sets[randi() % sets.size()]["id"]
	var slots := ["Fragment", "Sceau", "Pendule", "Écho"]
	var slot: String = slots[randi() % slots.size()]
	var item := {
		"uid": "mem_%d_%d" % [Time.get_unix_time_from_system(), randi() % 99999],
		"set_id": set_id,
		"slot": slot,
		"level": 1,
		"atk_flat": randi_range(14, 28),
		"hp_flat": randi_range(60, 140),
	}
	state["memory_inventory"].append(item)
	save_now()
	return item


func equip_memory(char_id: String, uid: String) -> void:
	if not is_char_owned(char_id):
		return
	for m in state.get("memory_inventory", []):
		if m["uid"] == uid:
			var slot: String = m["slot"]
			var owned: Dictionary = state.get("owned_chars", {})
			for other_id in owned.keys():
				var mems: Dictionary = owned[other_id].get("memories", {})
				if str(mems.get(slot, "")) == uid:
					mems[slot] = ""
			state["owned_chars"][char_id]["memories"][slot] = uid
			save_now()
			state_changed.emit()
			return


func unequip_memory(char_id: String, slot: String) -> bool:
	if not is_char_owned(char_id):
		return false
	var mems: Dictionary = state["owned_chars"][char_id].get("memories", {})
	if str(mems.get(slot, "")) == "":
		return false
	mems[slot] = ""
	save_now()
	state_changed.emit()
	return true


func upgrade_memory(uid: String) -> Dictionary:
	for m in state.get("memory_inventory", []):
		if str(m.get("uid", "")) == uid:
			var lvl := int(m.get("level", 1))
			if lvl >= 10:
				return {"ok": false, "error": "Niveau maximum atteint (10)."}
			var cost := 6 + lvl * 4
			if int(state.get("mnemonic_ink", 0)) < cost:
				return {"ok": false, "error": "Encre Mnésique insuffisante (%d requis)." % cost}
			state["mnemonic_ink"] = int(state["mnemonic_ink"]) - cost
			m["level"] = lvl + 1
			save_now()
			state_changed.emit()
			currency_changed.emit()
			return {"ok": true, "level": lvl + 1, "cost": cost}
	return {"ok": false, "error": "Éclat de Mémoire introuvable."}


# --- Histoire, Affinité & Endgame ---
func add_affinity(char_id: String, pts: int) -> void:
	var ap: Dictionary = state["affinity_points"]
	ap[char_id] = int(ap.get(char_id, 0)) + pts
	save_now()
	state_changed.emit()


func complete_chapter(chapter_id: String) -> void:
	var comp: Array = state["completed_chapters"]
	if not (chapter_id in comp):
		comp.append(chapter_id)
		var ch := GameData.get_chapter(chapter_id)
		add_pearls(int(ch.get("reward_pearls", 240)))
		add_mnemonic_ink(int(ch.get("reward_ink", 20)))
		for uid in ch.get("unlock_chars", []):
			if not is_char_owned(uid):
				_ensure_char_owned(uid)
				if state["active_team"].size() < 4:
					state["active_team"].append(uid)
		_recompute_act()
		save_now()
		state_changed.emit()


func _recompute_act() -> void:
	var comp: Array = state["completed_chapters"]
	var act := 1
	if "act1_ch4" in comp:
		act = 2
	if "act2_ch4" in comp:
		act = 3
	if "act3_ch4" in comp:
		act = 4
	state["current_act"] = act


func complete_affinity_quest(char_id: String) -> void:
	var comp: Array = state["completed_affinity"]
	if not (char_id in comp):
		comp.append(char_id)
		add_pearls(160)
		add_affinity(char_id, 40)
		save_now()
		state_changed.emit()


func collect_secret(secret_name: String) -> bool:
	var sec: Array = state["collected_secrets"]
	if secret_name in sec:
		return false
	sec.append(secret_name)
	add_pearls(80)
	add_silver_shards(10)
	save_now()
	state_changed.emit()
	return true


func record_boss_rank(boss_id: String, rank: String) -> void:
	var order := {"B": 1, "A": 2, "S": 3, "SS": 4, "SSS": 5}
	var ranks: Dictionary = state["endgame"]["boss_ranks"]
	var prev: String = ranks.get(boss_id, "")
	if int(order.get(rank, 0)) > int(order.get(prev, 0)):
		ranks[boss_id] = rank
		var boss: Dictionary = GameData.bosses_by_id.get(boss_id, {})
		var reward := int(boss.get("reward_pearls", 200)) if prev == "" else 150
		add_pearls(reward)
		save_now()
		state_changed.emit()


func record_rift_floor(floor_num: int) -> void:
	if floor_num > int(state["endgame"].get("rift_best_floor", 0)):
		state["endgame"]["rift_best_floor"] = floor_num
	add_pearls(60 + floor_num * 15)
	add_mnemonic_ink(12)
	grant_memory_shard()
	save_now()
	state_changed.emit()


func add_rift_perk(perk_name: String) -> void:
	var perks: Array = active_rift_run.get("perks", [])
	perks.append(perk_name)
	active_rift_run["perks"] = perks


func advance_rift_run() -> void:
	var fl := int(active_rift_run.get("floor", 1))
	record_rift_floor(fl)
	active_rift_run["floor"] = fl + 1


func reset_rift_run() -> void:
	active_rift_run = {"floor": 1, "perks": [], "last_heal_floor": 0}


# --- Carnet de Veille (20 Hauts Faits permanents) ---
func get_missions_status() -> Array:
	var ch_cnt: int = state.get("completed_chapters", []).size()
	var sec_cnt: int = state.get("collected_secrets", []).size()
	var aff_cnt: int = state.get("completed_affinity", []).size()
	var char_cnt: int = state.get("owned_chars", {}).size()
	var st: Dictionary = state.get("stats", {})
	var rx_cnt: int = (st.get("reactions_discovered", []) as Array).size()
	var wins: int = int(st.get("combats_won", 0))
	var parries: int = int(st.get("parries_total", 0))
	var dodges: int = int(st.get("dodges_total", 0))
	var pulls: int = int(st.get("pulls_total", 0))
	var rift_best: int = int(state.get("endgame", {}).get("rift_best_floor", 0))
	var boss_ranks: int = (state.get("endgame", {}).get("boss_ranks", {}) as Dictionary).size()
	var claimed: Array = state.get("claimed_missions", [])

	var defs := [
		{"id": "m_ch1", "cat": "Histoire", "title": "03h59 sur le Pont", "desc": "Terminer le premier chapitre de l'Acte I.", "cur": ch_cnt, "tgt": 1, "p": 160, "i": 15, "s": 10},
		{"id": "m_act1", "cat": "Histoire", "title": "La 63e Minute", "desc": "Achever l'Acte I (4 chapitres).", "cur": ch_cnt, "tgt": 4, "p": 320, "i": 25, "s": 20},
		{"id": "m_act2", "cat": "Histoire", "title": "Le Bal de Porcelaine", "desc": "Achever l'Acte II (8 chapitres).", "cur": ch_cnt, "tgt": 8, "p": 400, "i": 35, "s": 30},
		{"id": "m_act3", "cat": "Histoire", "title": "Fracture des Archivistes", "desc": "Achever l'Acte III (12 chapitres).", "cur": ch_cnt, "tgt": 12, "p": 480, "i": 45, "s": 40},
		{"id": "m_act4", "cat": "Histoire", "title": "L'Aube de Val-d'Orphée", "desc": "Terminer les 16 chapitres de l'histoire.", "cur": ch_cnt, "tgt": 16, "p": 800, "i": 80, "s": 80},

		{"id": "m_win1", "cat": "Combat", "title": "Premier Fil Tendu", "desc": "Remporter 1 combat durant l'Heure Blanche.", "cur": wins, "tgt": 1, "p": 120, "i": 15, "s": 5},
		{"id": "m_win10", "cat": "Combat", "title": "Veilleur Aguerri", "desc": "Remporter 10 combats.", "cur": wins, "tgt": 10, "p": 320, "i": 30, "s": 25},
		{"id": "m_parry5", "cat": "Combat", "title": "Lame de Cristal", "desc": "Réussir 5 Parades Parfaites [K].", "cur": parries, "tgt": 5, "p": 240, "i": 20, "s": 20},
		{"id": "m_dodge5", "cat": "Combat", "title": "Entre Deux Secondes", "desc": "Réussir 5 Esquives Parfaites [Espace].", "cur": dodges, "tgt": 5, "p": 240, "i": 20, "s": 20},
		{"id": "m_boss1", "cat": "Combat", "title": "Épreuve de Rémanence", "desc": "Obtenir un rang contre 1 Boss en Boss Rush.", "cur": boss_ranks, "tgt": 1, "p": 300, "i": 25, "s": 25},

		{"id": "m_sec1", "cat": "Exploration", "title": "Souvenir Égaré", "desc": "Recueillir 1 coffre secret dans un quartier.", "cur": sec_cnt, "tgt": 1, "p": 120, "i": 10, "s": 10},
		{"id": "m_sec9", "cat": "Exploration", "title": "Cartographe des Ombres", "desc": "Recueillir 9 secrets de quartiers.", "cur": sec_cnt, "tgt": 9, "p": 320, "i": 30, "s": 25},
		{"id": "m_sec18", "cat": "Exploration", "title": "Mémoire Intégrale", "desc": "Trouver les 18 secrets des 6 quartiers.", "cur": sec_cnt, "tgt": 18, "p": 640, "i": 60, "s": 60},
		{"id": "m_rx3", "cat": "Exploration", "title": "Alchimie Mnésique", "desc": "Déclencher 3 Réactions Mnésiques distinctes.", "cur": rx_cnt, "tgt": 3, "p": 240, "i": 25, "s": 20},
		{"id": "m_rift3", "cat": "Exploration", "title": "Plongée en Ligne 13", "desc": "Atteindre l'étage 3 dans la Faille 63e Minute.", "cur": rift_best, "tgt": 3, "p": 360, "i": 35, "s": 30},

		{"id": "m_char5", "cat": "Collection", "title": "Cercle du Refuge", "desc": "Réunir 5 alliés jouables au Refuge.", "cur": char_cnt, "tgt": 5, "p": 240, "i": 20, "s": 20},
		{"id": "m_char12", "cat": "Collection", "title": "Sous la Verrière", "desc": "Réunir 12 alliés jouables.", "cur": char_cnt, "tgt": 12, "p": 480, "i": 40, "s": 40},
		{"id": "m_aff1", "cat": "Collection", "title": "Page Confidentielle", "desc": "Terminer 1 Chapitre d'Affinité.", "cur": aff_cnt, "tgt": 1, "p": 160, "i": 20, "s": 15},
		{"id": "m_aff6", "cat": "Collection", "title": "Cœurs Reliés", "desc": "Terminer 6 Chapitres d'Affinité.", "cur": aff_cnt, "tgt": 6, "p": 400, "i": 40, "s": 35},
		{"id": "m_pull10", "cat": "Collection", "title": "Appel de 03h59", "desc": "Effectuer 10 tirages en Résonance.", "cur": pulls, "tgt": 10, "p": 320, "i": 20, "s": 20},
	]

	var out: Array = []
	for d in defs:
		var is_done: bool = int(d["cur"]) >= int(d["tgt"])
		var is_claimed: bool = str(d["id"]) in claimed
		out.append({
			"id": d["id"],
			"category": d["cat"],
			"title": d["title"],
			"desc": d["desc"],
			"progress": mini(int(d["cur"]), int(d["tgt"])),
			"target": int(d["tgt"]),
			"reward_pearls": int(d["p"]),
			"reward_ink": int(d["i"]),
			"reward_shards": int(d["s"]),
			"completed": is_done,
			"claimed": is_claimed,
		})
	return out


func has_claimable_missions() -> bool:
	for m in get_missions_status():
		if bool(m["completed"]) and not bool(m["claimed"]):
			return true
	return false


func claim_mission(mission_id: String) -> bool:
	for m in get_missions_status():
		if str(m["id"]) == mission_id:
			if not bool(m["completed"]) or bool(m["claimed"]):
				return false
			var claimed: Array = state.get("claimed_missions", [])
			claimed.append(mission_id)
			state["claimed_missions"] = claimed
			add_pearls(int(m["reward_pearls"]))
			add_mnemonic_ink(int(m["reward_ink"]))
			add_silver_shards(int(m["reward_shards"]))
			save_now()
			state_changed.emit()
			return true
	return false


func claim_all_missions() -> int:
	var n := 0
	for m in get_missions_status():
		if bool(m["completed"]) and not bool(m["claimed"]):
			if claim_mission(str(m["id"])):
				n += 1
	return n
