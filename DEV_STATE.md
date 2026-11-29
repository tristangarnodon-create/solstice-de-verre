# DEV_STATE — Solstice de Verre (V6.0 Gameplay, Systems & Polish — TERMINÉ)

> Édition **Solstice de Verre V6.0 Gameplay, Systems & Polish** terminée, testée (`19/19` scènes, `ALL_V6_QA_TESTS_PASSED`), auditée sur GPU (`16/16` captures) et exportée sur Windows, Android et iOS.

## Avancement V6.0 (Gameplay, Systèmes & Ergonomie)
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

## Livrables Compilés Locaux (V6.0 Gameplay, Systems & Polish)
- **Windows** : `builds/windows/SolsticeDeVerre.exe` (160,64 Mo — `WIN_SMOKE_EXIT=0`)
- **Android** : `builds/android/SolsticeDeVerre.apk` (105,99 Mo — `arm64-v8a`, manifeste et assets vérifiés)
- **iOS** : `builds/ios/SolsticeDeVerre.xcodeproj/project.pbxproj` + pipeline GitHub Actions `.github/workflows/build_ios.yml`
