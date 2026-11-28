extends Control
## Épreuves des Rémanences V2.0 : Boss Rush haute difficulté à rangs B / A / S / SS / SSS.

signal back_to_hub
signal launch_boss(cfg: Dictionary)

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var boss_grid: GridContainer = $Margin/VBox/Scroll/BossGrid


func _ready() -> void:
	btn_back.pressed.connect(func(): back_to_hub.emit())
	refresh()


func refresh() -> void:
	for c in boss_grid.get_children():
		c.queue_free()
	var ranks: Dictionary = ProgressionManager.state.get("endgame", {}).get("boss_ranks", {})
	for b in GameData.bosses:
		var bid: String = b["id"]
		var best: String = ranks.get(bid, "—")
		var disc_name: String = GameData.disciplines.get(b["discipline"], {}).get("name", b["discipline"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(310, 130)
		btn.text = "%s\n%s\nPhases: %d | %s\nMeilleur Rang : %s | +%d Perles" % [
			b["name"], b["title"], int(b["phases"]), disc_name.split("(")[0].strip_edges(), best, int(b.get("reward_pearls", 300))
		]
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_confirm")
			launch_boss.emit({
				"district": b["district"],
				"type": "boss",
				"boss_id": bid,
				"diurnes": 2,
				"boss_rush_id": bid,
			})
		)
		boss_grid.add_child(btn)
