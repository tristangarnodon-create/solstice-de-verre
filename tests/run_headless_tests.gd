extends SceneTree
## Suite de tests QA V3.0 :
## - Dimensions studio (cartes 640x360, 24 persos 384x448, 8 boss 448x448, title/gacha 1280x720)
## - Boutique d'Éclats d'Argent, DialogueOverlay + contexte décor, Faille persistante, Gacha, et 18 scènes.

func _init() -> void:
	call_deferred("_run_tests")


func _check_png_size(res_path: String, expected: Vector2i) -> int:
	if not FileAccess.file_exists(res_path):
		printerr("FAIL: fichier manquant -> ", res_path)
		return 1
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if img == null or img.get_size() != expected:
		printerr("FAIL: dimensions ", res_path, " attendu ", expected, " obtenu ", (img.get_size() if img else Vector2i.ZERO))
		return 1
	return 0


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

	# 1. 24 persos, assets HD/portraits/spritesheets 384x448
	if gd.characters.size() != 24:
		printerr("FAIL: attendu 24 personnages")
		failures += 1
	for c in gd.characters:
		if str(c.get("short_name", "")) == "" or str(c.get("short_name", "")) == "Maître":
			printerr("FAIL: short_name invalide pour ", c["id"])
			failures += 1
		for key in ["hd", "portrait_0", "portrait_1", "portrait_2", "avatar"]:
			if not FileAccess.file_exists(c["assets"][key]):
				printerr("FAIL: asset manquant -> ", c["assets"][key])
				failures += 1
		failures += _check_png_size(c["assets"]["spritesheet"], Vector2i(384, 448))

	# 2. 14 cartes 640x360 + 8 boss 448x448 + title/gacha 1280x720
	for d in gd.districts:
		for mode in ["day", "white"]:
			failures += _check_png_size("res://assets/pixel/maps/%s_%s.png" % [d["id"], mode], Vector2i(640, 360))
	for mode in ["day", "white"]:
		failures += _check_png_size("res://assets/pixel/maps/hub_refuge_%s.png" % mode, Vector2i(640, 360))
	for b in gd.bosses:
		failures += _check_png_size("res://assets/pixel/bosses/%s_sheet.png" % b["id"], Vector2i(448, 448))
	failures += _check_png_size("res://assets/pixel/ui/title_bg.png", Vector2i(1280, 720))
	failures += _check_png_size("res://assets/pixel/ui/gacha_bg.png", Vector2i(1280, 720))

	# 3. Unicité des 24 quêtes d'affinité
	var seen_intros := {}
	for cid in gd.affinity_quests.keys():
		var intro: String = gd.affinity_quests[cid]["dialogue"][0]["text"]
		if seen_intros.has(intro) or "voir Maître" in intro:
			printerr("FAIL: quête d'affinité dupliquée -> ", cid)
			failures += 1
		seen_intros[intro] = true
	if seen_intros.size() != 24:
		printerr("FAIL: attendu 24 quêtes d'affinité uniques")
		failures += 1

	# 4. Boutique d'Éclats d'Argent + Faille persistante
	pm.init_new_game()
	pm.add_silver_shards(100)
	var s1: Dictionary = pm.buy_shop_item("pearls_160")
	var s2: Dictionary = pm.buy_shop_item("ink_40")
	var s3: Dictionary = pm.buy_shop_item("rare_memory")
	if not (s1.get("ok", false) and s2.get("ok", false) and s3.get("ok", false)):
		printerr("FAIL: buy_shop_item échoué")
		failures += 1

	pm.reset_rift_run()
	pm.add_rift_perk("+15% ATQ")
	pm.advance_rift_run()
	if int(pm.active_rift_run.get("floor", 1)) != 2:
		printerr("FAIL: active_rift_run n'a pas avancé à l'étage 2")
		failures += 1
	pm.reset_rift_run()

	# 5. DialogueOverlay contextuel sans bouton Skip
	var dlg_packed := load("res://scenes/story/DialogueOverlay.tscn") as PackedScene
	var dlg := dlg_packed.instantiate()
	root.add_child(dlg)
	dlg.call("start_dialogue", gd.call("get_chapter", "act1_ch1")["dialogue"], {"district": "quai_13", "white_hour": true})
	if dlg.find_child("*Skip*", true, false) != null:
		printerr("FAIL: bouton Skip interdit détecté")
		failures += 1
	dlg.free()

	# 6. Simulation Gacha 1000 tirages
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

	# 7. Chargement & instanciation des 18 scènes .tscn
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
	print("Scènes vérifiées V3.0: ", scenes.size(), "/18")

	pm.init_new_game()
	if failures == 0:
		print("ALL_V3_QA_TESTS_PASSED")
		quit(0)
	else:
		printerr("V3_QA_FAILED: ", failures)
		quit(1)
