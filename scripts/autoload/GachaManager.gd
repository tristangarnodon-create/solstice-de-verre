extends Node
## Moteur Gacha complet 4 paliers (R 88% / SR 10% / SSR 1.8% / UR 0.2%),
## Soft/Hard Pity SSR (65/80), Hard Pity SR (10), Spark UR/SSR à 250 tirages, et Constellations C0->C6.

signal pull_completed(banner_id: String, results: Array)

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()


func is_banner_unlocked(banner_id: String) -> bool:
	for b in GameData.banners_list:
		if b["id"] == banner_id:
			return ProgressionManager.current_act >= int(b.get("unlock_act", 1))
	return false


func get_banner(banner_id: String) -> Dictionary:
	for b in GameData.banners_list:
		if b["id"] == banner_id:
			return b
	return {}


func pull(banner_id: String, count: int) -> Dictionary:
	if count <= 0:
		return {"ok": false, "error": "Nombre de tirages invalide"}
	var banner := get_banner(banner_id)
	if banner.is_empty():
		return {"ok": false, "error": "Bannière introuvable"}
	if not is_banner_unlocked(banner_id):
		return {"ok": false, "error": "Bannière verrouillée (progressez dans l'histoire)"}

	var pity_cfg: Dictionary = GameData.banners_config.get("pity", {})
	var cost: int = int(pity_cfg.get("cost_ten", 1600)) if count == 10 else int(pity_cfg.get("cost_single", 160)) * count
	if not ProgressionManager.spend_pearls(cost):
		return {"ok": false, "error": "Perles de Verre insuffisantes"}

	var results: Array = []
	for i in range(count):
		results.append(_roll_one(banner))

	ProgressionManager.record_stat("pulls_total", count)
	ProgressionManager.save_now()
	pull_completed.emit(banner_id, results)
	return {"ok": true, "results": results}


func _roll_one(banner: Dictionary) -> Dictionary:
	var cfg: Dictionary = GameData.banners_config
	var rates: Dictionary = cfg.get("rates", {})
	var pity_cfg: Dictionary = cfg.get("pity", {})

	var ssr_pity: int = ProgressionManager.get_ssr_pity() + 1
	var sr_pity: int = ProgressionManager.get_sr_pity() + 1

	var rate_ur: float = float(rates.get("UR", 0.002))
	var rate_ssr: float = float(rates.get("SSR", 0.018))
	var rate_sr: float = float(rates.get("SR", 0.100))

	var soft_pity: int = int(pity_cfg.get("ssr_soft", 65))
	var hard_pity: int = int(pity_cfg.get("ssr_hard", 80))
	var sr_hard: int = int(pity_cfg.get("sr_hard", 10))

	if ssr_pity >= soft_pity:
		rate_ssr += float(ssr_pity - soft_pity + 1) * 0.06

	var chosen_rarity := "R"
	var r := _rng.randf()
	if ssr_pity >= hard_pity:
		chosen_rarity = "UR" if r < rate_ur else "SSR"
	else:
		if r < rate_ur:
			chosen_rarity = "UR"
		elif r < rate_ur + rate_ssr:
			chosen_rarity = "SSR"
		elif sr_pity >= sr_hard or r < rate_ur + rate_ssr + rate_sr:
			chosen_rarity = "SR"
		else:
			chosen_rarity = "R"

	# Mise à jour compteurs de pitié & spark
	if chosen_rarity in ["UR", "SSR"]:
		ProgressionManager.set_ssr_pity(0)
	else:
		ProgressionManager.set_ssr_pity(ssr_pity)

	if chosen_rarity in ["UR", "SSR", "SR"]:
		ProgressionManager.set_sr_pity(0)
	else:
		ProgressionManager.set_sr_pity(sr_pity)

	ProgressionManager.add_spark_points(banner["id"], 1)

	var char_id := _pick_character_for_rarity(banner, chosen_rarity)
	var grant_info := ProgressionManager.grant_character_pull(char_id)
	ProgressionManager.record_gacha_history(banner["id"], char_id, chosen_rarity)

	return {
		"char_id": char_id,
		"rarity": chosen_rarity,
		"is_new": grant_info["is_new"],
		"constellation": grant_info["constellation"],
		"bonus_shards": grant_info["bonus_shards"],
	}


func _pick_character_for_rarity(banner: Dictionary, rarity: String) -> String:
	var pool_ids: Array = banner.get("pool", [])
	var candidates: Array[String] = []
	var featured: Array[String] = []

	var featured_list: Array = []
	if rarity == "UR":
		featured_list = banner.get("featured_ur", [])
	elif rarity == "SSR":
		featured_list = banner.get("featured_ssr", [])
	else:
		featured_list = banner.get("rate_up_ids", [])

	for cid in pool_ids:
		var c := GameData.get_character(cid)
		if c.get("rarity", "") == rarity:
			candidates.append(cid)
			if cid in featured_list:
				featured.append(cid)

	if candidates.is_empty():
		return "seraphine"
	if not featured.is_empty() and _rng.randf() < 0.55:
		return featured[_rng.randi_range(0, featured.size() - 1)]
	return candidates[_rng.randi_range(0, candidates.size() - 1)]


func redeem_spark(banner_id: String, target_char_id: String) -> Dictionary:
	var threshold: int = int(GameData.banners_config.get("pity", {}).get("spark_threshold", 250))
	var current_spark := ProgressionManager.get_spark_points(banner_id)
	if current_spark < threshold:
		return {"ok": false, "error": "Points de Spark insuffisants (%d/%d)" % [current_spark, threshold]}
	var banner := get_banner(banner_id)
	var choices: Array = banner.get("spark_choices", [])
	if not choices.is_empty() and not (target_char_id in choices):
		return {"ok": false, "error": "Personnage non éligible au Spark de cette bannière"}

	ProgressionManager.add_spark_points(banner_id, -threshold)
	var grant_info := ProgressionManager.grant_character_pull(target_char_id)
	var c := GameData.get_character(target_char_id)
	ProgressionManager.record_gacha_history(banner_id, target_char_id, str(c.get("rarity", "UR")))
	ProgressionManager.save_now()
	return {
		"ok": true,
		"results": [{
			"char_id": target_char_id,
			"rarity": c.get("rarity", "UR"),
			"is_new": grant_info["is_new"],
			"constellation": grant_info["constellation"],
			"bonus_shards": grant_info["bonus_shards"],
		}]
	}
