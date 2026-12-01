extends Control
## Écran Roster & Optimisation V3.0 Studio :
## - Grille par Cartes Personnages encadrées avec Avatar 60x60 net (fini les icônes 12px écrasées!)
## - Panneau droit à 3 onglets : Profil & Chibi 64x64 animé / Carte Stellaire Constellations C0->C6 / Roue des 4 Éclats de Mémoire.

signal back_to_hub

const ROLE_FR := {
	"Duelist": "Duelliste",
	"Striker": "Assaillant",
	"Vanguard": "Avant-Garde",
	"Controller": "Stratège",
	"Support": "Soutien",
}
const RANGE_FR := {
	"melee": "Mêlée",
	"mid": "Mi-distance",
	"ranged": "Distance",
}

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var team_lbl: Label = $Margin/VBox/Header/TeamLbl
@onready var filter_opt: OptionButton = $Margin/VBox/Header/FilterOption
@onready var char_grid: GridContainer = $Margin/VBox/Body/LeftScroll/CharGrid
@onready var hd_preview: TextureRect = $Margin/VBox/Body/DetailPanel/HBox/ArtCol/HDArt
@onready var chibi_sprite: Sprite2D = $Margin/VBox/Body/DetailPanel/HBox/ArtCol/ChibiBox/ChibiSprite
@onready var btn_anim: Button = $Margin/VBox/Body/DetailPanel/HBox/ArtCol/BtnAnim
@onready var right_tabs: TabContainer = $Margin/VBox/Body/DetailPanel/HBox/RightTabs
@onready var detail_lbl: RichTextLabel = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/InfoText
@onready var btn_team: Button = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/Actions/TeamRow/BtnTeam
@onready var btn_leader: Button = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/Actions/TeamRow/BtnLeader
@onready var btn_lvl: Button = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/Actions/UpgradeRow/BtnLvl
@onready var btn_awk: Button = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/Actions/UpgradeRow/BtnAwaken
@onready var btn_relic: Button = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Profil/Actions/UpgradeRow/BtnRelic
@onready var const_map: Control = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Constellations/ConstellationMap
@onready var const_desc: Label = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Constellations/ConstDesc
@onready var slots_grid: GridContainer = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Memoires/SlotsGrid
@onready var set_bonus_lbl: Label = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Memoires/SetBonusLbl
@onready var mem_option: OptionButton = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Memoires/MemBox/MemOption
@onready var btn_equip_mem: Button = $Margin/VBox/Body/DetailPanel/HBox/RightTabs/Memoires/MemBox/BtnEquipMem

var selected_id: String = "seraphine"
var faction_filter: String = "all"
var _anim_row: int = 0
var _anim_t: float = 0.0
var _selected_c_node: int = 1
var _const_pts: Array[Vector2] = [
	Vector2(0.14, 0.72), Vector2(0.28, 0.36), Vector2(0.47, 0.64),
	Vector2(0.62, 0.28), Vector2(0.76, 0.58), Vector2(0.88, 0.24),
]

const RARITY_COLORS := {
	"UR": Color("#FFD966"),
	"SSR": Color("#FFA94D"),
	"SR": Color("#C299FF"),
	"R": Color("#6E94C8"),
}


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	if right_tabs and right_tabs.get_tab_count() >= 3:
		right_tabs.set_tab_title(0, "Profil")
		right_tabs.set_tab_title(1, "Constellations")
		right_tabs.set_tab_title(2, "Mémoires")
	const_map.draw.connect(_draw_constellation_map)
	const_map.resized.connect(func():
		var ch := GameData.get_character(selected_id)
		if not ch.is_empty():
			var c_lvl := int(ProgressionManager.get_char_progress(selected_id).get("constellation", 0))
			_rebuild_constellation_nodes(ch, c_lvl)
	)
	right_tabs.tab_changed.connect(func(_idx):
		var ch := GameData.get_character(selected_id)
		if not ch.is_empty():
			var c_lvl := int(ProgressionManager.get_char_progress(selected_id).get("constellation", 0))
			_rebuild_constellation_nodes.call_deferred(ch, c_lvl)
	)
	filter_opt.clear()
	filter_opt.add_item("Toutes Factions (24)")
	filter_opt.set_item_metadata(0, "all")
	var fkeys := ["archivistes", "ephemeres", "cour", "horlogers", "egares"]
	for i in range(fkeys.size()):
		var fk: String = fkeys[i]
		filter_opt.add_item(str(GameData.factions.get(fk, {}).get("name", fk)))
		filter_opt.set_item_metadata(i + 1, fk)
	filter_opt.item_selected.connect(func(idx):
		faction_filter = str(filter_opt.get_item_metadata(idx))
		refresh()
	)
	btn_anim.pressed.connect(func():
		var rows := [0, 3, 4, 5]
		_anim_row = rows[(rows.find(_anim_row) + 1) % rows.size()]
		var names := {0: "Repos", 3: "Attaque", 4: "Compétence", 5: "Ultime"}
		btn_anim.text = "Anim Chibi : %s" % names[_anim_row]
	)

	btn_team.pressed.connect(func(): ProgressionManager.toggle_team_member(selected_id); refresh())
	btn_leader.pressed.connect(func():
		if ProgressionManager.set_team_leader(selected_id):
			AudioManager.play_sfx("ui_confirm")
		refresh()
	)
	btn_lvl.add_theme_font_size_override("font_size", 12)
	btn_awk.add_theme_font_size_override("font_size", 12)
	btn_relic.add_theme_font_size_override("font_size", 12)
	btn_team.add_theme_font_size_override("font_size", 12)
	btn_leader.add_theme_font_size_override("font_size", 12)
	btn_lvl.pressed.connect(func():
		if ProgressionManager.level_up_character(selected_id): AudioManager.play_sfx("ui_confirm")
		refresh()
	)
	btn_awk.pressed.connect(func():
		if ProgressionManager.awaken_character(selected_id): AudioManager.play_sfx("reaction_trigger")
		refresh()
	)
	btn_relic.pressed.connect(func():
		if ProgressionManager.upgrade_relic(selected_id): AudioManager.play_sfx("ui_confirm")
		refresh()
	)
	btn_equip_mem.pressed.connect(func():
		if mem_option.selected >= 0:
			ProgressionManager.equip_memory(selected_id, str(mem_option.get_item_metadata(mem_option.selected)))
			AudioManager.play_sfx("ui_click")
			refresh()
	)
	mem_option.clip_text = true
	mem_option.fit_to_longest_item = false
	mem_option.custom_minimum_size = Vector2(180, 0)
	team_lbl.clip_text = true
	team_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	refresh()


func _process(delta: float) -> void:
	_anim_t += delta
	if chibi_sprite and chibi_sprite.texture:
		chibi_sprite.frame = _anim_row * 6 + (int(_anim_t * 7.0) % 6)


func refresh() -> void:
	var team: Array = ProgressionManager.state.get("active_team", [])
	var names: Array[String] = []
	for tid in team:
		names.append(str(GameData.get_character(str(tid)).get("short_name", str(tid))))
	team_lbl.text = "Équipe (%d/4) : %s  |  Encre: %d  |  Éclats: %d" % [
		team.size(), ", ".join(names),
		int(ProgressionManager.state.get("mnemonic_ink", 0)),
		int(ProgressionManager.state.get("silver_shards", 0)),
	]

	for c in char_grid.get_children():
		c.queue_free()

	for ch in GameData.characters:
		if faction_filter != "all" and ch.get("faction", "") != faction_filter:
			continue
		var cid: String = str(ch["id"])
		var owned := ProgressionManager.is_char_owned(cid)
		var rar: String = str(ch["rarity"])
		var rcol: Color = RARITY_COLORS.get(rar, Color("#6E94C8"))

		var card := PanelContainer.new()
		card.custom_minimum_size = Vector2(150, 102)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.11, 0.19, 0.96) if cid == selected_id else Color(0.06, 0.08, 0.14, 0.90)
		sb.border_color = Color.WHITE if cid == selected_id else rcol
		sb.border_width_left = 2; sb.border_width_top = 2; sb.border_width_right = 2; sb.border_width_bottom = 2
		sb.corner_radius_top_left = 6; sb.corner_radius_top_right = 6
		sb.corner_radius_bottom_left = 6; sb.corner_radius_bottom_right = 6
		sb.content_margin_left = 6; sb.content_margin_top = 5; sb.content_margin_right = 6; sb.content_margin_bottom = 5
		card.add_theme_stylebox_override("panel", sb)
		card.modulate = Color.WHITE if owned else Color(0.55, 0.58, 0.68, 0.85)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 6)
		vb.add_child(top_row)

		var av := TextureRect.new()
		av.custom_minimum_size = Vector2(60, 60)
		av.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		av.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var av_p: String = str(ch.get("assets", {}).get("avatar", ""))
		if ResourceLoader.exists(av_p):
			av.texture = load(av_p)
		top_row.add_child(av)

		var meta := VBoxContainer.new()
		meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_row.add_child(meta)
		var rl := Label.new()
		var prefix := "♛ " if (not team.is_empty() and str(team[0]) == cid) else ("★ " if (cid in team) else "")
		rl.text = "%s%s" % [prefix, rar]
		rl.modulate = rcol
		rl.add_theme_font_size_override("font_size", 12)
		meta.add_child(rl)

		var prog := ProgressionManager.get_char_progress(cid)
		var sl := Label.new()
		sl.text = ("Nv.%d\nC%d" % [int(prog.get("level", 1)), int(prog.get("constellation", 0))]) if owned else "Verrou"
		sl.add_theme_font_size_override("font_size", 11)
		meta.add_child(sl)

		var nl := Label.new()
		nl.text = str(ch.get("short_name", cid))
		nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		nl.add_theme_font_size_override("font_size", 12)
		vb.add_child(nl)

		var click_btn := Button.new()
		click_btn.flat = true
		click_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
		click_btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			selected_id = cid
			refresh()
		)
		card.add_child(click_btn)
		char_grid.add_child(card)
	_refresh_detail()


func _refresh_detail() -> void:
	var ch := GameData.get_character(selected_id)
	if ch.is_empty():
		return
	var hd_p: String = str(ch.get("assets", {}).get("hd", ""))
	if ResourceLoader.exists(hd_p):
		hd_preview.texture = load(hd_p)
	var sh_p: String = str(ch.get("assets", {}).get("spritesheet", ""))
	if ResourceLoader.exists(sh_p):
		chibi_sprite.texture = load(sh_p)
		chibi_sprite.hframes = 6
		chibi_sprite.vframes = 7

	var owned := ProgressionManager.is_char_owned(selected_id)
	var prog := ProgressionManager.get_char_progress(selected_id)
	var eff := ProgressionManager.get_effective_stats(selected_id)
	var kit: Dictionary = ch.get("kit", {})
	var disc_name: String = str(GameData.disciplines.get(ch["discipline"], {}).get("name", ch["discipline"]))
	var relic: Dictionary = GameData.relics_by_owner.get(selected_id, {})

	var lvl := int(prog.get("level", 1))
	var awk := int(prog.get("awakening", 0))
	var rl := int(prog.get("relic_level", 1))
	var rel_ref := int(prog.get("relic_refine", int(eff.get("relic_refine", 0))))
	var rel_pct := int(roundf(float(eff.get("relic_sig_bonus", 0.15 + 0.03 * float(rel_ref))) * 100.0))
	var c_lvl := int(prog.get("constellation", 0))

	var role_fr: String = str(ROLE_FR.get(str(ch["role"]), ch["role"]))
	var range_fr: String = str(RANGE_FR.get(str(ch["range"]), ch["range"]))
	detail_lbl.text = "[b]%s[/b] — %s (%s | %s)\nDiscipline : %s | Rôle : %s (%s)\n\n" % [
		ch["name"], ch["title"], ch["rarity"], ch["faction_name"], disc_name, role_fr, range_fr
	]
	if owned:
		detail_lbl.text += "Niveau %d/60 | Éveil %d/5 | Constellation C%d/6 | Relique Nv.%d (R%d · +%d%% Comp/Ult)\nPV: %d | ATQ: %d | DÉF: %d | Crit: %d%%\n\n" % [
			lvl, awk, c_lvl, rl, rel_ref, rel_pct, int(eff["hp"]), int(eff["atk"]), int(eff["def"]), int(float(eff["crit_rate"]) * 100.0)
		]
	else:
		detail_lbl.text += "[Personnage non obtenu — invoquez sur les bannières ou progressez en Histoire]\n\n"

	detail_lbl.text += "[b]Relique :[/b] %s\n[b]Compétence [E] :[/b] %s — %s\n[b]Ultime [Q] :[/b] %s — %s\n[b]Passif :[/b] %s — %s" % [
		relic.get("name", ch["weapon"]),
		kit.get("skill", {}).get("name", ""), kit.get("skill", {}).get("desc", ""),
		kit.get("ultimate", {}).get("name", ""), kit.get("ultimate", {}).get("desc", ""),
		kit.get("passive", {}).get("name", ""), kit.get("passive", {}).get("desc", ""),
	]

	var team: Array = ProgressionManager.state.get("active_team", [])
	btn_team.disabled = not owned
	btn_team.text = "Retirer Équipe" if (selected_id in team) else "Dans l'Équipe"
	var is_leader := (not team.is_empty() and str(team[0]) == selected_id)
	btn_leader.disabled = (not owned) or is_leader
	btn_leader.text = "♛ Chef Actuel" if is_leader else "♛ Chef d'Équipe"
	btn_lvl.disabled = not owned or lvl >= 60
	btn_lvl.text = "+1 Niv (%d Encre)" % (8 + lvl * 2) if lvl < 60 else "Niv MAX"
	btn_awk.disabled = not owned or awk >= 5
	btn_awk.text = "Éveil (%d Éclats)" % (20 + awk * 15) if awk < 5 else "Éveil MAX"
	btn_relic.disabled = not owned or rl >= 40
	var next_rl := rl + 1
	var relic_cost := 12 + rl * 3
	if rl >= 40:
		btn_relic.text = "Relique MAX"
	elif next_rl % 8 == 0:
		btn_relic.text = "+Relique ★R%d (%d Éclats)" % [clampi(int(float(next_rl) / 8.0), 0, 5), relic_cost]
	else:
		btn_relic.text = "+Relique (%d Éclats)" % relic_cost

	_rebuild_constellation_nodes(ch, c_lvl)
	_rebuild_memory_slots(prog, eff, owned)

	mem_option.clear()
	for m in ProgressionManager.state.get("memory_inventory", []):
		var set_name: String = str(GameData.memory_sets_by_id.get(m["set_id"], {}).get("name", m["set_id"]))
		var mlvl := int(m.get("level", 1))
		var scl := 1.0 + 0.15 * float(mlvl - 1)
		mem_option.add_item("[%s] Nv.%d %s (+%d ATQ / +%d PV)" % [m["slot"], mlvl, set_name, int(float(m["atk_flat"]) * scl), int(float(m["hp_flat"]) * scl)])
		mem_option.set_item_metadata(mem_option.item_count - 1, m["uid"])
	btn_equip_mem.disabled = not owned or mem_option.item_count == 0


func _rebuild_constellation_nodes(ch: Dictionary, c_lvl: int) -> void:
	for c in const_map.get_children():
		c.queue_free()
	var c_nodes: Array = ch.get("constellations", [])
	var sz := const_map.size
	if sz.x < 60.0:
		sz = Vector2(500, 320)

	for i in range(mini(6, c_nodes.size())):
		var cn: Dictionary = c_nodes[i]
		var cl: int = int(cn["level"])
		var unlocked: bool = cl <= c_lvl
		var rel_p: Vector2 = _const_pts[i]
		var b := Button.new()
		b.text = "✦ C%d" % cl if unlocked else "○ C%d" % cl
		b.custom_minimum_size = Vector2(68, 34)
		b.position = Vector2(rel_p.x * sz.x - 34.0, rel_p.y * sz.y - 17.0)
		b.modulate = Color("#FFE27A") if unlocked else Color(0.65, 0.72, 0.86)
		b.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			_selected_c_node = cl
			_update_const_desc(c_nodes, c_lvl)
			const_map.queue_redraw()
		)
		const_map.add_child(b)
	_update_const_desc(c_nodes, c_lvl)
	const_map.queue_redraw()


func _update_const_desc(c_nodes: Array, c_lvl: int) -> void:
	for cn in c_nodes:
		if int(cn["level"]) == _selected_c_node:
			var st := "DÉBLOQUÉE ✦" if _selected_c_node <= c_lvl else "VERROUILLÉE (Obtenez un doublon via Résonance)"
			const_desc.text = "Constellation C%d — %s  [%s]\n%s" % [int(cn["level"]), cn["name"], st, cn["desc"]]
			return


func _draw_constellation_map() -> void:
	var sz := const_map.size
	const_map.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.03, 0.05, 0.11, 0.92), true)
	const_map.draw_rect(Rect2(Vector2.ZERO, sz), Color(0.79, 0.68, 0.45, 0.4), false, 1.5)
	var c_lvl := int(ProgressionManager.get_char_progress(selected_id).get("constellation", 0))
	for i in range(5):
		var p0 := Vector2(_const_pts[i].x * sz.x, _const_pts[i].y * sz.y)
		var p1 := Vector2(_const_pts[i + 1].x * sz.x, _const_pts[i + 1].y * sz.y)
		var lit: bool = (i + 2) <= c_lvl
		const_map.draw_line(p0, p1, Color("#FFE27A", 0.9) if lit else Color(0.45, 0.56, 0.78, 0.45), 2.5 if lit else 1.5, true)


func _rebuild_memory_slots(prog: Dictionary, eff: Dictionary, owned: bool = true) -> void:
	for c in slots_grid.get_children():
		c.queue_free()
	var equipped: Dictionary = prog.get("memories", {})
	var inv: Array = ProgressionManager.state.get("memory_inventory", [])
	for slot in ["Fragment", "Sceau", "Pendule", "Écho"]:
		var pc := PanelContainer.new()
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		var lbl := Label.new()
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
		lbl.add_theme_font_size_override("font_size", 12)
		var uid: String = str(equipped.get(slot, ""))
		var found := {}
		for m in inv:
			if str(m["uid"]) == uid:
				found = m
				break
		if found.is_empty():
			lbl.text = "[%s]\n(Emplacement vide)" % slot
			lbl.modulate = Color(0.6, 0.65, 0.75)
			vb.add_child(lbl)
		else:
			var mlvl := int(found.get("level", 1))
			var scl := 1.0 + 0.15 * float(mlvl - 1)
			var sname: String = str(GameData.memory_sets_by_id.get(found["set_id"], {}).get("name", found["set_id"]))
			lbl.text = "[%s] Nv.%d\n%s\n+%d ATQ | +%d PV" % [slot, mlvl, sname, int(float(found["atk_flat"]) * scl), int(float(found["hp_flat"]) * scl)]
			lbl.modulate = Color("#FFE27A")
			vb.add_child(lbl)
			if owned:
				var btn_row := HBoxContainer.new()
				btn_row.add_theme_constant_override("separation", 4)
				var b_up := Button.new()
				b_up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_up.add_theme_font_size_override("font_size", 11)
				var up_cost := 6 + mlvl * 4
				b_up.text = "MAX" if mlvl >= 10 else "Amél. (%d)" % up_cost
				b_up.disabled = mlvl >= 10 or int(ProgressionManager.state.get("mnemonic_ink", 0)) < up_cost
				var m_uid: String = uid
				b_up.pressed.connect(func():
					var res := ProgressionManager.upgrade_memory(m_uid)
					if res.get("ok", false):
						AudioManager.play_sfx("ui_confirm")
					refresh()
				)
				btn_row.add_child(b_up)

				var b_un := Button.new()
				b_un.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				b_un.add_theme_font_size_override("font_size", 11)
				b_un.text = "Retirer"
				var slot_key: String = slot
				b_un.pressed.connect(func():
					if ProgressionManager.unequip_memory(selected_id, slot_key):
						AudioManager.play_sfx("ui_click")
					refresh()
				)
				btn_row.add_child(b_un)
				vb.add_child(btn_row)
		pc.add_child(vb)
		slots_grid.add_child(pc)

	var active_sets: Dictionary = eff.get("active_sets", {})
	var parts: Array[String] = []
	for sid in active_sets.keys():
		var cnt: int = int(active_sets[sid])
		var sdata: Dictionary = GameData.memory_sets_by_id.get(sid, {})
		if cnt >= 2:
			var txt := "%s (%dp): %s" % [sdata.get("name", sid), cnt, sdata.get("bonus_2p", "")]
			if cnt >= 4:
				txt += " | 4p: %s" % sdata.get("bonus_4p", "")
			parts.append(txt)
	set_bonus_lbl.text = "Sets actifs : " + (" | ".join(parts) if not parts.is_empty() else "Équipez 2 pièces identiques pour un bonus.")
