extends Control
## Faille de la 63e Minute V2.0 : Donjon Roguelite infini persistant entre combats.

signal back_to_hub
signal launch_rift_combat(cfg: Dictionary)

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var record_lbl: Label = $Margin/VBox/Header/RecordLbl
@onready var floor_lbl: Label = $Margin/VBox/FloorLbl
@onready var perks_lbl: Label = $Margin/VBox/PerksLbl
@onready var choices_box: HBoxContainer = $Margin/VBox/ChoicesBox


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	refresh()


func refresh() -> void:
	var run := ProgressionManager.active_rift_run
	var cur_floor := int(run.get("floor", 1))
	var perks: Array = run.get("perks", [])
	record_lbl.text = "Meilleur Étage : %d" % int(ProgressionManager.state.get("endgame", {}).get("rift_best_floor", 0))
	floor_lbl.text = "Étage actuel : %d (Ennemis x%.2f)" % [cur_floor, 1.0 + float(cur_floor - 1) * 0.18]
	perks_lbl.text = "Bénédictions actives (%d) : %s" % [perks.size(), (", ".join(perks) if not perks.is_empty() else "Aucune")]

	for c in choices_box.get_children():
		c.queue_free()

	var rooms := [
		{"title": "Brèche Hostile", "perk": "+15% ATQ (Écho de Braise)", "type": "wave", "enemies": ["dissonance_mineure", "mercenaire_cour", "censeur_renegat"]},
		{"title": "Sanctuaire d'Argent", "perk": "+20% Recharge Ultime", "type": "wave", "enemies": ["echo_errant", "automate_sentinelle", "dissonance_noble"]},
		{"title": "Anomalie du Quai 13 (Élite)", "perk": "+15% ATQ & Éclat Bonus", "type": "boss" if cur_floor % 3 == 0 else "wave", "boss_id": "dissonance_quai", "enemies": ["dissonance_noble", "censeur_renegat"]},
	]
	for r in rooms:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(280, 150)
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
