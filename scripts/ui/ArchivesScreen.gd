extends Control
## Archives Mnésiques V3.0 Studio :
## - Codex complet des 24 personnages avec triptyque de 3 micro-expressions HD
## - Graphe Visuel des 14 Relations avec mini-avatars & surbrillance dorée interactive
## - 6 Quartiers & 10 Réactions Mnésiques.

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var tabs: TabContainer = $Margin/VBox/Tabs
@onready var chars_list: VBoxContainer = $Margin/VBox/Tabs/Personnages/Scroll/List
@onready var graph_canvas: Control = $Margin/VBox/Tabs/Relations/Split/GraphPanel/GraphCanvas
@onready var rel_detail: Label = $Margin/VBox/Tabs/Relations/Split/DetailLabel
@onready var lore_list: VBoxContainer = $Margin/VBox/Tabs/Val_dOrphee/Scroll/List
@onready var chrono_list: VBoxContainer = $Margin/VBox/Tabs/Chronologie/Scroll/List
@onready var factions_list: VBoxContainer = $Margin/VBox/Tabs/Factions_et_Lois/Scroll/List

var _graph_nodes: Dictionary = {}
var _graph_buttons: Dictionary = {}
var _selected_char_id: String = "seraphine"


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	if tabs and tabs.get_tab_count() >= 5:
		tabs.set_tab_title(0, "Personnages")
		tabs.set_tab_title(1, "Relations")
		tabs.set_tab_title(2, "Val-d'Orphée")
		tabs.set_tab_title(3, "Chronologie")
		tabs.set_tab_title(4, "Factions & Lois")
	graph_canvas.draw.connect(_draw_relations_graph)
	refresh()


func refresh() -> void:
	for box in [chars_list, lore_list, chrono_list, factions_list]:
		for c in box.get_children():
			c.queue_free()
	for ch in graph_canvas.get_children():
		ch.queue_free()
	_graph_nodes.clear()
	_graph_buttons.clear()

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

	# Graphe interactif biparti des 14 Relations (11 gauche / 13 droite) — 100 % des liens croisent gauche <-> droite sans chevauchement
	var left_col: Array[String] = []
	var right_col: Array[String] = []
	for rel in GameData.relations:
		var ra: String = str(rel["a"])
		var rb: String = str(rel["b"])
		if ra in left_col:
			if not (rb in right_col) and not (rb in left_col):
				right_col.append(rb)
		elif ra in right_col:
			if not (rb in left_col) and not (rb in right_col):
				left_col.append(rb)
		elif rb in left_col:
			right_col.append(ra)
		elif rb in right_col:
			left_col.append(ra)
		else:
			left_col.append(ra)
			right_col.append(rb)
	for idx_l in range(left_col.size()):
		var cid: String = left_col[idx_l]
		var pos := Vector2(110.0, 18.0 + float(idx_l) * (360.0 / maxf(1.0, float(left_col.size() - 1))))
		_add_graph_node(cid, pos)
	for idx_r in range(right_col.size()):
		var cid: String = right_col[idx_r]
		var pos := Vector2(1040.0, 18.0 + float(idx_r) * (360.0 / maxf(1.0, float(right_col.size() - 1))))
		_add_graph_node(cid, pos)

	if not left_col.is_empty():
		_select_graph_char(left_col[0])
	else:
		graph_canvas.queue_redraw()

	var world_intro := _make_lore_block(
		"VAL-D'ORPHÉE & L'HEURE BLANCHE (03h59 — 63 MINUTES)",
		"« À trois heures cinquante-neuf, la pluie hésite entre tomber et se souvenir. C'est dans cet interstice que les vivants marchandent ce qu'ils ont aimé, et que les morts viennent réclamer leur monnaie. »\n" +
		"Métropole portuaire de deux millions d'habitants (les Diurnes). Chaque nuit à 03h59, le temps ordinaire se fige pour tous sauf les Éveillés pendant soixante-trois minutes invisibles :\n" +
		"• Nuages figés en volutes de porcelaine & gouttes de pluie suspendues en perles de cristal.\n" +
		"• Tramways désaffectés de la ligne 13 circulant sans courant, tirés par la mémoire de la ville.\n" +
		"• Rémanences : ombres détachées des passants ou échos émotionnels cristallisés des disparus."
	)
	lore_list.add_child(world_intro)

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

	var discovered_rx: Array = ProgressionManager.state.get("stats", {}).get("reactions_discovered", [])
	var found_rx_cnt: int = 0
	for k in GameData.reactions.keys():
		var rx_chk: Dictionary = GameData.reactions[k]
		if (k in discovered_rx) or (str(rx_chk.get("name", "")) in discovered_rx):
			found_rx_cnt += 1
	var rx_title := Label.new()
	rx_title.text = "\n=== LES 10 RÉACTIONS MNÉSIQUES (%d/10 découvertes en combat) ===" % found_rx_cnt
	rx_title.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	lore_list.add_child(rx_title)
	for k in GameData.reactions.keys():
		var rx: Dictionary = GameData.reactions[k]
		var found: bool = (k in discovered_rx) or (str(rx.get("name", "")) in discovered_rx)
		var d_parts: PackedStringArray = str(k).split("+")
		var pretty_parts: Array[String] = []
		for dp in d_parts:
			var d_full: String = str(GameData.disciplines.get(dp, {}).get("name", dp))
			pretty_parts.append(d_full.split("(")[0].strip_edges())
		var pair_fr: String = " + ".join(pretty_parts)
		var rl := Label.new()
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD
		rl.text = "%s %s (%s) : %s" % [("[✓]" if found else "[ ]"), rx["name"], pair_fr, rx["desc"]]
		rl.add_theme_color_override("font_color", Color(0.78, 0.96, 0.82) if found else Color(0.75, 0.78, 0.86))
		lore_list.add_child(rl)

	_populate_chronologie_tab()
	_populate_factions_and_laws_tab()


func _add_graph_node(cid: String, pos: Vector2) -> void:
	_graph_nodes[cid] = pos
	var ch := GameData.get_character(cid)
	var holder := HBoxContainer.new()
	holder.position = pos - Vector2(80, 14)
	holder.custom_minimum_size = Vector2(160, 28)
	holder.add_theme_constant_override("separation", 5)

	var av := TextureRect.new()
	av.custom_minimum_size = Vector2(24, 24)
	av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var av_p: String = str(ch.get("assets", {}).get("avatar", ""))
	if ResourceLoader.exists(av_p):
		av.texture = load(av_p)
	holder.add_child(av)

	var btn := Button.new()
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 13)
	btn.text = str(ch.get("short_name", cid))
	btn.pressed.connect(func(): _select_graph_char(cid))
	holder.add_child(btn)
	_graph_buttons[cid] = btn
	graph_canvas.add_child(holder)


func _select_graph_char(cid: String) -> void:
	_selected_char_id = cid
	var ch := GameData.get_character(cid)
	var linked: Array[String] = []
	var rels: Array[String] = []
	for r in GameData.relations:
		if r["a"] == cid or r["b"] == cid:
			linked.append(str(r["b"]) if r["a"] == cid else str(r["a"]))
			rels.append("• %s ↔ %s : %s" % [
				GameData.get_character(r["a"]).get("short_name", r["a"]),
				GameData.get_character(r["b"]).get("short_name", r["b"]),
				r["label"]
			])
	for bid in _graph_buttons.keys():
		var b := _graph_buttons[bid] as Button
		if is_instance_valid(b):
			if bid == cid:
				b.modulate = Color("#FFE27A")
			elif bid in linked:
				b.modulate = Color("#8FD0FF")
			else:
				b.modulate = Color(0.68, 0.72, 0.80)
	rel_detail.text = "%s (%s)\n%s" % [ch.get("name", cid), ch.get("faction_name", ""), "\n".join(rels)]
	graph_canvas.queue_redraw()


func _draw_relations_graph() -> void:
	for r in GameData.relations:
		if _graph_nodes.has(r["a"]) and _graph_nodes.has(r["b"]):
			var pa: Vector2 = _graph_nodes[r["a"]]
			var pb: Vector2 = _graph_nodes[r["b"]]
			var ea := Vector2(pa.x + (82.0 if pa.x < 500.0 else -82.0), pa.y)
			var eb := Vector2(pb.x + (82.0 if pb.x < 500.0 else -82.0), pb.y)
			var connected: bool = (r["a"] == _selected_char_id or r["b"] == _selected_char_id)
			var col := Color("#FFE27A", 0.95) if connected else Color(0.55, 0.62, 0.78, 0.25)
			graph_canvas.draw_line(ea, eb, col, 3.0 if connected else 1.4, true)


func _make_lore_block(title: String, body: String, accent: Color = Color(0.95, 0.82, 0.45)) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 17)
	t.add_theme_color_override("font_color", accent)
	box.add_child(t)
	var b := Label.new()
	b.autowrap_mode = TextServer.AUTOWRAP_WORD
	b.text = body
	box.add_child(b)
	box.add_child(HSeparator.new())
	return box


func _populate_chronologie_tab() -> void:
	chrono_list.add_child(_make_lore_block(
		"CHRONOLOGIE HISTORIQUE DE VAL-D'ORPHÉE (1924 – 2026)",
		"« Nous croyions protéger le monde en enfermant nos morts dans des livres. Nous n'avions fait que reculer l'heure où ils frapperaient à la porte. »\n— Journal privé de Maître Cassien Vane (page arrachée)"
	))
	var dates: Array = [
		["1924 — Le Grand Incendie du Quai 13 & La Première Heure Blanche", "Lors de l'inauguration du tramway souterrain, une explosion inexpliquée fait 312 victimes sur le Quai 13. À 03h59, la ville vit sa première Heure Blanche. Les rescapés fondent l'Ordre des Archivistes pour recueillir les âmes errantes."],
		["1952 — La Fondation du Conclave des Horlogers", "Des physiciens dissidents quittent l'Ordre, refusant le dogme de l'oubli pieux, et érigent l'Observatoire du Méridien Zéro à Basse-Horloge pour mesurer scientifiquement la faille temporelle."],
		["1978 — La Rupture de Pont-Brisé", "Une expérience secrète impliquant la Cour de l'Éclipse et un prototype d'horloge mnésique provoque l'effondrement nocturne du grand viaduc : naissance du marché noir d'éclats de mémoire."],
		["2011 — La Nuit de Porcelaine", "Un incendie criminel ravage l'orphelinat de Saint-Germain-des-Brumes. Des figures liées à la Cour rachètent les souvenirs traumatiques des survivants (Kaelen Moreau, Soren & Maelis Lind, Céleste Vasseur)."],
		["2019 — L'Accident du Conservatoire & Le Pacte d'Alba", "Eliott Kestrel perd ses deux avant-bras en protégeant Séraphine d'une Dissonance ; Alaric Lindholm perd la vue en stabilisant l'âme artificielle d'Automaton-09 « Alba »."],
		["2022 — L'Effacement d'Iris Valmont & La Désertion de Kaelen", "Lors d'une purge secrète du Quai 13, Iris Valmont (14 ans) est scellée pour contenir une faille et la mémoire de Séraphine est altérée. Kaelen Moreau refuse d'abattre des civils contaminés et déserte avec l'aide de Lyra Takahashi."],
		["2026 (Présent) — La 63e Minute", "Depuis le solstice d'hiver, l'Heure Blanche a gagné trois minutes supplémentaires. La drogue Poussière d'Or circule dans le Quartier d'Ivoire, Orphée-Zéro sort de son silence, et une rumeur court : Iris Valmont hante la ligne 13."]
	]
	for item in dates:
		chrono_list.add_child(_make_lore_block(item[0], item[1], Color(0.65, 0.88, 1.0)))

	chrono_list.add_child(_make_lore_block(
		"LES QUATRE ACTES NARRATIFS & DILEMMES CENTRAUX",
		"• Acte I — La 63e Minute : Éveil des failles, découverte d'un fragment de boîte à musique et rencontre avec Kaelen et Orphée-Zéro.\n" +
		"• Acte II — Le Bal de Porcelaine : Grand Gala au Pavillon Valserose, enchères de la Cour et trahisons autour du projet d'horloge d'Hadrien Rostand.\n" +
		"• Acte III — La Fracture des Archivistes : Descente au Septième Niveau interdit, révélation sur 2022 et schisme au sein de l'Ordre.\n" +
		"• Acte IV — L'Éclipse de Verre : L'Heure Blanche dépasse 120 minutes ; ultime trajet du Tramway Fantôme jusqu'au Quai 13 et choix entre refermer la faille ou retenir Iris.\n\n" +
		"Thèmes : Le droit à l'oubli contre le devoir de mémoire • La valeur marchande de l'âme • Ce qui fait une personne.",
		Color(0.95, 0.82, 0.45)
	))


func _populate_factions_and_laws_tab() -> void:
	factions_list.add_child(_make_lore_block(
		"LES CINQ FACTIONS DE VAL-D'ORPHÉE",
		"« À Val-d'Orphée, personne n'est vraiment innocent. Les Archivistes volent tes cauchemars par pitié, la Cour achète tes joies par raffinement, les Horlogers démontent ton temps par curiosité, et nous… nous brûlons nos propres noms pour les empêcher de tout détruire. » — Lyra Takahashi"
	))
	var fac_lore: Array = [
		["I. L'Ordre des Archivistes du Silence", "Idéologie : « Tout souvenir errant est une plaie ouverte. Seul le Silence protège les vivants. »\nForces : Tissage d'Argent, réserves de la Grande Verrière.\nOmbre : Censure politique et effacement de témoins gênants.\nMembres : Séraphine Valmont, Cassien Vane, Eliott Kestrel, Isolde de Keren, Noémi Soler."],
		["II. Les Éphémères (Résistance de l'Aube)", "Idéologie : « Nos mémoires ne sont ni vos marchandises, ni vos secrets d'État. »\nForces : Réseau populaire à Pont-Brisé, combat asymétrique, soins d'urgence.\nOmbre : Fraction radicale prête à frapper des innocents pour survivre.\nMembres : Kaelen Moreau, Lyra Takahashi, Darius Vance, Soren Lind, Maelis Lind."],
		["III. La Cour de l'Éclipse", "Idéologie : « Le temps tue tout ; nous vendons l'éternité d'un instant. »\nForces : Fortune colossale, contrôle de la police diurne, mercenaires.\nOmbre : Mépris des Diurnes réduits à des réservoirs émotionnels.\nMembres : Aurélia de Montclair, Julien Delacroix, Viktorien Orlov, Céleste Vasseur, Père Malachie Vernet."],
		["IV. Le Conclave des Horlogers", "Idéologie : « Le mystère n'est qu'une mécanique que nous n'avons pas encore mesurée. »\nForces : Laiton, verre mnésique, automates et manipulation temporelle.\nOmbre : Expérimentation sans scrupule sur des âmes humaines et automates.\nMembres : Alaric Lindholm, Éléonore « Néo » Chen, Alba, Hadrien Rostand, Yuna Mori."],
		["V. Les Égarés & Rémanences Éveillées", "Nature : Êtres nés de l'Heure Blanche ou gardiens de la frontière entre vivants et morts.\nMembres : Orphée-Zéro, Iris Valmont, Dante Ferraro, Véronica Kovács."]
	]
	for f in fac_lore:
		factions_list.add_child(_make_lore_block(f[0], f[1], Color(0.75, 0.88, 1.0)))

	factions_list.add_child(_make_lore_block(
		"LES TROIS CARBURANTS MNÉSIQUES & LEURS COÛTS TRAGIQUES",
		"1. Combustion Propre (Sacrifice Intime) : Brûle un souvenir personnel. Puissance pure, mais effacement définitif du souvenir (Effacement Blanc : cheveux blanchissants, articulations en porcelaine).\n" +
		"2. Éclats de Rémanence (Emprunt aux Morts) : Canalise des flacons récoltés dans l'Heure Blanche. Préserve sa mémoire, au prix d'une Contamination Émotionnelle (phobies et chagrins d'autrui).\n" +
		"3. Extraction sur Vivant (Tabou de la Cour) : Arrache un souvenir à un Diurne ou Éveillé. Carburant pur et lucratif, causant amnésies mutilantes et Dissonance d'Âme chez l'extracteur.",
		Color(1.0, 0.72, 0.45)
	))

	var disc_lines: Array[String] = []
	for k in GameData.disciplines.keys():
		var d: Dictionary = GameData.disciplines[k]
		disc_lines.append("• %s — %s" % [d.get("name", k), d.get("desc", "")])
	factions_list.add_child(_make_lore_block(
		"LES CINQ DISCIPLINES DE RÉSONANCE",
		"\n".join(disc_lines),
		Color(0.82, 0.76, 1.0)
	))

	factions_list.add_child(_make_lore_block(
		"RELIQUES, LOIS ABSOLUES & PHÉNOMÈNES DE L'HEURE BLANCHE",
		"• Reliques Signatures : Reliques de Lignée (Archet-Lame, Sceptre-Sablier), Reliques de Deuil (Faux-Pendule, Boîte à Musique d'Iris) et Reliques Synthétiques (Compas-Épée, corps d'Alba).\n" +
		"• Trois Règles Absolues : (1) Aucune résurrection véritable d'un Diurne biologique ; (2) Principe de Contrecoup (perte sensorielle après surcharge) ; (3) Loi du Diurne (un Diurne brutalement exposé à la Résonance voit son esprit brisé).\n" +
		"• Névrose Blanche & Statut de Verre : Plus l'Heure Blanche s'étire (63 -> 120 minutes), plus les Diurnes souffrent d'amnésies et les Éveillés risquent le Statut de Verre — avant le cataclysme de l'Éclipse de Verre.",
		Color(0.95, 0.82, 0.45)
	))
