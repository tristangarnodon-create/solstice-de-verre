extends SceneTree
## Capture de vrais screenshots GUI des 8 écrans principaux pour inspection visuelle.

const OUT_DIR := "C:/Users/trist/.gemini/antigravity/brain/53e9e594-4265-4325-8102-6afda7c815ea/scratch/screens"

func _init() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _snap(node: Node, filename: String) -> void:
	root.add_child(node)
	for _i in range(5):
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
	await _snap(_inst("res://scenes/boot/TitleScreen.tscn"), "01_title.png")
	# 2. LivingHub
	await _snap(_inst("res://scenes/hub/LivingHub.tscn"), "02_hub.png")
	# 3. DistrictMap
	await _snap(_inst("res://scenes/world/DistrictMap.tscn"), "03_district.png")
	# 4. CombatArena (avec Boss Éclipse de Verre!)
	var arena: Node = _inst("res://scenes/combat/CombatArena.tscn")
	arena.set("config", {"district": "quai_13", "type": "boss", "boss_id": "eclipse_de_verre", "diurnes": 2})
	await _snap(arena, "04_combat_boss.png")
	# 5. DialogueOverlay (2 locuteurs)
	var dlg: Node = _inst("res://scenes/story/DialogueOverlay.tscn")
	root.add_child(dlg)
	dlg.call("start_dialogue", root.get_node("GameData").call("get_chapter", "act1_ch1")["dialogue"])
	for _i in range(12):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("05_dialogue.png"))
	print("CAPTURED: 05_dialogue.png")
	dlg.queue_free()
	await process_frame
	# 6. GachaScreen
	await _snap(_inst("res://scenes/gacha/GachaScreen.tscn"), "06_gacha.png")
	# 7. RosterScreen
	await _snap(_inst("res://scenes/roster/RosterScreen.tscn"), "07_roster.png")
	# 8. ArchivesScreen (onglet Relations)
	var arch: Node = _inst("res://scenes/ui/ArchivesScreen.tscn")
	root.add_child(arch)
	for _i in range(4):
		await process_frame
	var tabs := arch.get_node_or_null("Margin/VBox/Tabs") as TabContainer
	if tabs:
		tabs.current_tab = 1
	for _i in range(3):
		await process_frame
	root.get_texture().get_image().save_png(OUT_DIR.path_join("08_archives.png"))
	print("CAPTURED: 08_archives.png")
	arch.queue_free()

	pm.init_new_game()
	print("ALL_SCREENSHOTS_CAPTURED")
	quit(0)
