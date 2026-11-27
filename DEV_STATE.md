# DEV_STATE — Solstice de Verre (Reprise sans perte)

> **Instruction de reprise après reset du quota** : Lire ce fichier en premier. Reprendre exactement à la section **Prochaine Action Exacte**. Tous les générateurs (`tools/*.py`) sont idempotents.

## Outils Vérifiés
- **Godot 4.7.2 Console** : `A:\godot\Godot_v4.7.2-stable_win64_console.exe`
- **Godot 4.7.2 GUI** : `A:\godot\Godot_v4.7.2-stable_win64.exe`
- **Templates Export** : `%APPDATA%\Godot\export_templates\4.7.2.stable\`
- **OpenJDK 17** : `A:\jdk`
- **Android SDK / NDK** : `A:\pasteque\.tools\android\sdk`
- **Python 3** : `C:\Python315\python.exe` (PIL, NumPy)
- **FFmpeg** : `C:\Users\trist\AppData\Local\Microsoft\WinGet\Packages\Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe\ffmpeg-9.1-full_build\bin\ffmpeg.exe`
- **GitHub Remote** : `https://github.com/tristangarnodon-create/solstice-de-verre.git`

## Avancement des Phases
- [x] Phase 0 — Initialisation projet, export templates, Git & vérification Godot headless
- [ ] Phase 1 — Pipeline Data-Driven (`data/*.json` : 24 persos, bannières, lore, histoire, endgame)
- [ ] Phase 2 — Pipeline Visuel (HD + découpe portraits + pixel art chibi 40×48 + décors/VFX/UI)
- [ ] Phase 3 — Pipeline Audio Studio (OST bouclable + SFX + 24 timbres vocaux en `.ogg`)
- [ ] Phase 4 — Autoloads cœur (`GameData`, `SaveManager`, `AudioManager`, `InputManager`, `GachaManager`, `ProgressionManager`) + tests headless
- [ ] Phase 5 — Moteur Action-RPG 2D, combat skill-based, 5 Disciplines, 3 Carburants, 8 Boss, 6 Quartiers
- [ ] Phase 6 — Dialogue non-passable interactif, 4 Actes, 24 Chapitres d'Affinité, Hub vivant, Archives
- [ ] Phase 7 — Écran Gacha, Roster/Constellations/Reliques, Faille 63e Minute, Boss Rush S/SS/SSS
- [ ] Phase 8 — Polish, Audit QA complet, Builds Windows `.exe`, Android `.apk`, Xcode iOS & CI GitHub Actions

## Prochaine Action Exacte
Exécuter la Phase 1 (`tools/build_game_data.py`) pour extraire tout le lore de `univers/` et produire les 8 fichiers JSON dans `data/`.
