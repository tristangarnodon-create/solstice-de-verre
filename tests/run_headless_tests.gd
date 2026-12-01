extends SceneTree
## Suite de tests QA V16.0 :
## - Dimensions studio (cartes 640x360, 24 persos 384x448, 8 boss 448x448, title/gacha 1280x720)
## - Shader Heure Blanche, Boutique d'Éclats, Faille persistante, 20 Missions, 10/10 Réactions fidèles, Passifs Aurélia/Orphée, Stress-test combat 24 héros, Graphe Relations biparti, Localisation FR, README et 19 scènes.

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
		failures += _check_png_size("res://assets/pixel/maps/grande_verriere_%s.png" % mode, Vector2i(640, 360))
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

	# 4b. Missions V4.0 (20 Hauts Faits) + Réactions Mnésiques
	var missions: Array = pm.get_missions_status()
	if missions.size() != 20:
		printerr("FAIL: attendu 20 missions Carnet de Veille, obtenu ", missions.size())
		failures += 1
	pm.record_stat("combats_won", 1)
	if not pm.has_claimable_missions():
		printerr("FAIL: has_claimable_missions() attendu true après combats_won=1")
		failures += 1
	var pearls_before: int = int(pm.state.get("pearls", 0))
	var claim_ok: bool = pm.claim_mission("m_win1")
	var claim_dup: bool = pm.claim_mission("m_win1")
	var pearls_after: int = int(pm.state.get("pearls", 0))
	if not claim_ok or claim_dup or (pearls_after - pearls_before) != 120:
		printerr("FAIL: claim_mission('m_win1') invalide -> ok=", claim_ok, " dup=", claim_dup, " delta=", pearls_after - pearls_before)
		failures += 1
	pm.record_reaction_discovered("dissonance+horlogerie")
	pm.record_reaction_discovered("Couture Brisée")
	pm.record_reaction_discovered("reliure+dissonance")
	var rx_disc: Array = pm.state.get("stats", {}).get("reactions_discovered", [])
	var rx_test: Dictionary = gd.call("get_reaction", "reliure", "dissonance")
	if str(rx_test.get("key", "")) != "dissonance+reliure":
		printerr("FAIL: get_reaction doit inclure key=dissonance+reliure")
		failures += 1
	if not ("dissonance+horlogerie" in rx_disc) or not ("dissonance+reliure" in rx_disc) or rx_disc.count("dissonance+reliure") != 1:
		printerr("FAIL: normalisation record_reaction_discovered invalide -> ", rx_disc)
		failures += 1

	# 4c. V6.0 Progression : Chef d'équipe, Amélioration/Retrait Éclats & 8 Sets 2p
	pm._ensure_char_owned("noemi")
	if not pm.set_team_leader("noemi") or str(pm.state.get("active_team", [""])[0]) != "noemi":
		printerr("FAIL: set_team_leader('noemi') échoué")
		failures += 1
	pm.equip_memory("seraphine", "mem_init_1")
	var atk_before: int = int(pm.get_effective_stats("seraphine").get("atk", 0))
	pm.add_mnemonic_ink(50)
	var up_res: Dictionary = pm.upgrade_memory("mem_init_1")
	var atk_after: int = int(pm.get_effective_stats("seraphine").get("atk", 0))
	if not bool(up_res.get("ok", false)) or int(up_res.get("level", 1)) != 2 or atk_after <= atk_before:
		printerr("FAIL: upgrade_memory('mem_init_1') invalide -> ", up_res, " atk ", atk_before, "->", atk_after)
		failures += 1
	if not pm.unequip_memory("seraphine", "Fragment") or str(pm.get_char_progress("seraphine").get("memories", {}).get("Fragment", "x")) != "":
		printerr("FAIL: unequip_memory('seraphine', 'Fragment') échoué")
		failures += 1

	var test_sets := [
		["set_porcelaine", "def"],
		["set_valserose", "skill_dmg_bonus"],
		["set_meridien", "energy_recharge"],
		["set_quai_13", "ult_dmg_bonus"],
		["set_lanterne", "heal_bonus"],
		["set_poussiere_or", "reaction_bonus"],
	]
	for ts in test_sets:
		var sid_t: String = str(ts[0])
		var stat_k: String = str(ts[1])
		pm.init_new_game()
		var base_s: Dictionary = pm.get_effective_stats("seraphine")
		var m_a := {"uid": "t_%s_1" % sid_t, "set_id": sid_t, "slot": "Fragment", "level": 1, "atk_flat": 0, "hp_flat": 0}
		var m_b := {"uid": "t_%s_2" % sid_t, "set_id": sid_t, "slot": "Sceau", "level": 1, "atk_flat": 0, "hp_flat": 0}
		pm.state["memory_inventory"].append(m_a)
		pm.state["memory_inventory"].append(m_b)
		pm.equip_memory("seraphine", m_a["uid"])
		pm.equip_memory("seraphine", m_b["uid"])
		var mod_s: Dictionary = pm.get_effective_stats("seraphine")
		if float(mod_s.get(stat_k, 0.0)) <= float(base_s.get(stat_k, 0.0)):
			printerr("FAIL: bonus 2p manquant pour ", sid_t, " (", stat_k, "): ", base_s.get(stat_k), " -> ", mod_s.get(stat_k))
			failures += 1

	var bad_pull: Dictionary = gm.pull("permanent_val_dorphee", 0)
	if bool(bad_pull.get("ok", true)):
		printerr("FAIL: GachaManager.pull(..., 0) doit échouer")
		failures += 1

	# 4d. V8.0 Reliques signatures, Boss Rush échelonné & import sécurisé
	pm.init_new_game()
	var sig_s: Dictionary = pm.get_effective_stats("seraphine")
	if float(sig_s.get("skill_dmg_bonus", 0.0)) < 0.149 or float(sig_s.get("ult_dmg_bonus", 0.0)) < 0.149:
		printerr("FAIL: Passif Relique Signature +15% non appliqué -> ", sig_s)
		failures += 1
	var p_b0: int = int(pm.state.get("pearls", 0))
	pm.record_boss_rank("eclipse_de_verre", "S")
	var p_b1: int = int(pm.state.get("pearls", 0))
	pm.record_boss_rank("eclipse_de_verre", "SSS")
	var p_b2: int = int(pm.state.get("pearls", 0))
	if (p_b1 - p_b0) != 1200 or (p_b2 - p_b1) != 150:
		printerr("FAIL: record_boss_rank échelonné invalide -> +", p_b1 - p_b0, " puis +", p_b2 - p_b1)
		failures += 1
	pm.import_state({"owned_chars": {"seraphine": {"level": 2}}})
	if not pm.state.has("stats") or not pm.state.has("claimed_missions") or not pm.state.has("gacha"):
		printerr("FAIL: import_state n'a pas migré les champs manquants")
		failures += 1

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

	# 7. Chargement & instanciation des 19 scènes .tscn + vérifs structurelles V4.0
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
		"res://scenes/ui/MissionsScreen.tscn",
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
		elif sp == "res://scenes/boot/TitleScreen.tscn":
			if inst.get_node_or_null("ConfirmNewModal") == null:
				printerr("FAIL: TitleScreen doit posséder ConfirmNewModal")
				failures += 1
		elif sp == "res://scenes/ui/ArchivesScreen.tscn":
			root.add_child(inst)
			var tabs := inst.get_node_or_null("Margin/VBox/Tabs") as TabContainer
			if tabs == null or tabs.get_tab_count() != 5 or tabs.get_tab_title(2) != "Val-d'Orphée" or tabs.get_tab_title(4) != "Factions & Lois":
				printerr("FAIL: ArchivesScreen doit posséder 5 onglets français (Val-d'Orphée, Factions & Lois)")
				failures += 1
			root.remove_child(inst)
		elif sp == "res://scenes/roster/RosterScreen.tscn":
			root.add_child(inst)
			var rtabs := inst.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/RightTabs") as TabContainer
			if inst.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/Actions/TeamRow/BtnLeader") == null:
				printerr("FAIL: RosterScreen doit posséder .../Actions/TeamRow/BtnLeader")
				failures += 1
			if rtabs == null or rtabs.get_tab_title(2) != "Mémoires":
				printerr("FAIL: RosterScreen onglet 2 doit s'intituler Mémoires")
				failures += 1
			root.remove_child(inst)
		elif sp == "res://scenes/world/DistrictMap.tscn":
			if inst.get_node_or_null("HUD/MinimapPanel/MinimapCanvas") == null or inst.get_node_or_null("HUD/LoreModal") == null or inst.get_node_or_null("HUD/BtnInteract") == null:
				printerr("FAIL: DistrictMap doit posséder MinimapCanvas, LoreModal et BtnInteract")
				failures += 1
		elif sp == "res://scenes/combat/CombatArena.tscn":
			if inst.get_node_or_null("HUD/ResultPanel/VBox/BtnRetry") == null:
				printerr("FAIL: CombatArena doit posséder HUD/ResultPanel/VBox/BtnRetry")
				failures += 1
		elif sp == "res://scenes/ui/SettingsScreen.tscn":
			if inst.get_node_or_null("Margin/VBox/List/PerfRow/BtnFullscreen") == null:
				printerr("FAIL: SettingsScreen doit posséder PerfRow/BtnFullscreen")
				failures += 1
		if inst:
			inst.free()
	print("Scènes vérifiées V16.0: ", scenes.size(), "/19")

	# 8. Shader atmosphérique Heure Blanche
	var atmo_sh := load("res://shaders/white_hour_atmosphere.gdshader")
	if atmo_sh == null:
		printerr("FAIL: shader white_hour_atmosphere.gdshader introuvable ou invalide")
		failures += 1

	# 9. Audits V9.0 : Raffinement Relique (R0->R1), D-Pad InputMap et intégrité Campagne
	pm.add_silver_shards(5000)
	for _r in range(7):
		if not pm.upgrade_relic("seraphine"):
			printerr("FAIL: upgrade_relic seraphine a échoué prématurément")
			failures += 1
			break
	var s_prog: Dictionary = pm.get_char_progress("seraphine")
	var s_eff: Dictionary = pm.get_effective_stats("seraphine")
	if int(s_prog.get("relic_level", 1)) != 8 or int(s_prog.get("relic_refine", 0)) != 1 or float(s_eff.get("relic_sig_bonus", 0.0)) < 0.179:
		printerr("FAIL: raffinement relique R0->R1 invalide -> lv=", s_prog.get("relic_level", 1), " ref=", s_prog.get("relic_refine", 0), " sig=", s_eff.get("relic_sig_bonus", 0.0))
		failures += 1

	var expected_dpad := {"switch_1": 13, "switch_2": 11, "switch_3": 14, "switch_4": 12}
	for act_name in expected_dpad.keys():
		var found_pad := false
		for ev in InputMap.action_get_events(act_name):
			if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == int(expected_dpad[act_name]):
				found_pad = true
				break
		if not found_pad:
			printerr("FAIL: D-Pad manquant sur ", act_name)
			failures += 1

	for act_data in gd.story_acts:
		for ch_data in act_data.get("chapters", []):
			var dist_id: String = str(ch_data.get("district", ""))
			if not gd.districts_by_id.has(dist_id):
				printerr("FAIL: district inconnu dans chapitre ", ch_data.get("id", ""), " -> ", dist_id)
				failures += 1
			var boss_id: String = str(ch_data.get("boss", ""))
			if boss_id != "" and not gd.bosses_by_id.has(boss_id):
				printerr("FAIL: boss inconnu dans chapitre ", ch_data.get("id", ""), " -> ", boss_id)
				failures += 1
			for eid in ch_data.get("enemies", []):
				if not gd.enemies_by_id.has(str(eid)):
					printerr("FAIL: ennemi inconnu dans chapitre ", ch_data.get("id", ""), " -> ", eid)
					failures += 1
			var uch: String = str(ch_data.get("unlock_char", ""))
			if uch != "" and not gd.characters_by_id.has(uch):
				printerr("FAIL: unlock_char inconnu -> ", uch)
				failures += 1

	# 10. Audits V10.0 : Constellations C6 noms français + C4 réaction + SaveManager atomique + UI V10
	var bad_c6_tokens := ["de Maître", "de Lady", "de Père", "de Professeur", "de Automaton-09", "de A", "de E", "de É", "de I", "de O"]
	for ch_item in gd.characters:
		for con_item in ch_item.get("constellations", []):
			if int(con_item.get("level", 0)) == 6:
				var c6_name: String = str(con_item.get("name", ""))
				for bad_tok in bad_c6_tokens:
					if bad_tok in c6_name:
						printerr("FAIL: nom C6 invalide pour ", ch_item["id"], " -> ", c6_name)
						failures += 1

	s_prog["constellation"] = 4
	var c4_eff: Dictionary = pm.get_effective_stats("seraphine")
	if float(c4_eff.get("reaction_bonus", 0.0)) < 0.249:
		printerr("FAIL: C4 reaction_bonus invalide -> ", c4_eff.get("reaction_bonus", 0.0))
		failures += 1

	sm.save_game({"v10_marker": 111})
	sm.save_game({"v10_marker": 222})
	var corrupt_f := FileAccess.open("user://save_slot_1.dat", FileAccess.WRITE)
	if corrupt_f:
		corrupt_f.store_string("{CORRUPTED_SAVE")
		corrupt_f.close()
	var recovered: Dictionary = sm.load_game()
	if int(recovered.get("v10_marker", 0)) != 111:
		printerr("FAIL: SaveManager fallback backup invalide -> ", recovered)
		failures += 1
	sm.save_game({"v10_marker": 333})
	var bak_raw := FileAccess.get_file_as_string("user://save_slot_1.bak")
	if "CORRUPTED_SAVE" in bak_raw:
		printerr("FAIL: SaveManager a écrasé le backup avec une sauvegarde corrompue")
		failures += 1

	var rift_inst := (load("res://scenes/endgame/RiftRoguelite.tscn") as PackedScene).instantiate()
	root.add_child(rift_inst)
	var rbox := rift_inst.get_node_or_null("Margin/VBox/ChoicesBox")
	if rbox == null or rbox.get_child_count() != 4 or not (rbox.get_child(0) is PanelContainer):
		printerr("FAIL: RiftRoguelite doit afficher 4 cartes PanelContainer structurées")
		failures += 1
	root.remove_child(rift_inst)
	rift_inst.free()

	var gacha_inst := (load("res://scenes/gacha/GachaScreen.tscn") as PackedScene).instantiate()
	root.add_child(gacha_inst)
	var feat_name := gacha_inst.get_node_or_null("Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatNameLbl") as Label
	if feat_name == null or feat_name.text == "" or feat_name.text == "Nom":
		printerr("FAIL: GachaScreen FeaturedCard non peuplée")
		failures += 1
	root.remove_child(gacha_inst)
	gacha_inst.free()

	var theme_res := load("res://assets/theme_solstice.tres") as Theme
	if theme_res == null or not theme_res.has_stylebox("slider", "HSlider") or not theme_res.has_stylebox("normal", "LineEdit") or not theme_res.has_stylebox("scroll", "VScrollBar") or not theme_res.has_stylebox("normal", "OptionButton") or not theme_res.has_stylebox("panel", "PopupMenu"):
		printerr("FAIL: theme_solstice.tres incomplet pour V10.0")
		failures += 1

	# 11. Audits V11.0 : Élisions C1-C6, Pause/Isolation CombatArena, TouchControls reset
	var bad_fr_tokens := ["de A", "de E", "de É", "de I", "de O"]
	for ch_el in gd.characters:
		for con_el in ch_el.get("constellations", []):
			var con_str: String = "%s %s" % [str(con_el.get("name", "")), str(con_el.get("desc", ""))]
			for bt in bad_fr_tokens:
				if bt in con_str:
					printerr("FAIL: élision FR invalide dans ", ch_el["id"], " -> ", con_str)
					failures += 1

	pm.active_rift_run["perks"] = ["+15% ATQ (Test V11)"]
	var arena := (load("res://scenes/combat/CombatArena.tscn") as PackedScene).instantiate()
	arena.set("config", {"district": "pont_brise", "type": "boss", "boss_id": "dissonance_quai", "boss_rush_id": "dissonance_quai"})
	root.add_child(arena)
	var ap_node := arena.get_node_or_null("PlayerController")
	if arena.process_mode != Node.PROCESS_MODE_ALWAYS or arena.get_node("Enemies").process_mode != Node.PROCESS_MODE_PAUSABLE or ap_node.process_mode != Node.PROCESS_MODE_PAUSABLE or arena.get_node("Diurnes").process_mode != Node.PROCESS_MODE_PAUSABLE:
		printerr("FAIL: process_mode Pause invalide sur CombatArena")
		failures += 1
	var leaked_perks: Array = ap_node.get("rift_perks")
	if not leaked_perks.is_empty():
		printerr("FAIL: rift_perks ont fuité hors Faille -> ", leaked_perks)
		failures += 1
	root.remove_child(arena)
	arena.free()

	var tc := (load("res://scenes/ui/TouchControls.tscn") as PackedScene).instantiate()
	root.add_child(tc)
	Input.action_press("attack")
	tc.call("_reset_stick")
	if Input.is_action_pressed("attack"):
		printerr("FAIL: TouchControls._reset_stick n'a pas relâché l'action tactile")
		failures += 1
	root.remove_child(tc)
	tc.free()

	# 12. Audits V12.0 : Zéro Markdown brut, 24 biographies Affinité non tronquées, Spark historique, Graphe Relations
	for ch_md in gd.characters:
		for fkey in ["history", "psychology", "secret", "powers_lore"]:
			if "*" in str(ch_md.get(fkey, "")):
				printerr("FAIL: astérisque Markdown dans ", ch_md["id"], ".", fkey)
				failures += 1

	if gd.affinity_quests.size() != 24:
		printerr("FAIL: attendu 24 quêtes d'affinité, obtenu ", gd.affinity_quests.size())
		failures += 1
	for aq_id in gd.affinity_quests.keys():
		var aq_dlg: Array = gd.affinity_quests[aq_id].get("dialogue", [])
		for dl_item in aq_dlg:
			if str(dl_item.get("speaker", "")) == str(dl_item.get("other", "")) and str(dl_item.get("other", "")) != "":
				printerr("FAIL: auto-dialogue speaker == other dans ", aq_id)
				failures += 1
			if "*" in str(dl_item.get("text", "")):
				printerr("FAIL: astérisque Markdown dans dialogue affinité ", aq_id)
				failures += 1
		if aq_dlg.size() > 3 and str(aq_dlg[3].get("text", "")).ends_with("…"):
			printerr("FAIL: biographie affinité tronquée (…) pour ", aq_id)
			failures += 1

	pm.add_spark_points("permanent_val_dorphee", 250)
	var sp_res: Dictionary = gm.redeem_spark("permanent_val_dorphee", "orphee")
	var g_hist: Array = pm.state.get("gacha", {}).get("history", [])
	var spark_logged := false
	for h_entry in g_hist:
		if str(h_entry.get("char_id", "")) == "orphee":
			spark_logged = true
			break
	if not bool(sp_res.get("ok", false)) or not spark_logged:
		printerr("FAIL: redeem_spark n'a pas enregistré orphee dans gacha_history")
		failures += 1

	var arch_g := (load("res://scenes/ui/ArchivesScreen.tscn") as PackedScene).instantiate()
	root.add_child(arch_g)
	var g_nodes: Dictionary = arch_g.get("_graph_nodes")
	if g_nodes.size() != 24:
		printerr("FAIL: graphe Relations attendu 24 nœuds, obtenu ", g_nodes.size())
		failures += 1
	var left_ys: Array[float] = []
	var right_ys: Array[float] = []
	for gk in g_nodes.keys():
		var gp: Vector2 = g_nodes[gk]
		if gp.x < 500.0:
			left_ys.append(gp.y)
		else:
			right_ys.append(gp.y)
	left_ys.sort()
	right_ys.sort()
	for yi in range(1, left_ys.size()):
		if absf(left_ys[yi] - left_ys[yi - 1]) < 28.0:
			printerr("FAIL: chevauchement colonne gauche Relations -> ", left_ys[yi - 1], " vs ", left_ys[yi])
			failures += 1
	for yi in range(1, right_ys.size()):
		if absf(right_ys[yi] - right_ys[yi - 1]) < 28.0:
			printerr("FAIL: chevauchement colonne droite Relations -> ", right_ys[yi - 1], " vs ", right_ys[yi])
			failures += 1
	root.remove_child(arch_g)
	arch_g.free()

	# 13. Audits V13.0 : SlashVFX PROCESS_MODE_PAUSABLE, Historique Gacha lisible, LivingHub sans troncature
	var vfx_inst := SlashVFX.new()
	vfx_inst.setup_vfx("slash_arc", Vector2.ZERO, Color.WHITE)
	if vfx_inst.process_mode != Node.PROCESS_MODE_PAUSABLE:
		printerr("FAIL: SlashVFX doit être PROCESS_MODE_PAUSABLE")
		failures += 1
	vfx_inst.free()

	pm.record_gacha_history("permanent_val_dorphee", "orphee", "UR")
	var g_ui := (load("res://scenes/gacha/GachaScreen.tscn") as PackedScene).instantiate()
	root.add_child(g_ui)
	g_ui.call("_open_history")
	var hist_rt := g_ui.get_node_or_null("InfoModal/VBox/Scroll/Text") as RichTextLabel
	if hist_rt == null or not ("Écho de Val-d'Orphée" in hist_rt.text) or ("permanent_val_dorphee" in hist_rt.text) or bool(g_ui.get("_is_pulling")):
		printerr("FAIL: GachaScreen._open_history n'affiche pas le nom lisible ou _is_pulling invalide")
		failures += 1
	root.remove_child(g_ui)
	g_ui.free()

	var hub_ui := (load("res://scenes/hub/LivingHub.tscn") as PackedScene).instantiate()
	root.add_child(hub_ui)
	var agents: Array = hub_ui.get("_npc_agents")
	for ag_d in agents:
		var blbl: Label = ag_d["bark"]
		if blbl.text.ends_with("…"):
			printerr("FAIL: pilule allié Refuge tronquée -> ", blbl.text)
			failures += 1
	root.remove_child(hub_ui)
	hub_ui.free()

	# 14. Audits V14.0 : 10 Réactions, Stress-test combat 24 héros, Localisation FR UI, README.md
	var disc_keys: Array = gd.disciplines.keys()
	var rx_keys: Dictionary = {}
	for i in range(disc_keys.size()):
		for j in range(i + 1, disc_keys.size()):
			var d_a: String = str(disc_keys[i])
			var d_b: String = str(disc_keys[j])
			var rx_d: Dictionary = gd.get_reaction(d_a, d_b)
			if rx_d.is_empty() or str(rx_d.get("name", "")) == "" or str(rx_d.get("key", "")) == "":
				printerr("FAIL: réaction manquante pour ", d_a, " + ", d_b)
				failures += 1
			else:
				rx_keys[str(rx_d["key"])] = true
	if rx_keys.size() != 10:
		printerr("FAIL: attendu 10 réactions uniques, obtenu ", rx_keys.size())
		failures += 1

	var arena24: Node = (load("res://scenes/combat/CombatArena.tscn") as PackedScene).instantiate()
	root.add_child(arena24)
	arena24.call("start_encounter", {"district": "grande_verriere", "boss": "soleil_froid", "waves": 1})
	var pl24: Node = arena24.get_node("PlayerController")
	for ch_d in gd.characters:
		var cid: String = str(ch_d["id"])
		pl24.call("init_team", [cid])
		var sp24: Sprite2D = pl24.get("sprite") as Sprite2D
		if str(pl24.call("get_active_id")) != cid or sp24 == null or sp24.texture == null:
			printerr("FAIL: init combat héros invalide -> ", cid)
			failures += 1
		pl24.call("perform_attack")
		pl24.call("perform_skill")
		var te24: Dictionary = pl24.get("team_energy")
		te24[cid] = 100.0
		pl24.call("perform_ultimate")
		pl24.set("dodge_cooldown", 0.0)
		pl24.call("perform_dodge")
		pl24.set("parry_cooldown", 0.0)
		pl24.call("perform_parry")
		pl24.call("cycle_fuel")
	await create_timer(0.08, true, false, true).timeout
	root.remove_child(arena24)
	arena24.free()
	Engine.time_scale = 1.0
	paused = false

	var roster_fr: Node = (load("res://scenes/roster/RosterScreen.tscn") as PackedScene).instantiate()
	root.add_child(roster_fr)
	var btn_anim_fr: Button = roster_fr.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/ArtCol/BtnAnim") as Button
	var info_fr: RichTextLabel = roster_fr.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/InfoText") as RichTextLabel
	if btn_anim_fr == null or btn_anim_fr.text != "Anim Chibi : Repos" or info_fr == null or not ("Duelliste" in info_fr.text) or not ("Mêlée" in info_fr.text) or ("Duelist" in info_fr.text) or ("melee" in info_fr.text) or ("Idle" in info_fr.text):
		printerr("FAIL: localisation FR RosterScreen incomplète")
		failures += 1
	root.remove_child(roster_fr)
	roster_fr.free()

	var set_fr: Node = (load("res://scenes/ui/SettingsScreen.tscn") as PackedScene).instantiate()
	root.add_child(set_fr)
	var btn_fps_fr: Button = set_fr.get_node_or_null("Margin/VBox/List/PerfRow/BtnFps") as Button
	var btn_fs_fr: Button = set_fr.get_node_or_null("Margin/VBox/List/PerfRow/BtnFullscreen") as Button
	var dlc_lbl_fr: Label = set_fr.get_node_or_null("Margin/VBox/List/DlcLbl") as Label
	if btn_fps_fr == null or not ("Désactivé" in btn_fps_fr.text) or ("OFF" in btn_fps_fr.text) or btn_fs_fr == null or not ("Désactivé" in btn_fs_fr.text) or ("OFF" in btn_fs_fr.text) or dlc_lbl_fr == null or not ("v1.0.0" in dlc_lbl_fr.text):
		printerr("FAIL: localisation FR SettingsScreen incomplète")
		failures += 1
	root.remove_child(set_fr)
	set_fr.free()

	if not FileAccess.file_exists("res://README.md") or FileAccess.get_file_as_string("res://README.md").length() <= 2000:
		printerr("FAIL: README.md absent ou incomplet (<= 2000 caractères)")
		failures += 1

	pm.import_state({"pearls": 500})
	if not pm.is_char_owned("seraphine"):
		printerr("FAIL: _migrate_state_defaults n'a pas restauré owned_chars.seraphine")
		failures += 1

	# 15. Audits V15.0 : Graphe Relations biparti, Réactions FR lisibles, CombatArena retraite/Roguelite, TouchControls ATQ/déconnexion, GachaScreen opacité & README factuel
	var arch_v15: Node = (load("res://scenes/ui/ArchivesScreen.tscn") as PackedScene).instantiate()
	root.add_child(arch_v15)
	var gn15: Dictionary = arch_v15.get("_graph_nodes")
	for r15 in gd.relations:
		var ra15: String = str(r15["a"])
		var rb15: String = str(r15["b"])
		var left_a: bool = (gn15[ra15] as Vector2).x < 500.0
		var left_b: bool = (gn15[rb15] as Vector2).x < 500.0
		if left_a == left_b:
			printerr("FAIL: relation intra-colonne dans ArchivesScreen -> ", ra15, " <-> ", rb15)
			failures += 1
	var lore_list15: Node = arch_v15.get_node_or_null("Margin/VBox/Tabs/Val_dOrphee/Scroll/List")
	var found_pretty_rx := false
	if lore_list15:
		for ch_lbl in lore_list15.get_children():
			if ch_lbl is Label:
				var lt: String = (ch_lbl as Label).text
				if ("echo_pur+" in lt) or ("dissonance+" in lt):
					printerr("FAIL: clé brute dans Archives Réactions -> ", lt)
					failures += 1
				if "La Dissonance + La Reliure" in lt:
					found_pretty_rx = true
	if not found_pretty_rx:
		printerr("FAIL: libellé français 'La Dissonance + La Reliure' absent de ArchivesScreen")
		failures += 1
	root.remove_child(arch_v15)
	arch_v15.free()

	var arena_r: Node = (load("res://scenes/combat/CombatArena.tscn") as PackedScene).instantiate()
	root.add_child(arena_r)
	arena_r.call("start_encounter", {"district": "pont_brise", "enemies": ["echo_errant"], "rift_floor": 2})
	arena_r.call("_toggle_pause")
	arena_r.call("_finish_combat", false)
	var p_pan: Control = arena_r.get_node_or_null("HUD/PausePanel") as Control
	var r_pan: Control = arena_r.get_node_or_null("HUD/ResultPanel") as Control
	var r_btn: Control = arena_r.get_node_or_null("HUD/ResultPanel/VBox/BtnRetry") as Control
	var r_txt: Label = arena_r.get_node_or_null("HUD/ResultPanel/VBox/ResultText") as Label
	if p_pan == null or p_pan.visible or r_pan == null or not r_pan.visible or r_btn == null or r_btn.visible or bool(arena_r.get("_last_victory")):
		printerr("FAIL: CombatArena retraite/Roguelite PausePanel ou BtnRetry invalide")
		failures += 1
	arena_r.call("_finish_combat", true)
	if r_txt == null or not ("coups" in r_txt.text) or ("hits" in r_txt.text):
		printerr("FAIL: CombatArena victoire n'affiche pas 'coups' en FR")
		failures += 1
	root.remove_child(arena_r)
	arena_r.free()
	paused = false
	Engine.time_scale = 1.0

	var im: Node = root.get_node("InputManager")
	var conns_before: int = im.input_mode_changed.get_connections().size()
	var tc15: Node = (load("res://scenes/ui/TouchControls.tscn") as PackedScene).instantiate()
	root.add_child(tc15)
	var btn_atk15: Button = tc15.get_node_or_null("RightCluster/BtnAtk") as Button
	if btn_atk15 == null or btn_atk15.text != "ATQ":
		printerr("FAIL: TouchControls BtnAtk doit afficher ATQ")
		failures += 1
	root.remove_child(tc15)
	tc15.free()
	if im.input_mode_changed.get_connections().size() != conns_before:
		printerr("FAIL: TouchControls n'a pas déconnecté InputManager.input_mode_changed")
		failures += 1

	var g15: Node = (load("res://scenes/gacha/GachaScreen.tscn") as PackedScene).instantiate()
	root.add_child(g15)
	for ov_name in ["SoloRevealOverlay", "RevealOverlay", "CinematicOverlay"]:
		var ov: ColorRect = g15.get_node_or_null(ov_name) as ColorRect
		if ov == null or ov.color.a < 0.99:
			printerr("FAIL: GachaScreen overlay non opaque -> ", ov_name)
			failures += 1
	root.remove_child(g15)
	g15.free()

	var readme_txt: String = FileAccess.get_file_as_string("res://README.md")
	if not ("Transmutation" in readme_txt) or not ("8 Sets de Mémoires" in readme_txt) or not ("250" in readme_txt) or ("Optique" in readme_txt) or ("6 Sets de Mémoires" in readme_txt) or ("Spark (180" in readme_txt):
		printerr("FAIL: README.md contient des données factuelles périmées")
		failures += 1

	# 16. Audits V16.0 : Fidélité 10/10 Réactions, Passifs Aurélia/Orphée & DialogueOverlay ui_accept
	var arena16: Node = (load("res://scenes/combat/CombatArena.tscn") as PackedScene).instantiate()
	arena16.set("config", {"district": "pont_brise", "type": "wave", "enemies": ["echo_errant", "dissonance_mineure"], "diurnes": 0})
	root.add_child(arena16)
	await process_frame
	var en_root16: Node = arena16.get_node("Enemies")
	var pl16: Node = arena16.get_node("PlayerController")
	pl16.call("init_team", ["seraphine", "aurelia", "orphee"])
	var en_list16: Array = en_root16.get_children()
	if en_list16.size() < 2:
		printerr("FAIL: arena16 doit avoir 2 ennemis")
		failures += 1
	else:
		var e1: Node = en_list16[0]
		var e2: Node = en_list16[1]
		e1.set("position", Vector2(20, 0))
		e2.set("position", Vector2(55, 0))
		e1.set("max_hp", 50000)
		e1.set("hp", 50000)
		e2.set("max_hp", 50000)
		e2.set("hp", 50000)

		e1.set("primed_discipline", "dissonance")
		e1.call("apply_hit", 100, "transmutation", false, Vector2.ZERO, 2.0, 0.0)
		if absf(float(e1.get("dot_timer")) - 5.0) > 0.05:
			printerr("FAIL: dot_burn doit durer 5.0s")
			failures += 1
		e1.set("dot_timer", 0.05)
		var hp_before_burst: int = int(e1.get("hp"))
		e1.call("_physics_process", 0.10)
		if int(e1.get("hp")) >= hp_before_burst:
			printerr("FAIL: dot_burn n'a pas déclenché l'explosion finale")
			failures += 1

		e1.set("stagger_timer", 0.0)
		e1.set("primed_discipline", "reliure")
		e1.call("apply_hit", 100, "transmutation", false, Vector2.ZERO, 2.0, 0.0)
		if float(e1.get("stagger_timer")) < 2.49:
			printerr("FAIL: snare_gold doit pétrifier 2.5s")
			failures += 1

		e1.set("slow_timer", 0.0)
		e1.set("def_debuff_timer", 4.0)
		e1.set("primed_discipline", "horlogerie")
		e1.call("apply_hit", 100, "reliure", false, Vector2.ZERO, 2.0, 0.0)
		if float(e1.get("slow_timer")) < 2.99 or float(e1.get("def_debuff_timer")) <= 5.0:
			printerr("FAIL: time_bind doit ralentir et prolonger les affaiblissements")
			failures += 1

		e1.set("stagger_timer", 0.0)
		var p_before: float = float(e1.get("posture"))
		e1.set("primed_discipline", "dissonance")
		e1.call("apply_hit", 100, "echo_pur", false, Vector2.ZERO, 0.0, 0.0)
		if float(e1.get("posture")) >= p_before:
			printerr("FAIL: true_dmg doit entamer la posture")
			failures += 1

		var e2_hp_before: int = int(e2.get("hp"))
		pl16.call("_handle_reaction_effects", gd.get_reaction("dissonance", "horlogerie"), e1, "horlogerie")
		if int(e2.get("hp")) >= e2_hp_before:
			printerr("FAIL: aoe_shock doit blesser les ennemis voisins")
			failures += 1

		var au_before: int = int(pl16.get("aurelia_stacks"))
		pl16.call("_handle_reaction_effects", gd.get_reaction("reliure", "transmutation"), e1, "reliure")
		if int(pl16.get("aurelia_stacks")) != au_before + 1:
			printerr("FAIL: passif Aurélia doit cumuler sur Transmutation dans l'équipe")
			failures += 1

		var te16: Dictionary = pl16.get("team_energy")
		var or_before: float = float(te16.get("orphee", 0.0))
		e2.set("slow_timer", 0.0)
		pl16.call("_handle_reaction_effects", gd.get_reaction("echo_pur", "horlogerie"), e1, "horlogerie")
		if float(te16.get("orphee", 0.0)) <= or_before or float(e2.get("slow_timer")) < 2.99:
			printerr("FAIL: passif Orphée-Zéro ou propagation white_hour_slow invalide")
			failures += 1
	root.remove_child(arena16)
	arena16.free()
	paused = false
	Engine.time_scale = 1.0

	var dlg_txt: String = FileAccess.get_file_as_string("res://scripts/story/DialogueOverlay.gd")
	if not ("ui_accept" in dlg_txt):
		printerr("FAIL: DialogueOverlay.gd doit accepter ui_accept (Entrée)")
		failures += 1

	pm.init_new_game()
	var am := root.get_node_or_null("AudioManager")
	if am:
		am.call("stop_all")
	await process_frame
	await process_frame
	if failures == 0:
		print("ALL_V16_QA_TESTS_PASSED")
		quit(0)
	else:
		printerr("V16_QA_FAILED: ", failures)
		quit(1)
