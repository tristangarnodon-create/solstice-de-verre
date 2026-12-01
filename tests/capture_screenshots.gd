extends SceneTree
## Capture de 18 vrais screenshots GPU pour l'audit visuel complet V14.0.

const OUT_DIR := "C:/Users/trist/.gemini/antigravity/brain/53e9e594-4265-4325-8102-6afda7c815ea/scratch/screens_v14"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _snap(node: Node, filename: String, wait_frames: int = 6) -> void:
	root.add_child(node)
	for _i in range(wait_frames):
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(OUT_DIR.path_join(filename))
	print("CAPTURED:", filename)
	node.queue_free()
	await process_frame


func _inst(path: String) -> Node:
	return (load(path) as PackedScene).instantiate()


func _run_captures() -> void:
	await process_frame
	var pm := root.get_node("ProgressionManager")
	var gm := root.get_node("GachaManager")
	pm.init_new_game()
	pm.add_pearls(32000)
	gm.pull("permanent_val_dorphee", 10)
	pm.record_stat("combats_won", 3)
	pm.record_stat("parries_total", 5)
	pm.record_reaction_discovered("dissonance+reliure")
	pm.record_reaction_discovered("dissonance+horlogerie")
	pm.equip_memory("seraphine", "mem_init_1")
	pm.equip_memory("seraphine", "mem_init_2")
	pm.complete_chapter("act1_ch1")

	# 1. TitleScreen
	await _snap(_inst("res://scenes/boot/TitleScreen.tscn"), "01_title.png", 8)

	# 2. LivingHub
	await _snap(_inst("res://scenes/hub/LivingHub.tscn"), "02_hub.png", 8)

	# 3. CampaignScreen — 4 Actes + cartes illustrées
	await _snap(_inst("res://scenes/story/CampaignScreen.tscn"), "03_campaign_acts.png", 8)

	# 4. DistrictMap — Mini-carte radar & exploration
	await _snap(_inst("res://scenes/world/DistrictMap.tscn"), "04_district_minimap.png", 8)

	# 5. CombatArena (Boss Éclipse de Verre sur Quai 13 + TeamBar + BossPosture + ActionBar)
	var arena: Node = _inst("res://scenes/combat/CombatArena.tscn")
	arena.set("config", {"district": "quai_13", "type": "boss", "boss_id": "eclipse_de_verre", "diurnes": 2, "chapter_id": "act1_ch1"})
	await _snap(arena, "05_combat_boss.png", 8)

	# 6. DialogueOverlay avec décor pixel art Grande Verrière + 2 portraits
	var dlg: Node = _inst("res://scenes/story/DialogueOverlay.tscn")
	root.add_child(dlg)
	var ch1: Dictionary = root.get_node("GameData").call("get_chapter", "act1_ch1")
	dlg.call("start_dialogue", ch1["dialogue"], {"district": "grande_verriere", "white_hour": true})
	for _i in range(14):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("06_dialogue_scene.png"))
	print("CAPTURED: 06_dialogue_scene.png")

	# 7. DialogueOverlay — Mini-jeu Horlogerie dessiné (_draw)
	dlg.call("_launch_minigame", "calibrage_horloge", "Synchronisez l'aiguille sur 03h59", Callable())
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("07_dialogue_minigame.png"))
	print("CAPTURED: 07_dialogue_minigame.png")
	dlg.queue_free()
	await process_frame

	# 8. GachaScreen — Bannière & fond céleste
	var gacha: Node = _inst("res://scenes/gacha/GachaScreen.tscn")
	await _snap(gacha, "08_gacha_banner.png", 8)

	# 9. GachaScreen — Révélation individuelle plein écran HD
	var gacha_rev: Node = _inst("res://scenes/gacha/GachaScreen.tscn")
	root.add_child(gacha_rev)
	for _i in range(4):
		await process_frame
	gacha_rev.call("present_results", [{"char_id": "orphee", "rarity": "UR", "is_new": true, "constellation": 0, "bonus_shards": 5}])
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("09_gacha_reveal.png"))
	print("CAPTURED: 09_gacha_reveal.png")
	gacha_rev.queue_free()
	await process_frame

	# 10. RosterScreen — Onglet Profil V6.0 (Chef d'Équipe & grille 2 rangées)
	var roster: Node = _inst("res://scenes/roster/RosterScreen.tscn")
	root.add_child(roster)
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("10_roster_profil.png"))
	print("CAPTURED: 10_roster_profil.png")
	roster.queue_free()
	await process_frame

	# 11. MissionsScreen — Carnet de Veille (20 Hauts Faits)
	await _snap(_inst("res://scenes/ui/MissionsScreen.tscn"), "11_missions_carnet.png", 8)

	# 12. ArchivesScreen — Onglet Lore & Réactions Mnésiques (2/10 [✓])
	var arch: Node = _inst("res://scenes/ui/ArchivesScreen.tscn")
	root.add_child(arch)
	for _i in range(4):
		await process_frame
	var atabs := arch.get_node_or_null("Margin/VBox/Tabs") as TabContainer
	if atabs:
		atabs.current_tab = 2
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("12_archives_lore_reactions.png"))
	print("CAPTURED: 12_archives_lore_reactions.png")
	arch.queue_free()
	await process_frame

	# 13. BossRush — Épreuves des Rémanences (fond Quai 13)
	await _snap(_inst("res://scenes/endgame/BossRush.tscn"), "13_boss_rush.png", 8)

	# 14. RiftRoguelite — Faille de la 63e Minute (fond Basse-Horloge)
	await _snap(_inst("res://scenes/endgame/RiftRoguelite.tscn"), "14_rift_roguelite.png", 8)

	# 15. SettingsScreen — Contrôles, Tactile & FPS
	await _snap(_inst("res://scenes/ui/SettingsScreen.tscn"), "15_settings_controls.png", 8)

	# 16. RosterScreen — Onglet Mémoires V6.0 (Éclats Amél./Retirer + Bonus de Set)
	var roster_mem: Node = _inst("res://scenes/roster/RosterScreen.tscn")
	root.add_child(roster_mem)
	for _i in range(4):
		await process_frame
	var mtabs := roster_mem.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/RightTabs") as TabContainer
	if mtabs:
		mtabs.current_tab = 2
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("16_roster_memoires.png"))
	print("CAPTURED: 16_roster_memoires.png")
	roster_mem.queue_free()
	await process_frame

	# 17. ArchivesScreen — Onglet Relations V12.0 (2 colonnes 12/12 sans chevauchement)
	var arch_rel: Node = _inst("res://scenes/ui/ArchivesScreen.tscn")
	root.add_child(arch_rel)
	for _i in range(4):
		await process_frame
	var r_tabs := arch_rel.get_node_or_null("Margin/VBox/Tabs") as TabContainer
	if r_tabs:
		r_tabs.current_tab = 1
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("17_archives_relations.png"))
	print("CAPTURED: 17_archives_relations.png")
	arch_rel.queue_free()
	await process_frame

	# 18. RosterScreen — Onglet Constellations C0-C6 V12.0
	var roster_con: Node = _inst("res://scenes/roster/RosterScreen.tscn")
	root.add_child(roster_con)
	for _i in range(4):
		await process_frame
	var c_tabs := roster_con.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/RightTabs") as TabContainer
	if c_tabs:
		c_tabs.current_tab = 1
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("18_roster_constellations.png"))
	print("CAPTURED: 18_roster_constellations.png")
	roster_con.queue_free()
	await process_frame

	pm.init_new_game()
	var am := root.get_node_or_null("AudioManager")
	if am:
		am.call("stop_all")
	await process_frame
	await process_frame
	print("ALL_V14_SCREENSHOTS_CAPTURED")
	quit(0)
