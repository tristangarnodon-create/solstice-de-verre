extends Control
## Écran Gacha Studio V3.0 :
## - Fond céleste gacha_bg.png + poussière d'or
## - Cinématique 03h59 -> Bris de verre -> Révélation individuelle plein écran HD -> Grille encadrée
## - Modales Historique, Taux & Règles, et Boutique d'Éclats d'Argent.

signal back_to_hub

@onready var bg_tex: TextureRect = $BG
@onready var btn_back: Button = $Margin/VBox/Header/BtnBack
@onready var pearls_lbl: Label = $Margin/VBox/Header/PearlsLbl
@onready var btn_rates: Button = $Margin/VBox/Header/BtnRates
@onready var btn_shop: Button = $Margin/VBox/Header/BtnShop
@onready var btn_history: Button = $Margin/VBox/Header/BtnHistory
@onready var banner_tabs: VBoxContainer = $Margin/VBox/Body/LeftBanners
@onready var banner_title: Label = $Margin/VBox/Body/CenterInfo/BannerTitle
@onready var banner_desc: Label = $Margin/VBox/Body/CenterInfo/BannerDesc
@onready var pity_lbl: Label = $Margin/VBox/Body/CenterInfo/PityLbl
@onready var featured_art: TextureRect = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedArt
@onready var feat_rarity_lbl: Label = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatRarityLbl
@onready var feat_name_lbl: Label = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatNameLbl
@onready var feat_meta_lbl: Label = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatMetaLbl
@onready var feat_relic_lbl: Label = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatRelicLbl
@onready var feat_quote_lbl: Label = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatQuoteLbl
@onready var feat_pool_lbl: Label = $Margin/VBox/Body/CenterInfo/FeaturedCard/HBox/FeaturedInfo/FeatPoolLbl
@onready var btn_pull_1: Button = $Margin/VBox/Body/CenterInfo/Actions/BtnPull1
@onready var btn_pull_10: Button = $Margin/VBox/Body/CenterInfo/Actions/BtnPull10
@onready var spark_choice: OptionButton = $Margin/VBox/Body/CenterInfo/SparkBox/SparkOption
@onready var btn_spark: Button = $Margin/VBox/Body/CenterInfo/SparkBox/BtnSpark

@onready var cine_overlay: ColorRect = $CinematicOverlay
@onready var cine_dial: TextureRect = $CinematicOverlay/Dial
@onready var cine_lbl: Label = $CinematicOverlay/Label

@onready var solo_overlay: ColorRect = $SoloRevealOverlay
@onready var solo_glow: ColorRect = $SoloRevealOverlay/GlowStrip
@onready var solo_splash: TextureRect = $SoloRevealOverlay/HBox/Splash
@onready var solo_rarity: Label = $SoloRevealOverlay/HBox/Info/RarityLbl
@onready var solo_name: Label = $SoloRevealOverlay/HBox/Info/NameLbl
@onready var solo_title: Label = $SoloRevealOverlay/HBox/Info/TitleLbl
@onready var solo_quote: Label = $SoloRevealOverlay/HBox/Info/QuoteLbl
@onready var solo_status: Label = $SoloRevealOverlay/HBox/Info/StatusLbl
@onready var btn_next_solo: Button = $SoloRevealOverlay/HBox/Info/Buttons/BtnNextSolo
@onready var btn_to_summary: Button = $SoloRevealOverlay/HBox/Info/Buttons/BtnToSummary

@onready var reveal_overlay: ColorRect = $RevealOverlay
@onready var reveal_grid: GridContainer = $RevealOverlay/VBox/Grid
@onready var reveal_hd: TextureRect = $RevealOverlay/VBox/FeaturedSplash
@onready var reveal_quote: Label = $RevealOverlay/VBox/QuoteLbl
@onready var btn_close_reveal: Button = $RevealOverlay/VBox/BtnClose

@onready var info_modal: PanelContainer = $InfoModal
@onready var modal_title: Label = $InfoModal/VBox/Title
@onready var modal_scroll: ScrollContainer = $InfoModal/VBox/Scroll
@onready var modal_text: RichTextLabel = $InfoModal/VBox/Scroll/Text
@onready var modal_shop: VBoxContainer = $InfoModal/VBox/ShopBox
@onready var btn_close_modal: Button = $InfoModal/VBox/BtnCloseModal

var current_banner_id: String = "permanent_val_dorphee"
var _last_results: Array = []
var _solo_queue: Array = []
var _solo_idx: int = 0
var _reveal_fx: Control = null
var _reveal_fx_t: float = 0.0
var _reveal_col: Color = Color("#FFD966")
var _is_pulling: bool = false

const RARITY_COLORS := {
	"UR": Color("#FFD966"),
	"SSR": Color("#FFA94D"),
	"SR": Color("#C299FF"),
	"R": Color("#7AA2D4"),
}


func _ready() -> void:
	reveal_overlay.visible = false
	solo_overlay.visible = false
	cine_overlay.visible = false
	info_modal.visible = false

	if ResourceLoader.exists("res://assets/pixel/ui/gacha_bg.png"):
		bg_tex.texture = load("res://assets/pixel/ui/gacha_bg.png")
	if ResourceLoader.exists("res://assets/pixel/ui/clock_dial.png"):
		cine_dial.texture = load("res://assets/pixel/ui/clock_dial.png")

	btn_back.pressed.connect(func():
		if not _is_pulling:
			back_to_hub.emit()
	)
	btn_pull_1.pressed.connect(func(): _do_pull(1))
	btn_pull_10.pressed.connect(func(): _do_pull(10))
	btn_spark.pressed.connect(_do_spark)
	btn_close_reveal.pressed.connect(func(): reveal_overlay.visible = false)
	btn_next_solo.pressed.connect(_advance_solo_reveal)
	btn_to_summary.pressed.connect(func():
		solo_overlay.visible = false
		_show_summary_grid(_last_results)
	)
	btn_rates.pressed.connect(_open_rates)
	btn_shop.pressed.connect(_open_shop)
	btn_history.pressed.connect(_open_history)
	btn_close_modal.pressed.connect(func(): info_modal.visible = false)
	ProgressionManager.currency_changed.connect(_refresh_header)
	_reveal_fx = Control.new()
	_reveal_fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	_reveal_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_reveal_fx.draw.connect(_draw_reveal_fx)
	solo_overlay.add_child(_reveal_fx)
	solo_overlay.move_child(_reveal_fx, 1)
	refresh()


func _exit_tree() -> void:
	if ProgressionManager.currency_changed.is_connected(_refresh_header):
		ProgressionManager.currency_changed.disconnect(_refresh_header)


func _unhandled_input(event: InputEvent) -> void:
	if not (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		return
	if _is_pulling or cine_overlay.visible:
		get_viewport().set_input_as_handled()
		return
	if info_modal.visible:
		info_modal.visible = false
		AudioManager.play_sfx("ui_click")
		get_viewport().set_input_as_handled()
	elif reveal_overlay.visible:
		reveal_overlay.visible = false
		AudioManager.play_sfx("ui_click")
		get_viewport().set_input_as_handled()
	elif solo_overlay.visible:
		solo_overlay.visible = false
		if _last_results.size() > 1:
			_show_summary_grid(_last_results)
		AudioManager.play_sfx("ui_click")
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if solo_overlay.visible and is_instance_valid(_reveal_fx):
		_reveal_fx_t += delta
		_reveal_fx.queue_redraw()


func _refresh_header() -> void:
	pearls_lbl.text = "Perles de Verre : %d  |  Éclats d'Argent : %d  |  Encre : %d" % [
		int(ProgressionManager.state.get("pearls", 0)),
		int(ProgressionManager.state.get("silver_shards", 0)),
		int(ProgressionManager.state.get("mnemonic_ink", 0)),
	]


func refresh() -> void:
	AudioManager.play_music("gacha_ambient")
	_refresh_header()
	for c in banner_tabs.get_children():
		c.queue_free()

	for b in GameData.banners_list:
		var bid: String = str(b["id"])
		var unlocked := GachaManager.is_banner_unlocked(bid)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 46)
		btn.text = str(b["name"]) if unlocked else ("🔒 %s (Acte %d)" % [b["name"], int(b.get("unlock_act", 1))])
		btn.disabled = not unlocked
		if bid == current_banner_id:
			btn.modulate = Color("#FFE27A")
		btn.pressed.connect(func():
			AudioManager.play_sfx("ui_click")
			current_banner_id = bid
			refresh()
		)
		banner_tabs.add_child(btn)
	_refresh_banner_detail()


func _refresh_banner_detail() -> void:
	var b := GachaManager.get_banner(current_banner_id)
	if b.is_empty():
		return
	banner_title.text = str(b["name"])
	banner_desc.text = "%s\nUR Mythique 0,2%% (Spark 250) | SSR 1,8%% (Soft Pity 65 / Hard 80) | SR 10%% (x10 garanti) | R 88%%" % b["subtitle"]
	var sp := ProgressionManager.get_spark_points(current_banner_id)
	pity_lbl.text = "Pity SSR : %d/80  |  Pity SR : %d/10  |  Points Spark : %d/250" % [
		ProgressionManager.get_ssr_pity(), ProgressionManager.get_sr_pity(), sp
	]
	var feat_list: Array = b.get("featured_ur", [])
	if feat_list.is_empty():
		feat_list = b.get("featured_ssr", ["seraphine"])
	var feat_id: String = str(feat_list[0])
	var feat_ch := GameData.get_character(feat_id)
	var hd_p: String = str(feat_ch.get("assets", {}).get("hd", ""))
	if ResourceLoader.exists(hd_p):
		featured_art.texture = load(hd_p)
	var feat_rar: String = str(feat_ch.get("rarity", "SSR"))
	var stars_str: String = "★★★★" if feat_rar == "UR" else "★★★"
	feat_rarity_lbl.text = "%s %s EN VEDETTE" % [stars_str, feat_rar]
	feat_rarity_lbl.modulate = RARITY_COLORS.get(feat_rar, Color("#FFD966"))
	feat_name_lbl.text = str(feat_ch.get("name", feat_id))
	var disc_name: String = str(GameData.disciplines.get(feat_ch.get("discipline", ""), {}).get("name", ""))
	feat_meta_lbl.text = "%s  ·  %s  ·  %s" % [feat_ch.get("title", ""), disc_name, feat_ch.get("faction_name", "")]
	var relic_d: Dictionary = GameData.relics_by_owner.get(feat_id, {})
	feat_relic_lbl.text = "Relique signature : %s" % str(relic_d.get("name", feat_ch.get("weapon", "")))
	feat_quote_lbl.text = "« %s »" % str(feat_ch.get("quote", ""))
	var pool_names: Array[String] = []
	for pid in b.get("featured_ur", []):
		pool_names.append("%s [UR]" % GameData.get_character(str(pid)).get("short_name", pid))
	for pid in b.get("featured_ssr", []):
		pool_names.append("%s [SSR]" % GameData.get_character(str(pid)).get("short_name", pid))
	feat_pool_lbl.text = "Vedettes de la bannière : " + (", ".join(pool_names) if not pool_names.is_empty() else "Catalogue général")

	spark_choice.clear()
	for cid in b.get("spark_choices", []):
		var ch := GameData.get_character(str(cid))
		spark_choice.add_item("[%s] %s" % [ch.get("rarity", "?"), ch.get("name", cid)])
		spark_choice.set_item_metadata(spark_choice.item_count - 1, str(cid))
	btn_spark.disabled = sp < 250 or spark_choice.item_count == 0


func _do_pull(count: int) -> void:
	if _is_pulling:
		return
	var res := GachaManager.pull(current_banner_id, count)
	if not res.get("ok", false):
		banner_desc.text = "⚠ " + str(res.get("error", "Erreur"))
		return
	_is_pulling = true
	btn_back.disabled = true
	btn_pull_1.disabled = true
	btn_pull_10.disabled = true
	btn_spark.disabled = true
	await _play_gacha_cinematic(res["results"])
	if not is_inside_tree():
		return
	present_results(res["results"])
	btn_back.disabled = false
	btn_pull_1.disabled = false
	btn_pull_10.disabled = false
	_is_pulling = false
	refresh()


func _do_spark() -> void:
	if _is_pulling or spark_choice.selected < 0:
		return
	var target_id := str(spark_choice.get_item_metadata(spark_choice.selected))
	var res := GachaManager.redeem_spark(current_banner_id, target_id)
	if res.get("ok", false):
		_is_pulling = true
		btn_back.disabled = true
		btn_pull_1.disabled = true
		btn_pull_10.disabled = true
		btn_spark.disabled = true
		await _play_gacha_cinematic(res["results"])
		if not is_inside_tree():
			return
		present_results(res["results"])
		btn_back.disabled = false
		btn_pull_1.disabled = false
		btn_pull_10.disabled = false
		_is_pulling = false
		refresh()


func _play_gacha_cinematic(results: Array) -> void:
	var best_rank := 1
	var rank_val := {"R": 1, "SR": 2, "SSR": 3, "UR": 4}
	var best_rar := "R"
	for item in results:
		var r := int(rank_val.get(item["rarity"], 1))
		if r > best_rank:
			best_rank = r
			best_rar = str(item["rarity"])

	var col: Color = RARITY_COLORS.get(best_rar, Color("#7AA2D4"))
	cine_overlay.visible = true
	cine_dial.pivot_offset = cine_dial.size * 0.5
	cine_dial.rotation = 0.0
	cine_dial.modulate = Color.WHITE
	cine_lbl.text = "03h59 — Résonance Mnésique en cours…"
	AudioManager.play_sfx("gacha_pull_start")

	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(cine_dial, "rotation", TAU * 1.5, 0.90).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(cine_dial, "modulate", col, 0.90)
	await tw.finished
	if not is_inside_tree():
		return

	AudioManager.play_sfx("gacha_shatter")
	cine_lbl.text = "✦ ÉCLAT %s RÉVÉLÉ ! ✦" % best_rar
	await get_tree().create_timer(0.42).timeout
	if not is_inside_tree():
		return
	cine_overlay.visible = false


func present_results(results: Array) -> void:
	_last_results = results
	_solo_queue.clear()
	for item in results:
		var rar: String = str(item.get("rarity", "R"))
		if bool(item.get("is_new", false)) or rar in ["SSR", "UR"] or results.size() == 1:
			_solo_queue.append(item)
	if _solo_queue.is_empty() and not results.is_empty():
		_solo_queue.append(results[0])

	if not _solo_queue.is_empty():
		_solo_idx = 0
		_show_solo_card(_solo_queue[0])
	else:
		_show_summary_grid(results)


func _show_solo_card(item: Dictionary) -> void:
	var ch := GameData.get_character(str(item["char_id"]))
	var rar: String = str(item["rarity"])
	var col: Color = RARITY_COLORS.get(rar, Color("#7AA2D4"))
	var disc_name: String = str(GameData.disciplines.get(ch.get("discipline", ""), {}).get("name", ""))

	solo_overlay.visible = true
	reveal_overlay.visible = false
	_reveal_col = col
	_reveal_fx_t = 0.0
	if is_instance_valid(_reveal_fx):
		_reveal_fx.queue_redraw()
	solo_glow.color = Color(col.r, col.g, col.b, 0.18)
	var hd_p: String = str(ch.get("assets", {}).get("hd", ""))
	if ResourceLoader.exists(hd_p):
		solo_splash.texture = load(hd_p)
	solo_splash.pivot_offset = solo_splash.size * 0.5
	solo_splash.scale = Vector2(0.92, 0.92)
	solo_splash.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(solo_splash, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(solo_splash, "modulate:a", 1.0, 0.22)

	var stars := "★★★★" if rar == "UR" else ("★★★" if rar == "SSR" else ("★★" if rar == "SR" else "★"))
	solo_rarity.text = "%s %s — %s" % [stars, rar, ("NOUVEAU PERSONNAGE !" if bool(item["is_new"]) else "DOUBLON RÉSONANCE")]
	solo_rarity.modulate = col
	solo_name.text = str(ch.get("name", item["char_id"]))
	solo_title.text = "%s  |  %s  |  %s" % [ch.get("title", ""), ch.get("faction_name", ""), disc_name]
	solo_quote.text = "« %s »" % str(ch.get("quote", "")).replace("\n", " ")
	solo_status.text = ("Rejoint immédiatement votre équipe !" if bool(item["is_new"]) else "Constellation C%d débloquée (+%d Éclats d'Argent)" % [int(item["constellation"]), int(item["bonus_shards"])])
	AudioManager.play_sfx("gacha_reveal_%s" % rar)

	btn_next_solo.text = "Suivant (%d/%d) →" % [_solo_idx + 1, _solo_queue.size()] if _solo_idx + 1 < _solo_queue.size() else "Récapitulatif →"
	btn_to_summary.visible = (_solo_queue.size() > 1 and _last_results.size() > 1)


func _advance_solo_reveal() -> void:
	_solo_idx += 1
	if _solo_idx < _solo_queue.size():
		_show_solo_card(_solo_queue[_solo_idx])
	else:
		solo_overlay.visible = false
		if _last_results.size() > 1:
			_show_summary_grid(_last_results)


func _show_summary_grid(results: Array) -> void:
	for c in reveal_grid.get_children():
		c.queue_free()
	var best_rank := 0
	var best_char := GameData.get_character(str(results[0]["char_id"]))
	var rank_val := {"R": 1, "SR": 2, "SSR": 3, "UR": 4}

	for item in results:
		var ch := GameData.get_character(str(item["char_id"]))
		var rar: String = str(item["rarity"])
		var col: Color = RARITY_COLORS.get(rar, Color("#7AA2D4"))
		if int(rank_val.get(rar, 1)) > best_rank:
			best_rank = int(rank_val.get(rar, 1))
			best_char = ch

		var frame := PanelContainer.new()
		frame.custom_minimum_size = Vector2(204, 134)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.14, 0.94)
		sb.border_color = col
		sb.border_width_left = 2; sb.border_width_top = 2; sb.border_width_right = 2; sb.border_width_bottom = 2
		sb.corner_radius_top_left = 8; sb.corner_radius_top_right = 8
		sb.corner_radius_bottom_left = 8; sb.corner_radius_bottom_right = 8
		sb.content_margin_left = 6; sb.content_margin_top = 6; sb.content_margin_right = 6; sb.content_margin_bottom = 6
		frame.add_theme_stylebox_override("panel", sb)

		var card := VBoxContainer.new()
		card.alignment = BoxContainer.ALIGNMENT_CENTER
		frame.add_child(card)

		var tex := TextureRect.new()
		tex.custom_minimum_size = Vector2(78, 78)
		tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var av: String = str(ch.get("assets", {}).get("avatar", ""))
		if ResourceLoader.exists(av):
			tex.texture = load(av)
		card.add_child(tex)

		var lbl := Label.new()
		var status := "NOUVEAU !" if bool(item["is_new"]) else "C%d (+%d Éclats)" % [int(item["constellation"]), int(item["bonus_shards"])]
		lbl.text = "[%s] %s\n%s" % [rar, ch.get("short_name", ch.get("name", "")), status]
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.add_theme_font_size_override("font_size", 12)
		lbl.modulate = col
		card.add_child(lbl)
		reveal_grid.add_child(frame)

	var best_rar: String = str(best_char.get("rarity", "R"))
	var hd_p: String = str(best_char.get("assets", {}).get("hd", ""))
	if ResourceLoader.exists(hd_p):
		reveal_hd.texture = load(hd_p)
	reveal_quote.text = "%s (%s) — « %s »" % [best_char.get("name", ""), best_rar, str(best_char.get("quote", "")).replace("\n", " ")]
	reveal_overlay.visible = true


func _open_history() -> void:
	modal_title.text = "Historique des Résonances (60 derniers tirages)"
	modal_scroll.visible = true
	modal_shop.visible = false
	var hist: Array = ProgressionManager.state.get("gacha", {}).get("history", [])
	var lines: Array[String] = []
	for h in hist:
		var ch := GameData.get_character(str(h.get("char_id", "")))
		var b_id: String = str(h.get("banner", ""))
		var b_name: String = str(GachaManager.get_banner(b_id).get("name", b_id))
		lines.append("[b][%s][/b] %s — Bannière : %s" % [h.get("rarity", "?"), ch.get("name", h.get("char_id", "")), b_name])
	modal_text.text = "\n".join(lines) if not lines.is_empty() else "Aucun tirage enregistré pour l'instant."
	info_modal.visible = true


func _open_rates() -> void:
	modal_title.text = "Taux de Drop, Pity & Constellations"
	modal_scroll.visible = true
	modal_shop.visible = false
	modal_text.text = "[b]Probabilités par Résonance :[/b]\n" \
		+ "• [color=#FFD966]UR Mythique : 0,2 %%[/color] (Garanti via Spark à 250 tirages sur la bannière)\n" \
		+ "• [color=#FFA94D]SSR : 1,8 %%[/color] (Soft Pity à partir du 65e tirage, Hard Pity garanti au 80e)\n" \
		+ "• [color=#C299FF]SR : 10,0 %%[/color] (1 SR+ garanti tous les 10 tirages)\n" \
		+ "• [color=#7AA2D4]R : 88,0 %%[/color]\n\n" \
		+ "[b]Système de Doublons & Constellations (C0 → C6) :[/b]\n" \
		+ "Chaque doublon débloque 1 nœud stellaire (jusqu'à C6) + 15 Éclats d'Argent (+60 si déjà C6).\n" \
		+ "Les 24 personnages restent viables jusqu'en Endgame grâce aux rangs d'Éveil (1→5) et aux Éclats de Mémoire."
	info_modal.visible = true


func _open_shop() -> void:
	modal_title.text = "Boutique d'Éclats d'Argent (%d disponibles)" % int(ProgressionManager.state.get("silver_shards", 0))
	modal_scroll.visible = false
	modal_shop.visible = true
	for c in modal_shop.get_children():
		c.queue_free()

	var status := Label.new()
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.text = "Convertissez vos Éclats d'Argent en Perles ou ressources."
	modal_shop.add_child(status)

	var catalog := [
		{"id": "pearls_160", "label": "160 Perles de Verre  —  30 Éclats"},
		{"id": "pearls_1600", "label": "1 600 Perles de Verre  —  250 Éclats"},
		{"id": "ink_40", "label": "40 Encre Mnésique  —  15 Éclats"},
		{"id": "rare_memory", "label": "Forger 1 Éclat de Mémoire Rare  —  40 Éclats"},
	]
	for item in catalog:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 44)
		btn.text = item["label"]
		var iid: String = str(item["id"])
		btn.pressed.connect(func():
			var res := ProgressionManager.buy_shop_item(iid)
			if res.get("ok", false):
				AudioManager.play_sfx("ui_confirm")
				status.text = str(res.get("msg", "Achat effectué !"))
				status.modulate = Color("#7CE89B")
				modal_title.text = "Boutique d'Éclats d'Argent (%d disponibles)" % int(ProgressionManager.state.get("silver_shards", 0))
			else:
				AudioManager.play_sfx("ui_click")
				status.text = str(res.get("error", "Échec"))
				status.modulate = Color("#FF8080")
		)
		modal_shop.add_child(btn)
	info_modal.visible = true


func _draw_reveal_fx() -> void:
	if _reveal_fx == null or not solo_overlay.visible:
		return
	var sz := _reveal_fx.size
	if sz.x <= 4.0:
		return
	var center := Vector2(sz.x * 0.26, sz.y * 0.50)
	var ray_count := 10
	for i in range(ray_count):
		var a0 := float(i) * (TAU / float(ray_count)) + _reveal_fx_t * 0.28
		var a1 := a0 + 0.16
		var r := sz.x * 0.65
		var poly := PackedVector2Array([
			center,
			center + Vector2(cos(a0), sin(a0)) * r,
			center + Vector2(cos(a1), sin(a1)) * r,
		])
		var rc := Color(_reveal_col.r, _reveal_col.g, _reveal_col.b, 0.11 if i % 2 == 0 else 0.05)
		var rc0 := Color(_reveal_col.r, _reveal_col.g, _reveal_col.b, 0.0)
		_reveal_fx.draw_polygon(poly, PackedColorArray([rc, rc0, rc0]))
	_reveal_fx.draw_arc(center, 220.0 + sin(_reveal_fx_t * 2.0) * 10.0, 0.0, TAU, 48, Color(_reveal_col.r, _reveal_col.g, _reveal_col.b, 0.45), 2.5, true)
	_reveal_fx.draw_arc(center, 260.0, 0.0, TAU, 48, Color(1.0, 0.96, 0.85, 0.22), 1.5, true)
	for m in range(22):
		var fm := float(m)
		var ma := fm * (TAU / 22.0) + _reveal_fx_t * (0.22 + 0.04 * float(m % 3))
		var dist := 150.0 + float((m % 4) * 48) + sin(_reveal_fx_t * 1.8 + fm) * 16.0
		var mp := center + Vector2(cos(ma), sin(ma)) * dist
		var alpha := 0.35 + 0.35 * sin(_reveal_fx_t * 3.0 + fm)
		_reveal_fx.draw_circle(mp, 2.5 if m % 2 == 0 else 1.8, Color(_reveal_col.r, _reveal_col.g, _reveal_col.b, alpha))
