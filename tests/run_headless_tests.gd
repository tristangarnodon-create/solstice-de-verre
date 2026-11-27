extends SceneTree
## Suite de tests automatisés headless pour valider les données, le Gacha, la sauvegarde,
## les réactions mnésiques et l'intégrité/instanciation de toutes les scènes du jeu.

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

	# 1. Vérification des 24 personnages & assets
	if gd.characters.size() != 24:
		printerr("FAIL: attendu 24 personnages, trouvé ", gd.characters.size())
		failures += 1
	for c in gd.characters:
		for key in ["hd", "portrait_0", "portrait_1", "portrait_2", "avatar", "spritesheet"]:
			if not FileAccess.file_exists(c["assets"][key]):
				printerr("FAIL: asset manquant -> ", c["assets"][key])
				failures += 1

	# 2. Vérification Lore / Histoire / Boss / Bannières
	var total_chapters := 0
	for act in gd.story_acts:
		total_chapters += act.get("chapters", []).size()
	if gd.story_acts.size() != 4 or total_chapters != 16:
		printerr("FAIL: attendu 4 actes / 16 chapitres, trouvé ", gd.story_acts.size(), "/", total_chapters)
		failures += 1
	if gd.affinity_quests.size() != 24:
		printerr("FAIL: attendu 24 quêtes d'affinité, trouvé ", gd.affinity_quests.size())
		failures += 1
	if gd.bosses.size() != 8:
		printerr("FAIL: attendu 8 boss, trouvé ", gd.bosses.size())
		failures += 1
	if gd.banners_list.size() != 6:
		printerr("FAIL: attendu 6 bannières, trouvé ", gd.banners_list.size())
		failures += 1

	# 3. Vérification des 10 Réactions Mnésiques
	var discs := ["reliure", "dissonance", "transmutation", "horlogerie", "echo_pur"]
	var rx_count := 0
	for i in range(discs.size()):
		for j in range(i + 1, discs.size()):
			var rx: Dictionary = gd.get_reaction(discs[i], discs[j])
			if rx.is_empty():
				printerr("FAIL: réaction manquante pour ", discs[i], "+", discs[j])
				failures += 1
			else:
				rx_count += 1
	print("Réactions vérifiées: ", rx_count, "/10")

	# 4. Simulation Gacha (1000 tirages : taux, pity, spark, constellations C0->C6)
	pm.init_new_game()
	pm.add_pearls(200000)
	var counts := {"UR": 0, "SSR": 0, "SR": 0, "R": 0}
	for _k in range(100):
		var res: Dictionary = gm.pull("permanent_val_dorphee", 10)
		if not res.get("ok", false):
			printerr("FAIL: gacha pull failed -> ", res)
			failures += 1
			break
		var arr: Array = res["results"]
		var has_sr_plus := false
		for item in arr:
			var rar: String = item["rarity"]
			counts[rar] = int(counts.get(rar, 0)) + 1
			if rar in ["SR", "SSR", "UR"]:
				has_sr_plus = true
		if not has_sr_plus:
			printerr("FAIL: pull x10 sans SR+ garanti!")
			failures += 1

	print("Simulation 1000 tirages: ", counts, " | Spark=", pm.get_spark_points("permanent_val_dorphee"))
	if counts["SSR"] + counts["UR"] < 12:
		printerr("FAIL: Hard pity SSR n'a pas garanti au moins 12 SSR/UR sur 1000 tirages")
		failures += 1

	var spark_res: Dictionary = gm.redeem_spark("permanent_val_dorphee", "orphee")
	if not spark_res.get("ok", false):
		printerr("FAIL: Spark redemption failed -> ", spark_res)
		failures += 1

	# 5. Vérification Save/Export/Import
	var exported: String = sm.export_save_string(pm.state)
	var imported: Dictionary = sm.import_save_string(exported)
	if imported.is_empty() or not imported.get("owned_chars", {}).has("orphee"):
		printerr("FAIL: Export/Import sauvegarde corrompu")
		failures += 1

	# 6. Chargement & instanciation de TOUTES les scènes .tscn
	var scenes_to_check := [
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
	for sp in scenes_to_check:
		if not ResourceLoader.exists(sp):
			printerr("FAIL: scène introuvable -> ", sp)
			failures += 1
			continue
		var packed := load(sp) as PackedScene
		if packed == null:
			printerr("FAIL: impossible de charger PackedScene -> ", sp)
			failures += 1
			continue
		var inst := packed.instantiate()
		if inst == null:
			printerr("FAIL: impossible d'instancier -> ", sp)
			failures += 1
		else:
			if inst.get_script() == null:
				printerr("FAIL: script null (erreur de parse) sur -> ", sp)
				failures += 1
			inst.free()
	print("Scènes vérifiées et instanciées: ", scenes_to_check.size(), "/18")

	# Reset save pour livrer une sauvegarde neuve propre
	pm.init_new_game()

	if failures == 0:
		print("ALL_HEADLESS_TESTS_PASSED")
		quit(0)
	else:
		printerr("HEADLESS_TESTS_FAILED: ", failures)
		quit(1)
