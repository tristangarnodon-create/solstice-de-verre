extends Control
## Écran Gacha Studio V2.0 :
## Cinématique du Cadran 03h59 -> Bris de Verre coloré -> Révélation HD individuelle des SSR/UR/Nouveaux
## -> Grille récapitulative + Historique des tirages & Spark 250.

signal back_to_hub

@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var pearls_lbl: Label = $Margin/VBox/Header/PearlsLbl
@onready var btn_history: Button = $Margin/VBox/Header/BtnHistory
@onready var banner_tabs: VBoxContainer = $Margin/VBox/Body/LeftBanners
@onready var banner_title: Label = $Margin/VBox/Body/CenterInfo/BannerTitle
@onready var banner_desc: Label = $Margin/VBox/Body/CenterInfo/BannerDesc
@onready var pity_lbl: Label = $Margin/VBox/Body/CenterInfo/PityLbl
@onready var featured_art: TextureRect = $Margin/VBox/Body/CenterInfo/FeaturedArt
@onready var btn_pull_1: Button = $Margin/VBox/Body/CenterInfo/Actions/BtnPull1
@onready var btn_pull_10: Button = $Margin/VBox/Body/CenterInfo/Actions/BtnPull10
@onready var spark_choice: OptionButton = $Margin/VBox/Body/CenterInfo/SparkBox/SparkOption
@onready var btn_spark: Button = $Margin/VBox/Body/CenterInfo/SparkBox/BtnSpark

@onready var cine_overlay: ColorRect = $CinematicOverlay
@onready var cine_dial: TextureRect = $CinematicOverlay/Dial
@onready var cine_lbl: Label = $CinematicOverlay/Label

@onready var reveal_overlay: ColorRect = $RevealOverlay
@onready var reveal_grid: GridContainer = $RevealOverlay/VBox/Grid
@onready var reveal_hd: TextureRect = $RevealOverlay/VBox/FeaturedSplash
@onready var reveal_quote: Label = $RevealOverlay/VBox/QuoteLbl
@onready var btn_close_reveal: Button = $RevealOverlay/VBox/BtnClose

@onready var history_panel: PanelContainer = $HistoryPanel
@onready var history_text: RichTextLabel = $HistoryPanel/VBox/Scroll/Text
@onready var btn_close_hist: Button = $HistoryPanel/VBox/BtnCloseHist

var current_banner_id: String = "permanent_val_dorphee"


func _ready() -> void:
	reveal_overlay.visible = false
	cine_overlay.visible = false
	history_panel.visible = false
	btn_back.pressed.connect(func(): back_to_hub.emit())
	btn_pull_1.pressed.connect(func(): _do_pull(1))
	btn_pull_10.pressed.connect(func(): _do_pull(10))
	btn_spark.pressed.connect(_do_spark)
	btn_close_reveal.pressed.connect(func(): reveal_overlay.visible = false)
	btn_history.pressed.connect(_open_history)
	btn_close_hist.pressed.connect(func(): history_panel.visible = false)
	if ResourceLoader.exists("res://assets/pixel/ui/clock_dial.png"):
		cine_dial.texture = load("res://assets/pixel/ui/clock_dial.png")
	refresh()


func refresh() -> void:
	AudioManager.play_music("gacha_ambient")
	pearls_lbl.text = "Perles de Verre : %d  |  Éclats d'Argent : %d" % [
		int(ProgressionManager.state.get("pearls", 0)),
		int(ProgressionManager.state.get("silver_shards", 0)),
	]
	for c in banner_tabs.get_children():
		c.queue_free()

	for b in GameData.banners_list:
		var bid: String = b["id"]
		var unlocked := GachaManager.is_banner_unlocked(bid)
		var btn := Button.new()
		btn.text = b["name"] if unlocked else ("🔒 %s (Acte %d)" % [b["name"], int(b.get("unlock_act", 1))])
		btn.disabled = not unlocked
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			current_banner_id = bid
			_refresh_banner_detail()
		)
		banner_tabs.add_child(btn)
	_refresh_banner_detail()


func _refresh_banner_detail() -> void:
	var b := GachaManager.get_banner(current_banner_id)
	if b.is_empty():
		return
	banner_title.text = b["name"]
	banner_desc.text = "%s\nTaux : UR Mythique 0,2%% (Spark 250) | SSR 1,8%% (Pity 65/80) | SR 10%% (x10 garanti) | R 88%%" % b["subtitle"]
	var sp := ProgressionManager.get_spark_points(current_banner_id)
	pity_lbl.text = "Pity SSR : %d/80  |  Pity SR : %d/10  |  Spark : %d/250" % [
		ProgressionManager.get_ssr_pity(), ProgressionManager.get_sr_pity(), sp
	]
	var feat_list: Array = b.get("featured_ur", [])
	if feat_list.is_empty():
		feat_list = b.get("featured_ssr", ["seraphine"])
	var feat_ch := GameData.get_character(str(feat_list[0]))
	var hd_p: String = feat_ch.get("assets", {}).get("hd", "")
	if ResourceLoader.exists(hd_p):
		featured_art.texture = load(hd_p)

	spark_choice.clear()
	for cid in b.get("spark_choices", []):
		var ch := GameData.get_character(str(cid))
		spark_choice.add_item("[%s] %s" % [ch.get("rarity", "?"), ch.get("name", cid)])
		spark_choice.set_item_metadata(spark_choice.item_count - 1, str(cid))
	btn_spark.disabled = sp < 250 or spark_choice.item_count == 0


func _do_pull(count: int) -> void:
	var res := GachaManager.pull(current_banner_id, count)
	if not res.get("ok", false):
		banner_desc.text = "⚠ " + str(res.get("error", "Erreur"))
		return
	await _play_gacha_cinematic(res["results"])
	_show_results(res["results"])
	refresh()


func _do_spark() -> void:
	if spark_choice.selected < 0:
		return
	var target_id := str(spark_choice.get_item_metadata(spark_choice.selected))
	var res := GachaManager.redeem_spark(current_banner_id, target_id)
	if res.get("ok", false):
		await _play_gacha_cinematic(res["results"])
		_show_results(res["results"])
		refresh()


func _play_gacha_cinematic(results: Array) -> void:
	var best_rank := 1
	var rank_val := {"R": 1, "SR": 2, "SSR": 3, "UR": 4}
	var best_rar := "R"
	for item in results:
		var r := int(rank_val.get(item["rarity"], 1))
		if r > best_rank:
			best_rank = r
			best_rar = item["rarity"]

	var col := Color("#6B96CC")
	if best_rar == "UR": col = Color("#FFE27A")
	elif best_rar == "SSR": col = Color("#FFA94D")
	elif best_rar == "SR": col = Color("#C299FF")

	cine_overlay.visible = true
	cine_dial.pivot_offset = cine_dial.size * 0.5
	cine_dial.rotation = 0.0
	cine_dial.modulate = Color.WHITE
	cine_lbl.text = "03h59 — Résonance Mnésique en cours…"
	AudioManager.play_sfx("gacha_pull_start")

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(cine_dial, "rotation", TAU * 1.5, 0.95).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(cine_dial, "modulate", col, 0.95)
	await tw.finished

	AudioManager.play_sfx("gacha_shatter")
	cine_lbl.text = "✦ ÉCLAT %s RÉVÉLÉ ! ✦" % best_rar
	await get_tree().create_timer(0.45).timeout
	cine_overlay.visible = false


func _show_results(results: Array) -> void:
	for c in reveal_grid.get_children():
		c.queue_free()
	var best_rank := 0
	var best_char := GameData.get_character(results[0]["char_id"])
	var rank_val := {"R": 1, "SR": 2, "SSR": 3, "UR": 4}

	for item in results:
		var ch := GameData.get_character(item["char_id"])
		var rar: String = item["rarity"]
		if int(rank_val.get(rar, 1)) > best_rank:
			best_rank = int(rank_val.get(rar, 1))
			best_char = ch

		var card := VBoxContainer.new()
		card.custom_minimum_size = Vector2(180, 128)
		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(96, 96)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var av: String = ch.get("assets", {}).get("avatar", "")
		if ResourceLoader.exists(av):
			tex.texture = load(av)
		card.add_child(tex)

		var lbl := Label.new()
		var status := "NOUVEAU !" if item["is_new"] else "C%d (+%d Éclats)" % [int(item["constellation"]), int(item["bonus_shards"])]
		lbl.text = "[%s] %s\n%s" % [rar, ch.get("short_name", ch.get("name", "")), status]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if rar == "UR": lbl.modulate = Color("#FFD966")
		elif rar == "SSR": lbl.modulate = Color("#FFA94D")
		elif rar == "SR": lbl.modulate = Color("#C299FF")
		card.add_child(lbl)
		reveal_grid.add_child(card)

	var best_rar: String = best_char.get("rarity", "R")
	AudioManager.play_sfx("gacha_reveal_%s" % best_rar)
	var hd_p: String = best_char.get("assets", {}).get("hd", "")
	if ResourceLoader.exists(hd_p):
		reveal_hd.texture = load(hd_p)
	reveal_quote.text = "%s (%s) — « %s »" % [best_char.get("name", ""), best_rar, best_char.get("quote", "").replace("\n", " ")]
	reveal_overlay.visible = true


func _open_history() -> void:
	var hist: Array = ProgressionManager.state.get("gacha", {}).get("history", [])
	var lines: Array[String] = []
	for h in hist:
		var ch := GameData.get_character(str(h.get("char_id", "")))
		lines.append("[%s] %s — Bannière : %s" % [h.get("rarity", "?"), ch.get("name", h.get("char_id", "")), h.get("banner", "")])
	history_text.text = "\n".join(lines) if not lines.is_empty() else "Aucun tirage enregistré pour l'instant."
	history_panel.visible = true
