extends SceneTree
## Capture de 10 vrais screenshots GPU pour l'audit visuel complet V3.0.

const OUT_DIR := "C:/Users/trist/.gemini/antigravity/brain/53e9e594-4265-4325-8102-6afda7c815ea/scratch/screens_v3"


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

	# 1. TitleScreen
	await _snap(_inst("res://scenes/boot/TitleScreen.tscn"), "01_title.png", 8)

	# 2. LivingHub
	await _snap(_inst("res://scenes/hub/LivingHub.tscn"), "02_hub.png", 8)

	# 3. DistrictMap
	await _snap(_inst("res://scenes/world/DistrictMap.tscn"), "03_district.png", 8)

	# 4. CombatArena (Boss Éclipse de Verre sur Quai 13 + TeamBar + BossPosture + ActionBar)
	var arena: Node = _inst("res://scenes/combat/CombatArena.tscn")
	arena.set("config", {"district": "quai_13", "type": "boss", "boss_id": "eclipse_de_verre", "diurnes": 2, "chapter_id": "act1_ch1"})
	await _snap(arena, "04_combat_boss.png", 8)

	# 5. DialogueOverlay avec décor pixel art Grande Verrière + 2 portraits
	var dlg: Node = _inst("res://scenes/story/DialogueOverlay.tscn")
	root.add_child(dlg)
	var ch1: Dictionary = root.get_node("GameData").call("get_chapter", "act1_ch1")
	dlg.call("start_dialogue", ch1["dialogue"], {"district": "grande_verriere", "white_hour": true})
	for _i in range(14):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("05_dialogue_scene.png"))
	print("CAPTURED: 05_dialogue_scene.png")

	# 6. DialogueOverlay — Mini-jeu Horlogerie dessiné (_draw)
	dlg.call("_launch_minigame", "calibrage_horloge", "Synchronisez l'aiguille sur 03h59", Callable())
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("06_dialogue_minigame.png"))
	print("CAPTURED: 06_dialogue_minigame.png")
	dlg.queue_free()
	await process_frame

	# 7. GachaScreen — Bannière & fond céleste
	var gacha: Node = _inst("res://scenes/gacha/GachaScreen.tscn")
	await _snap(gacha, "07_gacha_banner.png", 8)

	# 8. GachaScreen — Révélation individuelle plein écran HD
	var gacha_rev: Node = _inst("res://scenes/gacha/GachaScreen.tscn")
	root.add_child(gacha_rev)
	for _i in range(4):
		await process_frame
	gacha_rev.call("present_results", [{"char_id": "orphee", "rarity": "UR", "is_new": true, "constellation": 0, "bonus_shards": 5}])
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("08_gacha_reveal.png"))
	print("CAPTURED: 08_gacha_reveal.png")
	gacha_rev.queue_free()
	await process_frame

	# 9. RosterScreen — Cartes 60x60 & Onglet Carte Stellaire Constellations
	var roster: Node = _inst("res://scenes/roster/RosterScreen.tscn")
	root.add_child(roster)
	for _i in range(4):
		await process_frame
	var rtabs := roster.get_node_or_null("Margin/VBox/Body/DetailPanel/HBox/RightTabs") as TabContainer
	if rtabs:
		rtabs.current_tab = 1
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("09_roster_constellations.png"))
	print("CAPTURED: 09_roster_constellations.png")
	roster.queue_free()
	await process_frame

	# 10. ArchivesScreen — Graphe Relations avec mini-avatars & liens dorés
	var arch: Node = _inst("res://scenes/ui/ArchivesScreen.tscn")
	root.add_child(arch)
	for _i in range(4):
		await process_frame
	var atabs := arch.get_node_or_null("Margin/VBox/Tabs") as TabContainer
	if atabs:
		atabs.current_tab = 1
	for _i in range(6):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("10_archives_relations.png"))
	print("CAPTURED: 10_archives_relations.png")
	arch.queue_free()

	pm.init_new_game()
	print("ALL_V3_SCREENSHOTS_CAPTURED")
	quit(0)
