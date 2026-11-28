extends Control
## Archives Mnésiques V3.0 Studio :
## - Codex complet des 24 personnages avec triptyque de 3 micro-expressions HD
## - Graphe Visuel des 14 Relations avec mini-avatars & surbrillance dorée interactive
## - 6 Quartiers & 10 Réactions Mnésiques.

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var chars_list: VBoxContainer = $Margin/VBox/Tabs/Personnages/Scroll/List
@onready var graph_canvas: Control = $Margin/VBox/Tabs/Relations/Split/GraphPanel/GraphCanvas
@onready var rel_detail: Label = $Margin/VBox/Tabs/Relations/Split/DetailLabel
@onready var lore_list: VBoxContainer = $Margin/VBox/Tabs/Val_dOrphee/Scroll/List

var _graph_nodes: Dictionary = {}
var _selected_char_id: String = "seraphine"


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

		var expr_box := HBoxContainer.new()
		expr_box.add_theme_constant_override("separation", 6)
		for e_idx in range(3):
			var av := TextureRect.new()
			av.custom_minimum_size = Vector2(68, 68)
			av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			var p_p: String = str(c.get("assets", {}).get("portrait_%d" % e_idx, ""))
			if ResourceLoader.exists(p_p):
				av.texture = load(p_p)
			expr_box.add_child(av)
		row.add_child(expr_box)

		var lbl := Label.new()
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		var secret_txt: String = str(c["secret"]) if (owned and aff >= 10) else "[Débloquez ce personnage et augmentez son Affinité (>=10) pour révéler son secret]"
		lbl.text = "%02d. %s — %s [%s | %s]\n« %s »\nPsychologie : %s\nSecret : %s" % [
			int(c["num"]), c["name"], c["title"], c["rarity"], c["faction_name"],
			str(c["quote"]).replace("\n", " "), c["psychology"], secret_txt
		]
		row.add_child(lbl)
		chars_list.add_child(row)
		chars_list.add_child(HSeparator.new())

	# Graphe interactif des 14 Relations en 2 colonnes face à face avec mini-avatars
	var left_col: Array[String] = []
	var right_col: Array[String] = []
	for rel in GameData.relations:
		if not (rel["a"] in left_col) and not (rel["a"] in right_col):
			left_col.append(rel["a"])
		if not (rel["b"] in right_col) and not (rel["b"] in left_col):
			right_col.append(rel["b"])
	for idx_l in range(left_col.size()):
		var cid := left_col[idx_l]
		var pos := Vector2(215.0, 28.0 + float(idx_l) * (350.0 / maxf(1.0, float(left_col.size() - 1))))
		_add_graph_node(cid, pos)
	for idx_r in range(right_col.size()):
		var cid := right_col[idx_r]
		var pos := Vector2(960.0, 28.0 + float(idx_r) * (350.0 / maxf(1.0, float(right_col.size() - 1))))
		_add_graph_node(cid, pos)

	if not left_col.is_empty():
		_select_graph_char(left_col[0])
	else:
		graph_canvas.queue_redraw()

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
	var holder := HBoxContainer.new()
	holder.position = pos - Vector2(72, 16)
	holder.custom_minimum_size = Vector2(144, 32)
	holder.add_theme_constant_override("separation", 6)

	var av := TextureRect.new()
	av.custom_minimum_size = Vector2(28, 28)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var av_p: String = str(ch.get("assets", {}).get("avatar", ""))
	if ResourceLoader.exists(av_p):
		av.texture = load(av_p)
	holder.add_child(av)

	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.text = str(ch.get("short_name", cid))
	btn.pressed.connect(func(): _select_graph_char(cid))
	holder.add_child(btn)
	graph_canvas.add_child(holder)


func _select_graph_char(cid: String) -> void:
	_selected_char_id = cid
	var ch := GameData.get_character(cid)
	var rels: Array[String] = []
	for r in GameData.relations:
		if r["a"] == cid or r["b"] == cid:
			rels.append("• %s ↔ %s : %s" % [
				GameData.get_character(r["a"]).get("short_name", r["a"]),
				GameData.get_character(r["b"]).get("short_name", r["b"]),
				r["label"]
			])
	rel_detail.text = "%s (%s)\n%s" % [ch.get("name", cid), ch.get("faction_name", ""), "\n".join(rels)]
	graph_canvas.queue_redraw()


func _draw_relations_graph() -> void:
	for r in GameData.relations:
		if _graph_nodes.has(r["a"]) and _graph_nodes.has(r["b"]):
			var connected: bool = (r["a"] == _selected_char_id or r["b"] == _selected_char_id)
			var col := Color("#FFE27A", 0.95) if connected else Color(0.55, 0.62, 0.78, 0.25)
			graph_canvas.draw_line(_graph_nodes[r["a"]], _graph_nodes[r["b"]], col, 3.2 if connected else 1.5, true)
