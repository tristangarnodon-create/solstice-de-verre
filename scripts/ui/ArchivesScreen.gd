extends Control
## Archives Mnésiques V2.0 :
## - Codex complet des 24 personnages (avec triptyque de micro-expressions HD)
## - Graphe Visuel des 14 Relations secrètes
## - 6 Quartiers & 10 Réactions Mnésiques.

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var chars_list: VBoxContainer = $Margin/VBox/Tabs/Personnages/Scroll/List
@onready var graph_canvas: Control = $Margin/VBox/Tabs/Relations/Split/GraphPanel/GraphCanvas
@onready var rel_detail: Label = $Margin/VBox/Tabs/Relations/Split/DetailLabel
@onready var lore_list: VBoxContainer = $Margin/VBox/Tabs/Val_dOrphee/Scroll/List

var _graph_nodes: Dictionary = {}
var _selected_rel_idx: int = 0


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	graph_canvas.draw.connect(_draw_relations_graph)
	refresh()


func refresh() -> void:
	for box in [chars_list, lore_list]:
		for c in box.get_children():
			c.queue_free()
	for ch in graph_canvas.get_children():
		ch.queue_free()
	_graph_nodes.clear()

	for c in GameData.characters:
		var owned := ProgressionManager.is_char_owned(c["id"])
		var aff := int(ProgressionManager.state.get("affinity_points", {}).get(c["id"], 0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(72, 72)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var av_p: String = c.get("assets", {}).get("avatar", "")
		if ResourceLoader.exists(av_p):
			av.texture = load(av_p)
		row.add_child(av)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		var secret_txt: String = c["secret"] if (owned and aff >= 10) else "[Débloquez ce personnage et augmentez son Affinité (>=10) pour révéler son secret]"
		lbl.text = "%02d. %s — %s [%s | %s]\n« %s »\nPsychologie : %s\nSecret : %s" % [
			int(c["num"]), c["name"], c["title"], c["rarity"], c["faction_name"],
			c["quote"].replace("\n", " "), c["psychology"], secret_txt
		]
		row.add_child(lbl)
		chars_list.add_child(row)
		chars_list.add_child(HSeparator.new())

	# Graphe interactif des 14 Relations : 2 colonnes face à face pour voir toutes les liaisons clairement
	var left_col: Array[String] = []
	var right_col: Array[String] = []
	for rel in GameData.relations:
		if not (rel["a"] in left_col) and not (rel["a"] in right_col):
			left_col.append(rel["a"])
		if not (rel["b"] in right_col) and not (rel["b"] in left_col):
			right_col.append(rel["b"])
	for idx_l in range(left_col.size()):
		var cid := left_col[idx_l]
		var pos := Vector2(210.0, 28.0 + float(idx_l) * (360.0 / maxf(1.0, float(left_col.size() - 1))))
		_add_graph_node(cid, pos)
	for idx_r in range(right_col.size()):
		var cid := right_col[idx_r]
		var pos := Vector2(960.0, 28.0 + float(idx_r) * (360.0 / maxf(1.0, float(right_col.size() - 1))))
		_add_graph_node(cid, pos)
	graph_canvas.queue_redraw()
	if not GameData.relations.is_empty():
		var r0: Dictionary = GameData.relations[0]
		rel_detail.text = "Cliquez sur un personnage du graphe pour voir ses liens.\nExemple : %s ↔ %s : %s" % [r0["a"], r0["b"], r0["label"]]

	var collected: Array = ProgressionManager.state.get("collected_secrets", [])
	for d in GameData.districts:
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		var found_cnt := 0
		for s in d.get("secrets", []):
			if s in collected:
				found_cnt += 1
		lbl.text = "◆ %s (%s) — Secrets trouvés : %d/%d\n  %s\n" % [
			d["name"], d["key_place"], found_cnt, d.get("secrets", []).size(), d["desc"]
		]
		lore_list.add_child(lbl)

	var rx_title := Label.new()
	rx_title.text = "\n=== LES 10 RÉACTIONS MNÉSIQUES ==="
	lore_list.add_child(rx_title)
	for k in GameData.reactions.keys():
		var rx: Dictionary = GameData.reactions[k]
		var rl := Label.new()
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD
		rl.text = "• %s (%s) : %s" % [rx["name"], k, rx["desc"]]
		lore_list.add_child(rl)


func _add_graph_node(cid: String, pos: Vector2) -> void:
	_graph_nodes[cid] = pos
	var ch := GameData.get_character(cid)
	var btn := Button.new()
	btn.text = ch.get("short_name", cid)
	btn.position = pos - Vector2(54, 15)
	btn.custom_minimum_size = Vector2(108, 30)
	btn.pressed.connect(func():
		var rels: Array[String] = []
		for r in GameData.relations:
			if r["a"] == cid or r["b"] == cid:
				rels.append("• %s ↔ %s : %s" % [
					GameData.get_character(r["a"]).get("short_name", r["a"]),
					GameData.get_character(r["b"]).get("short_name", r["b"]),
					r["label"]
				])
		rel_detail.text = "%s (%s)\n%s" % [ch.get("name", cid), ch.get("faction_name", ""), "\n".join(rels)]
	)
	graph_canvas.add_child(btn)


func _draw_relations_graph() -> void:
	for r in GameData.relations:
		if _graph_nodes.has(r["a"]) and _graph_nodes.has(r["b"]):
			graph_canvas.draw_line(_graph_nodes[r["a"]], _graph_nodes[r["b"]], Color(0.79, 0.68, 0.45, 0.55), 2.0)
