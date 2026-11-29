extends Control
## Faille de la 63e Minute V3.0 Studio :
## Donjon Roguelite infini persistant + Sanctuaire de Soin + Encaisser & Rentrer sécurisé.

signal back_to_hub
signal launch_rift_combat(cfg: Dictionary)

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var record_lbl: Label = $Margin/VBox/Header/RecordLbl
@onready var floor_lbl: Label = $Margin/VBox/FloorLbl
@onready var perks_lbl: Label = $Margin/VBox/PerksLbl
@onready var choices_box: HBoxContainer = $Margin/VBox/ChoicesBox
@onready var btn_cashout: Button = $Margin/VBox/BtnCashOut


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	btn_cashout.pressed.connect(_cash_out)
	refresh()


func refresh() -> void:
	var run := ProgressionManager.active_rift_run
	var cur_floor := int(run.get("floor", 1))
	var perks: Array = run.get("perks", [])
	record_lbl.text = "Meilleur Étage : %d" % int(ProgressionManager.state.get("endgame", {}).get("rift_best_floor", 0))
	floor_lbl.text = "Étage actuel : %d (Ennemis x%.2f)" % [cur_floor, 1.0 + float(cur_floor - 1) * 0.18]
	perks_lbl.text = "Bénédictions actives (%d) : %s" % [perks.size(), (", ".join(perks) if not perks.is_empty() else "Aucune")]

	btn_cashout.visible = cur_floor >= 2
	btn_cashout.text = "Encaisser & Rentrer (+%d Perles & +1 Éclat)" % (cur_floor * 40)

	for c in choices_box.get_children():
		c.queue_free()

	var last_heal := int(run.get("last_heal_floor", 0))
	var allow_heal := (cur_floor >= 3 and cur_floor % 3 == 0 and last_heal < cur_floor)
	var boss_list: Array = GameData.bosses
	var boss_idx: int = ((cur_floor / 3) - 1) % maxi(1, boss_list.size()) if cur_floor >= 3 else 0
	var rift_boss: Dictionary = boss_list[boss_idx] if not boss_list.is_empty() else {"id": "dissonance_quai", "name": "Dissonance du Quai"}
	var is_boss_floor := (cur_floor % 3 == 0)

	var room_3 := {
		"title": "Sanctuaire de Soin",
		"perk": "+25% Souffle & Protection Diurne",
		"type": "heal",
		"enemies": [],
	} if allow_heal else {
		"title": "Patrouille d'Horlogerie",
		"perk": "+15% Taux Critique (Cadran Blanc)",
		"type": "wave",
		"enemies": ["automate_sentinelle", "censeur_renegat", "dissonance_mineure"],
	}

	var rooms := [
		{"title": "Brèche Hostile", "perk": "+15% ATQ (Écho de Braise)", "type": "wave", "enemies": ["dissonance_mineure", "mercenaire_cour", "censeur_renegat"]},
		{"title": "Bibliothèque Suspendue", "perk": "+20% Recharge Ultime", "type": "wave", "enemies": ["echo_errant", "automate_sentinelle", "dissonance_noble"]},
		room_3,
		{
			"title": ("Boss : %s" % rift_boss.get("name", "Anomalie")) if is_boss_floor else "Anomalie du Quai 13 (Élite)",
			"perk": "+15% ATQ & Éclat Bonus",
			"type": ("boss" if is_boss_floor else "wave"),
			"boss_id": str(rift_boss.get("id", "dissonance_quai")),
			"enemies": ["dissonance_noble", "censeur_renegat"],
		},
	]
	for r in rooms:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 170)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD
		if r["type"] == "heal":
			btn.text = "%s\n\nRécupération sûre (palier 3) !\nBénédiction : %s\nRécompense : +40 Perles & Étage +1" % [r["title"], r["perk"]]
			btn.modulate = Color("#8CE8A8")
			btn.pressed.connect(func():
				AudioManager.play_sfx("ui_confirm")
				ProgressionManager.add_rift_perk(r["perk"])
				ProgressionManager.add_pearls(40)
				ProgressionManager.active_rift_run["last_heal_floor"] = cur_floor
				ProgressionManager.active_rift_run["floor"] = cur_floor + 1
				var endgame: Dictionary = ProgressionManager.state.get("endgame", {})
				if cur_floor > int(endgame.get("rift_best_floor", 0)):
					endgame["rift_best_floor"] = cur_floor
				ProgressionManager.save_now()
				refresh()
			)
		else:
			btn.text = "%s\n\nBénédiction : %s\nRécompense : +%d Perles + 1 Éclat" % [r["title"], r["perk"], 60 + cur_floor * 15]
			btn.pressed.connect(func():
				ProgressionManager.add_rift_perk(r["perk"])
				var cfg := {
					"district": GameData.districts[cur_floor % GameData.districts.size()]["id"],
					"type": r["type"],
					"enemies": r["enemies"],
					"boss_id": r.get("boss_id", "dissonance_quai"),
					"scale_mult": 1.0 + float(cur_floor - 1) * 0.18,
					"diurnes": 1,
					"single_wave": true,
					"rift_floor": cur_floor,
				}
				launch_rift_combat.emit(cfg)
			)
		choices_box.add_child(btn)


func _cash_out() -> void:
	var cur_floor := int(ProgressionManager.active_rift_run.get("floor", 1))
	ProgressionManager.add_pearls(cur_floor * 40)
	ProgressionManager.grant_memory_shard()
	ProgressionManager.reset_rift_run()
	ProgressionManager.save_now()
	AudioManager.play_sfx("minigame_win")
	back_to_hub.emit()
