extends Control
## Écran Roster & Optimisation V2.0 :
## - Grille avec Avatars HD & Filtres par Faction
## - Aperçu Chibi Pixel Art animé en direct (Idle / Attaque / Compétence / Ultime)
## - Coûts exacts sur les boutons Niveau / Éveil / Relique + Constellations C0->C6 + Éclats.

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var team_lbl: Label = $Margin/VBox/Header/TeamLbl
@onready var filter_opt: OptionButton = $Margin/VBox/Header/FilterOption
@onready var char_grid: GridContainer = $Margin/VBox/Body/LeftScroll/CharGrid
@onready var hd_preview: TextureRect = $Margin/VBox/Body/DetailPanel/HBox/ArtCol/HDArt
@onready var chibi_sprite: Sprite2D = $Margin/VBox/Body/DetailPanel/HBox/ArtCol/ChibiBox/ChibiSprite
@onready var btn_anim: Button = $Margin/VBox/Body/DetailPanel/HBox/ArtCol/BtnAnim
@onready var detail_lbl: RichTextLabel = $Margin/VBox/Body/DetailPanel/HBox/Right/InfoText
@onready var btn_team: Button = $Margin/VBox/Body/DetailPanel/HBox/Right/Actions/BtnTeam
@onready var btn_lvl: Button = $Margin/VBox/Body/DetailPanel/HBox/Right/Actions/BtnLvl
@onready var btn_awk: Button = $Margin/VBox/Body/DetailPanel/HBox/Right/Actions/BtnAwaken
@onready var btn_relic: Button = $Margin/VBox/Body/DetailPanel/HBox/Right/Actions/BtnRelic
@onready var mem_option: OptionButton = $Margin/VBox/Body/DetailPanel/HBox/Right/MemBox/MemOption
@onready var btn_equip_mem: Button = $Margin/VBox/Body/DetailPanel/HBox/Right/MemBox/BtnEquipMem

var selected_id: String = "seraphine"
var faction_filter: String = "all"
var _anim_row: int = 0
var _anim_t: float = 0.0


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	filter_opt.clear()
	filter_opt.add_item("Toutes Factions (24)")
	filter_opt.set_item_metadata(0, "all")
	var fkeys := ["archivistes", "ephemeres", "cour", "horlogers", "egares"]
	for i in range(fkeys.size()):
		var fk: String = fkeys[i]
		filter_opt.add_item(GameData.factions.get(fk, {}).get("name", fk))
		filter_opt.set_item_metadata(i + 1, fk)
	filter_opt.item_selected.connect(func(idx):
		faction_filter = str(filter_opt.get_item_metadata(idx))
		refresh()
	)
	btn_anim.pressed.connect(func():
		var rows := [0, 3, 4, 5]
		_anim_row = rows[(rows.find(_anim_row) + 1) % rows.size()]
		var names := {0: "Idle", 3: "Attaque", 4: "Compétence", 5: "Ultime"}
		btn_anim.text = "Anim Chibi : %s" % names[_anim_row]
	)

	btn_team.pressed.connect(func(): ProgressionManager.toggle_team_member(selected_id); refresh())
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
	refresh()


func _process(delta: float) -> void:
	_anim_t += delta
	if chibi_sprite and chibi_sprite.texture:
		chibi_sprite.frame = _anim_row * 6 + (int(_anim_t * 7.0) % 6)


func refresh() -> void:
	var team: Array = ProgressionManager.state.get("active_team", [])
	var names: Array[String] = []
	for tid in team:
		names.append(GameData.get_character(str(tid)).get("short_name", str(tid)))
	team_lbl.text = "Équipe (%d/4) : %s | Encre: %d | Éclats: %d" % [
		team.size(), ", ".join(names),
		int(ProgressionManager.state.get("mnemonic_ink", 0)),
		int(ProgressionManager.state.get("silver_shards", 0)),
	]

	for c in char_grid.get_children():
		c.queue_free()

	for ch in GameData.characters:
		if faction_filter != "all" and ch.get("faction", "") != faction_filter:
			continue
		var cid: String = ch["id"]
		var owned := ProgressionManager.is_char_owned(cid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(152, 68)
		var av_p: String = ch.get("assets", {}).get("avatar", "")
		if ResourceLoader.exists(av_p):
			btn.icon = load(av_p)
			btn.expand_icon = true
		var mark := "★ " if (cid in team) else ""
		var prog := ProgressionManager.get_char_progress(cid)
		var sub := ("Nv.%d C%d" % [int(prog.get("level", 1)), int(prog.get("constellation", 0))]) if owned else "Verrouillé"
		btn.text = "%s%s\n[%s] %s" % [mark, ch.get("short_name", cid), ch["rarity"], sub]
		btn.modulate = Color.WHITE if owned else Color(0.55, 0.58, 0.66)
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			selected_id = cid
			_refresh_detail()
		)
		char_grid.add_child(btn)
	_refresh_detail()


func _refresh_detail() -> void:
	var ch := GameData.get_character(selected_id)
	if ch.is_empty():
		return
	var hd_p: String = ch.get("assets", {}).get("hd", "")
	if ResourceLoader.exists(hd_p):
		hd_preview.texture = load(hd_p)
	var sh_p: String = ch.get("assets", {}).get("spritesheet", "")
	if ResourceLoader.exists(sh_p):
		chibi_sprite.texture = load(sh_p)
		chibi_sprite.hframes = 6
		chibi_sprite.vframes = 7

	var owned := ProgressionManager.is_char_owned(selected_id)
	var prog := ProgressionManager.get_char_progress(selected_id)
	var eff := ProgressionManager.get_effective_stats(selected_id)
	var kit: Dictionary = ch.get("kit", {})
	var disc_name: String = GameData.disciplines.get(ch["discipline"], {}).get("name", ch["discipline"])
	var relic: Dictionary = GameData.relics_by_owner.get(selected_id, {})

	var lvl := int(prog.get("level", 1))
	var awk := int(prog.get("awakening", 0))
	var rl := int(prog.get("relic_level", 1))
	var c_lvl := int(prog.get("constellation", 0))

	var const_txt := ""
	for c_node in ch.get("constellations", []):
		var unlocked := int(c_node["level"]) <= c_lvl
		const_txt += "%s C%d %s : %s\n" % [("✦" if unlocked else "○"), int(c_node["level"]), c_node["name"], c_node["desc"]]

	detail_lbl.text = "[b]%s[/b] — %s (%s | %s)\nDiscipline : %s | Rôle : %s (%s)\n\n" % [
		ch["name"], ch["title"], ch["rarity"], ch["faction_name"], disc_name, ch["role"], ch["range"]
	]
	if owned:
		detail_lbl.text += "Niveau %d/60 | Éveil %d/5 | Constellation C%d/6 | Relique Nv.%d\nPV: %d | ATQ: %d | DÉF: %d | Crit: %d%%\n\n" % [
			lvl, awk, c_lvl, rl, int(eff["hp"]), int(eff["atk"]), int(eff["def"]), int(float(eff["crit_rate"]) * 100.0)
		]
	else:
		detail_lbl.text += "[Personnage non obtenu — invoquez sur les bannières ou progressez en Histoire]\n\n"

	detail_lbl.text += "[b]Relique :[/b] %s\n[b]Compétence [E] :[/b] %s — %s\n[b]Ultime [Q] :[/b] %s — %s\n[b]Passif :[/b] %s — %s\n\n[b]Constellations (C0→C6) :[/b]\n%s" % [
		relic.get("name", ch["weapon"]),
		kit.get("skill", {}).get("name", ""), kit.get("skill", {}).get("desc", ""),
		kit.get("ultimate", {}).get("name", ""), kit.get("ultimate", {}).get("desc", ""),
		kit.get("passive", {}).get("name", ""), kit.get("passive", {}).get("desc", ""),
		const_txt
	]

	var team: Array = ProgressionManager.state.get("active_team", [])
	btn_team.disabled = not owned
	btn_team.text = "Retirer Équipe" if (selected_id in team) else "Dans l'Équipe"
	btn_lvl.disabled = not owned or lvl >= 60
	btn_lvl.text = "+1 Niv (%d Encre)" % (8 + lvl * 2) if lvl < 60 else "Niv MAX"
	btn_awk.disabled = not owned or awk >= 5
	btn_awk.text = "Éveil (%d Éclats)" % (20 + awk * 15) if awk < 5 else "Éveil MAX"
	btn_relic.disabled = not owned or rl >= 40
	btn_relic.text = "+Relique (%d Éclats)" % (12 + rl * 3) if rl < 40 else "Relique MAX"
	btn_equip_mem.disabled = not owned

	mem_option.clear()
	for m in ProgressionManager.state.get("memory_inventory", []):
		var set_name: String = GameData.memory_sets_by_id.get(m["set_id"], {}).get("name", m["set_id"])
		mem_option.add_item("[%s] %s (+%d ATQ / +%d PV)" % [m["slot"], set_name, int(m["atk_flat"]), int(m["hp_flat"])])
		mem_option.set_item_metadata(mem_option.item_count - 1, m["uid"])
