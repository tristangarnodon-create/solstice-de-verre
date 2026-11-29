# DEV_STATE — Solstice de Verre (V9.0 Gold Master Polish — TERMINÉ)

> Édition **Solstice de Verre V9.0 Gold Master Polish** terminée, auditée sur GPU (`16/16` captures `screens_v9/`), testée (`19/19` scènes, `ALL_V9_QA_TESTS_PASSED`, **0 fuite audio/ObjectDB** en `--verbose`) et exportée sur Windows, Android et iOS.

## Avancement V9.0 (Finition Technique, Accessibilité Manette & Thème Doré)
- [x] **V9-1 Raffinement Relique R0–R5, D-Pad & Arrêt Audio Propre** — Déblocage automatique des paliers de raffinement de relique (`relic_refine` `R0→R5` aux niveaux `8/16/24/32/40`) dans `ProgressionManager.upgrade_relic()`, exposition explicite de `relic_refine` et `relic_sig_bonus` dans `get_effective_stats()`, affichage `R0..R5 (+15 %..+30 % Comp/Ult)` et repère `★R1..R5` dans `RosterScreen`, mappage complet des touches D-Pad (`button_index` `13/11/14/12`) sur `switch_1..4` dans `project.godot` + documentation dans `SettingsScreen`, et méthode `AudioManager.stop_all()` + garde headless & `_notification()` supprimant totalement les fuites `AudioStreamOggVorbis` à l'extinction.
- [x] **V9-2 Enrichissement du Thème `theme_solstice.tres`** — Extension à 10 sous-ressources `StyleBoxFlat` (`load_steps=11`) ajoutant les styles dorés `Button/styles/focus`, `ProgressBar/styles/background`, et l'habillage complet `TabContainer/*` (`tab_selected`, `tab_unselected`, `tab_hovered`, `panel`, couleurs de police sélectionnée/non sélectionnée).
- [x] **V9-3 / V9-4 QA V9.0, Audit GPU & Livraison** — Suite `tests/run_headless_tests.gd` enrichie (raffinement relique `R0→R1`, D-Pad `InputMap`, validation croisée intégrale des chapitres `story_acts` -> `districts`/`bosses`/`enemies`/`characters`, `Scènes vérifiées V9.0: 19/19`, `ALL_V9_QA_TESTS_PASSED`, `QA_EXIT=0`), audit visuel **16 captures GPU** (`screens_v9/`, `ALL_V9_SCREENSHOTS_CAPTURED`), re-builds Windows / Android / iOS vérifiés & push GitHub.

## Avancement V8.0 (Base Complétée)
- [x] **V8-1 24/24 Passifs Personnages & Reliques Signatures** — Câblage complet des 9 derniers passifs (`seraphine`, `eliott`, `isolde`, `noemi`, `maelis`, `viktorien`, `malachie`, `yuna`, `dante`) + ajustements exacts (`veronica` +30 %, `eleonore` +20 %), passif d'Affinité Relique Signature (`+15 %` + `3 %/raffinement` en Compétence/Ultime), protection des Diurnes par Noémi (`FrozenDiurne.gd`), et récompenses échelonnées par Boss Rush (`reward_pearls` 320→1200 + 150 bonus amélioration de rang).
- [x] **V8-2 Équilibrage Faille, Plein Écran, Import Sécurisé & Tactile** — Limitation du Sanctuaire de Soin dans `RiftRoguelite` aux paliers multiples de 3 + rotation des 8 Boss, mode Plein Écran PC (`SaveManager.apply_display_mode` + `BtnFullscreen`), `ProgressionManager.import_state()` avec migration, support tactile direct sur les alliés du Refuge (`LivingHub`), et réinitialisation anti-blocage du joystick (`TouchControls`) + `fit_to_longest_item = false` dans `RosterScreen`.
- [x] **V8-3 / V8-4 QA V8.0, Audit GPU & Livraison** — Suite `tests/run_headless_tests.gd` (`Scènes vérifiées V8.0: 19/19`, `ALL_V8_QA_TESTS_PASSED`), audit visuel **16 captures GPU** (`ALL_V8_SCREENSHOTS_CAPTURED`), re-builds Windows / Android / iOS vérifiés & push GitHub.

## Avancement V7.0 (Base Complétée)
- [x] **V7-1 Rendu 32-Bit Relief & 8 Boss Uniques** — Passe d'éclairage normal-map 2D (`apply_relief_lighting`, spéculaire Blinn-Phong + micro-tramage Bayer) sur les 6 cartes (`_day`/`_white`), correction du quai/bancs/verrières de `quai_13` (`grande_verriere_*.png` intacts), et refonte des 3 boss souverains (`dissonance_quai`, `pere_malachie`, `cassien_vane`) offrant désormais 8 silhouettes 112×112 distinctes.
- [x] **V7-2 Sécurité Sauvegarde, Interaction Tactile, Audio & UI** — Modale de confirmation avant écrasement de sauvegarde (`TitleScreen`), bouton tactile/souris contextuel `BtnInteract` dans `DistrictMap`, nettoyage propre des tweens & effets bus dans `AudioManager._exit_tree()`, titres d'onglets français accentués (`Val-d'Orphée`, `Factions & Lois`, `Mémoires`) et indicateurs de buffs/débuffs (`DÉF -20%`, `Bouclier`, `ATQ+`, `Hâte`, `Crit+`) en combat.
- [x] **V7-3 / V7-4 QA V7.0, Audit GPU & Livraison** — Suite `tests/run_headless_tests.gd` (`Scènes vérifiées V7.0: 19/19`, `ALL_V7_QA_TESTS_PASSED`), audit visuel **16 captures GPU** (`ALL_V7_SCREENSHOTS_CAPTURED`), re-builds Windows / Android / iOS vérifiés & push GitHub.

## Avancement V6.0 (Base Complétée)
- [x] **V6-1 Combat, Réactions & Retry** — Clés canoniques des 10 Réactions Mnésiques normalisées (`GameData.get_reaction` / `ProgressionManager` / `ArchivesScreen` `[✓]`), projectiles équipés du vrai calcul d'impact sur cible (`is_boss` pour Véronica & Éléonore, gain d'énergie sur impact réel uniquement, `burst_shatter` sur posture), et bouton **↻ Rejouer le combat** dans `CombatArena`.
- [x] **V6-2 Progression Complète & Correctifs** — Câblage intégral des **8 Sets d'Éclats de Mémoire (2p & 4p)** dans `ProgressionManager.get_effective_stats()` et `PlayerController.gd`, boutons **♛ Chef d'Équipe**, **Amél.** et **Retirer** par emplacement d'éclat dans `RosterScreen`, respect du drapeau `white_hour` par chapitre dans `GameRoot.gd`, préservation de la chance UR sur la 80e pity & garde `count > 0` dans `GachaManager.gd`.
- [x] **V6-3 / V6-4 QA V6.0, Audit GPU & Livraison** — Suite `tests/run_headless_tests.gd` (`Scènes vérifiées V6.0: 19/19`, `ALL_V6_QA_TESTS_PASSED`), audit visuel **16 captures GPU** (`ALL_V6_SCREENSHOTS_CAPTURED`), re-builds Windows / Android / iOS vérifiés & push GitHub.

## Avancement V5.0 (Base Complétée)
- [x] **Phase V5-1** — Renaissance architecturale pixel art des 6 cartes (`640×360` `_day`/`_white`) & 4 props (`ghost_tram`, `memory_chest`, `diurne_frozen`, `quest_portal`)
- [x] **Phase V5-2** — Refonte spritesheets 32-bit des 24 chibis (`64×64`), 6 ennemis & 8 boss (`112×112`)
- [x] **Phase V5-3** — Shader temps réel Heure Blanche, vie ambiante du Refuge/Quartiers & jus combat AAA
- [x] **Phase V5-4** — Immersion narrative (`DialogueOverlay`) & Révélation Gacha radieuse
- [x] **Phase V5-5** — QA V5.0 (`ALL_V5_QA_TESTS_PASSED`, **19/19 scènes**), Audit visuel **15 captures GPU**, Correctifs Endgame & Re-builds Windows / Android / iOS vérifiés + Push final

## Avancement V4.0 (Base Complétée)
- [x] **Phase V4-1** — Saut artistique pixel art 32-bit haute densité (bruit FBM organique sur les 6 cartes `640×360`, ombres d'occlusion ambiante, reflets vitraux, nouvelle skyline gothique `title_bg.png`, ombrage directionnel sculpté sur les 24 chibis `64×64` et 8 boss `112×112`)
- [x] **Phase V4-2** — Maîtrise combat AAA-indie (Parade Parfaite réflective de projectiles, protection des Diurnes, Relais Mnésique QTE, Horlogerie freeze, 5 VFX d'Ultimes uniques par Discipline, jauge de dégâts différés Boss, suivi des statistiques)
- [x] **Phase V4-3** — Carnet de Veille (20 Hauts Faits/Missions), 100 % Bible d'Univers dans `ArchivesScreen` (onglets `Chronologie` & `Factions & Lois` + compteur Réactions), Exploration Quartiers avec Mini-Carte radar & Stèles des lieux clés
- [x] **Phase V4-4** — Refonte Studio Campagne illustrée 4 Actes, Options enrichies + Joystick tactile dessiné, décors `BossRush`/`RiftRoguelite`, transitions fondues + FPS + nettoyage `AudioManager`
- [x] **Phase V4-5** — Import complet, Suite QA V4.0 (`ALL_V4_QA_TESTS_PASSED`, **19/19 scènes**), Audit visuel de **12 captures GPU réelles**, Re-builds Windows / Android / iOS vérifiés & Push GitHub final

## Livrables Compilés Locaux (V9.0 Gold Master Polish)
- **Windows** : `builds/windows/SolsticeDeVerre.exe` (161,55 Mo — `WIN_SMOKE_EXIT=0`)
- **Android** : `builds/android/SolsticeDeVerre.apk` (106,90 Mo — `arm64-v8a` + `armeabi-v7a`, `APK_VALID=True`)
- **iOS** : `builds/ios/SolsticeDeVerre.xcodeproj/project.pbxproj` + `SolsticeDeVerre.pck` (57,26 Mo) & pipeline GitHub Actions `.github/workflows/build_ios.yml`
