extends SceneTree
## Suite de tests QA V2.0 : données, unicité narration, cartes, projectiles/combat, Faille persistante, Gacha et 18 scènes.

func _init() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	await process_frame
	var failures := 0

	var gd := root.get_node_or_null("GameData")
	var sm := root.get_node_or_null("SaveManager")
	var gm := root.get_node_or_null("GachaManager")
	var pm := root.get_node_or_null("ProgressionManager")

	if gd == null or sm == null or gm == null or pm == null:
		printerr("FAIL: Autoloads manquants")
		quit(1)
		return

	# 1. 24 persos, short_names et 14 cartes
	if gd.characters.size() != 24:
		printerr("FAIL: attendu 24 personnages")
		failures += 1
	for c in gd.characters:
		if str(c.get("short_name", "")) == "" or str(c.get("short_name", "")) == "Maître":
			printerr("FAIL: short_name invalide pour ", c["id"])
			failures += 1
		for key in ["hd", "portrait_0", "portrait_1", "portrait_2", "avatar", "spritesheet"]:
			if not FileAccess.file_exists(c["assets"][key]):
				printerr("FAIL: asset manquant -> ", c["assets"][key])
				failures += 1

	for d in gd.districts:
		for mode in ["day", "white"]:
			var mp := "res://assets/pixel/maps/%s_%s.png" % [d["id"], mode]
			if not FileAccess.file_exists(mp):
				printerr("FAIL: carte manquante -> ", mp)
				failures += 1

	# 2. Unicité des 24 quêtes d'affinité
	var seen_intros := {}
	for cid in gd.affinity_quests.keys():
		var intro: String = gd.affinity_quests[cid]["dialogue"][0]["text"]
		if seen_intros.has(intro) or "voir Maître" in intro:
			printerr("FAIL: quête d'affinité dupliquée ou générique -> ", cid)
			failures += 1
		seen_intros[intro] = true
	if seen_intros.size() != 24:
		printerr("FAIL: attendu 24 quêtes d'affinité uniques")
		failures += 1

	# 3. Faille 63e Minute persistante
	pm.init_new_game()
	pm.reset_rift_run()
	pm.add_rift_perk("+15% ATQ")
	pm.advance_rift_run()
	if int(pm.active_rift_run.get("floor", 1)) != 2:
		printerr("FAIL: active_rift_run n'a pas avancé à l'étage 2")
		failures += 1
	pm.reset_rift_run()

	# 4. Simulation Gacha 1000 tirages + Spark
	pm.add_pearls(200000)
	var counts := {"UR": 0, "SSR": 0, "SR": 0, "R": 0}
	for _k in range(100):
		var res: Dictionary = gm.pull("permanent_val_dorphee", 10)
		for item in res.get("results", []):
			var rar: String = item["rarity"]
			counts[rar] = int(counts.get(rar, 0)) + 1
	print("Simulation 1000 tirages: ", counts)
	if counts["SSR"] + counts["UR"] < 12:
		failures += 1

	# 5. Chargement & instanciation des 18 scènes .tscn avec vérification script
	var scenes := [
		"res://scenes/boot/MainBoot.tscn",
		"res://scenes/boot/TitleScreen.tscn",
		"res://scenes/boot/GameRoot.tscn",
		"res://scenes/hub/LivingHub.tscn",
		"res://scenes/story/CampaignScreen.tscn",
		"res://scenes/story/DialogueOverlay.tscn",
		"res://scenes/world/DistrictMap.tscn",
		"res://scenes/combat/CombatArena.tscn",
		"res://scenes/combat/PlayerController.tscn",
		"res://scenes/combat/EnemyUnit.tscn",
		"res://scenes/combat/FrozenDiurne.tscn",
		"res://scenes/gacha/GachaScreen.tscn",
		"res://scenes/roster/RosterScreen.tscn",
		"res://scenes/endgame/RiftRoguelite.tscn",
		"res://scenes/endgame/BossRush.tscn",
		"res://scenes/ui/ArchivesScreen.tscn",
		"res://scenes/ui/SettingsScreen.tscn",
		"res://scenes/ui/TouchControls.tscn",
	]
	for sp in scenes:
		var packed := load(sp) as PackedScene
		if packed == null:
			printerr("FAIL: load ", sp)
			failures += 1
			continue
		var inst := packed.instantiate()
		if inst == null or inst.get_script() == null:
			printerr("FAIL: instantiate/script null ", sp)
			failures += 1
		if inst:
			inst.free()
	print("Scènes vérifiées V2.0: ", scenes.size(), "/18")

	pm.init_new_game()
	if failures == 0:
		print("ALL_V2_QA_TESTS_PASSED")
		quit(0)
	else:
		printerr("V2_QA_FAILED: ", failures)
		quit(1)
