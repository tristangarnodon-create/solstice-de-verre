extends Control
## Faille de la 63e Minute : Donjon Roguelite procédural infini.
## Chaque étage propose un choix d'anomalies / bénédictions et augmente la difficulté et les Perles gagnées.

signal back_to_hub
signal launch_rift_combat(cfg: Dictionary)

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var record_lbl: Label = $Margin/VBox/Header/RecordLbl
@onready var floor_lbl: Label = $Margin/VBox/FloorLbl
@onready var perks_lbl: Label = $Margin/VBox/PerksLbl
@onready var choices_box: HBoxContainer = $Margin/VBox/ChoicesBox

var current_floor: int = 1
var active_perks: Array[String] = []


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	refresh()


func refresh() -> void:
	record_lbl.text = "Meilleur Étage : %d" % int(ProgressionManager.state.get("endgame", {}).get("rift_best_floor", 0))
	floor_lbl.text = "Étage actuel de la Faille : %d (Scaling x%.2f)" % [current_floor, 1.0 + float(current_floor - 1) * 0.18]
	perks_lbl.text = "Bénédictions actives : %s" % (", ".join(active_perks) if not active_perks.is_empty() else "Aucune")

	for c in choices_box.get_children():
		c.queue_free()

	var rooms := [
		{"title": "Brèche Hostile", "perk": "+15% ATQ (Écho de Braise)", "type": "wave", "enemies": ["dissonance_mineure", "mercenaire_cour", "censeur_renegat"]},
		{"title": "Sanctuaire d'Argent", "perk": "+20% Recharge Ultime", "type": "wave", "enemies": ["echo_errant", "automate_sentinelle", "dissonance_noble"]},
		{"title": "Anomalie du Quai 13 (Élite)", "perk": "+1 Éclat de Mémoire Bonus", "type": "boss" if current_floor % 3 == 0 else "wave", "boss_id": "dissonance_quai", "enemies": ["dissonance_noble", "censeur_renegat"]},
	]
	for r in rooms:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(280, 140)
		btn.text = "%s\n\nRécompense : %s\n+%d Perles de Verre" % [r["title"], r["perk"], 60 + current_floor * 15]
		btn.pressed.connect(func():
			active_perks.append(r["perk"])
			var cfg := {
				"district": GameData.districts[current_floor % GameData.districts.size()]["id"],
				"type": r["type"],
				"enemies": r["enemies"],
				"boss_id": r.get("boss_id", "dissonance_quai"),
				"scale_mult": 1.0 + float(current_floor - 1) * 0.18,
				"diurnes": 1,
				"single_wave": true,
				"rift_floor": current_floor,
			}
			launch_rift_combat.emit(cfg)
		)
		choices_box.add_child(btn)


func advance_after_victory() -> void:
	ProgressionManager.record_rift_floor(current_floor)
	current_floor += 1
	refresh()


func reset_run() -> void:
	current_floor = 1
	active_perks.clear()
	refresh()
