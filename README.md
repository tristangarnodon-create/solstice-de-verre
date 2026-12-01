# Solstice de Verre

**Solstice de Verre** est un Action-RPG 2D / Gacha narratif en Pixel Art HD développé sous **Godot 4.7.2**, se déroulant dans la cité vitrée de **Val-d'Orphée**. Conçu comme une application native autonome (**Windows Desktop**, **Android APK**, **iOS Xcode**), le jeu allie combat nerveux à esquive/parade parfaite, synergies élémentaires entre cinq Disciplines et campagne scénarisée sur quatre Actes.

---

## Contenu & Systèmes de Jeu

- **24 Personnages Jouables** répartis sur **5 Factions** (*Ordre des Archivistes du Silence*, *Les Éphémères (Résistance de l'Aube)*, *La Cour de l'Éclipse*, *Le Conclave des Horlogers*, *Les Égarés & Rémanences Éveillées*), avec illustrations HD, portraits évolutifs, spritesheets animés (6×7) et doublage/timbre vocal synthétisé.
- **5 Disciplines & 10 Réactions Mnésiques** :
  - *La Reliure*, *La Dissonance*, *La Transmutation*, *L'Horlogerie*, *L'Écho Pur*.
  - Combiner deux Disciplines déclenche l'une des **10 Réactions Mnésiques** (*Couture Brisée*, *Reliure d'Or*, *Page Figée*, *Suture d'Âme*, *Verre Noir en Fusion*, *Décalage Brutal*, *Hurlement du Quai 13*, *Alchimie Chronique*, *Larmes de Kintsugi*, *63e Minute*) avec effets tactiques et multiplicateurs dédiés.
- **Progression & Construction d'Équipe** :
  - Équipe de 4 personnages en relais temps réel, gestion de 3 **Carburants Mnésiques** (*Éclats*, *Combustion*, *Extraction*) avec jauge de Surchauffe / Contrecoup.
  - **Constellations C0–C6**, **Reliques signatures** raffinables de **R0 à R5** et **8 Sets de Mémoires** (bonus 2 pièces / 4 pièces).
- **Campagne & Endgame** :
  - **4 Actes narratifs (16 chapitres)** à choix de dialogues, exploration libre dans **6 quartiers** (cycle Jour / *Heure Blanche*), **8 Boss uniques**, **20 Missions**, **Faille de la 63e Minute (Roguelite infini)** et **Boutique d'Éclats**.
  - **Refuge Vivant & Affinité** : déambulation, mini-jeu d'harmonisation, dialogues d'affinité, graphe relationnel biparti dans les **Archives**.
  - **Invocation Gacha transparente** : UR Mythique `0,2 %` (**Spark à 250 points**), SSR `1,8 %` (Soft Pity `65` / Hard Pity `80`), SR `10 %` (garanti tous les `10` tirages), R `88 %`, avec historique consultable.

---

## Contrôles

| Action | Clavier / Souris | Manette | Tactile (Mobile / Forcé) |
| :--- | :--- | :--- | :--- |
| Déplacement | `Z Q S D` / Flèches | Stick Gauche | Joystick virtuel gauche |
| Attaque normale | `J` / Clic Gauche | `X` (Carré) | Bouton Attaque |
| Compétence Mnésique | `E` | `Y` (Triangle) | Bouton Compétence |
| Ultime | `Q` | `A` (Croix) | Bouton Ultime |
| Esquive Parfaite | `Maj` / `Espace` | `B` (Rond) | Bouton Esquive |
| Parade Parfaite | `K` / Clic Droit | `LB` | Bouton Parade |
| Changer de Carburant | `R` | `RB` | Bouton Carburant |
| Relais Équipe (1–4) | `1` `2` `3` `4` | D-Pad (Haut/Bas/G/D) | Cartes Équipe |
| Interagir / Pause | `F` / `Échap` | `A` / `Start` | Bouton Contextuel / Pause |

---

## Assurance Qualité & Captures GPU

Prérequis locaux : **Godot 4.7.2** (`Godot_v4.7.2-stable_win64_console.exe`).

```powershell
# 1. Réimporter les ressources du projet
A:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --import

# 2. Exécuter la suite complète de tests QA (19 scènes, stress-test combat 24 héros, zéro fuite)
A:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --verbose --script tests/run_headless_tests.gd

# 3. Générer les 18 captures GPU réelles (sans --headless)
A:\godot\Godot_v4.7.2-stable_win64_console.exe --script tests/capture_screenshots.gd
```

---

## Exports Natifs (Windows, Android, iOS)

> **100 % natif** : aucune cible Web/Navigateur n'est distribuée.

### Windows Desktop (`.exe`)
```powershell
A:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --export-release "Windows Desktop" "builds/windows/SolsticeDeVerre.exe"
builds\windows\SolsticeDeVerre.exe --headless --quit-after 3
```

### Android (`.apk`)
Nécessite **JDK** (`JAVA_HOME`) et les templates d'export Android Godot 4.7.2 :
```powershell
$env:JAVA_HOME = 'A:\jdk'
$env:PATH = "A:\jdk\bin;$env:PATH"
A:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --export-debug "Android" "builds/android/SolsticeDeVerre.apk"
```

### iOS (`.xcodeproj` + `.pck` & CI macOS)
```powershell
A:\godot\Godot_v4.7.2-stable_win64_console.exe --headless --export-pack "iOS" "builds/ios/SolsticeDeVerre.pck"
```
La compilation et l'empaquetage `.ipa` sur macOS sont configurés via le workflow GitHub Actions [`.github/workflows/build_ios.yml`](.github/workflows/build_ios.yml).

---

## Architecture d'Extensions DLC Externes (`.pck`)

Au démarrage (`GameData._mount_external_dlc_packs`), le jeu scanne automatiquement le dossier `user://dlc/` par ordre alphabétique, monte tout pack `.pck` trouvé via `ProjectSettings.load_resource_pack(pck, false)` et fusionne les surcharges JSON (`characters`, `banners`, `acts`, `bosses`) sans modifier les fichiers de base. La liste des extensions actives est affichée en direct dans l'écran **Paramètres**.
