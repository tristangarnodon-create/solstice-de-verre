extends Control
## Épreuves des Rémanences : Boss Rush haute difficulté à rangs S / SS / SSS.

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
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(280, 120)
		btn.text = "%s\n%s\nMeilleur Rang : %s | +%d Perles (1ère fois)" % [
			b["name"], b["title"], best, int(b.get("reward_pearls", 300))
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
