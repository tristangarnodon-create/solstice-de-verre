#!/usr/bin/env python3
"""
Générateur data-driven complet pour Solstice de Verre.
Lit le lore officiel dans ../univers/ et génère les 8 JSON maîtres dans data/.
"""
import json
import os
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
UNIVERSE_DIR = ROOT.parent / "univers"
CHARS_DIR = UNIVERSE_DIR / "personnages"
DATA_DIR = ROOT / "data"
DATA_DIR.mkdir(parents=True, exist_ok=True)

# Configuration canonique des 24 personnages (Pyramide R/SR/SSR/UR, Factions, Disciplines, Kits)
CHAR_META = {
    1:  {"id": "seraphine", "rarity": "SSR", "faction": "archivistes", "discipline": "reliure", "role": "Duelist", "range": "melee", "starter": True,
         "hp": 1180, "atk": 148, "def": 92, "spd": 1.12,
         "combo": ("Estoc d'Argent", "Enchaînement vif de rapière-aiguille qui tisse une marque de Reliure au 3e coup."),
         "skill": ("Point de Suture", "Projette 3 fils d'argent qui lient les ennemis proches et les attirent vers le centre.", 1.9, 5.0),
         "ult": ("Oratorio du Fil d'Orphée", "Déploie une cage géométrique de fils argentés qui suture l'espace et inflige de lourds dégâts en zone.", 4.6, 100),
         "passive": ("Mémoire Cousue", "Les Réactions de Reliure augmentent l'ATQ de l'équipe de 18% pendant 8s.")},
    2:  {"id": "cassien", "rarity": "UR", "faction": "archivistes", "discipline": "reliure", "role": "Controller", "range": "mid", "starter": False,
         "hp": 1420, "atk": 165, "def": 122, "spd": 1.00,
         "combo": ("Sentence d'Ébène", "Coups solennels du Sceptre-Sablier créant des ondes de sable doré.", ),
         "skill": ("Sablier Inversé", "Fige brièvement une zone au sol dans un sceau d'archives, ralentissant les ennemis de 50%.", 2.1, 6.0),
         "ult": ("Décret de la Nef Silencieuse", "Scelle l'arène entière dans un grimoire d'ivoire géant, écrasant les Dissonances tout en restaurant la posture alliée.", 5.2, 100),
         "passive": ("Fardeau du Conservateur", "Absorbe 15% des dégâts subis par les alliés tant que ses PV dépassent 40%.")},
    3:  {"id": "eliott", "rarity": "SR", "faction": "archivistes", "discipline": "reliure", "role": "Support", "range": "mid", "starter": False,
         "hp": 1120, "atk": 128, "def": 96, "spd": 1.06,
         "combo": ("Sonate d'Archet", "Lames sonores projetées en arcs élégants à moyenne portée."),
         "skill": ("Nocturne IV — Accord Majeur", "Joue une harmonique qui soigne l'allié actif et renforce sa fenêtre de parade.", 1.5, 6.5),
         "ult": ("Requiem des Mains de Porcelaine", "Libère un concerto de cordes argentées qui purifie le Contrecoup actif et régénère toute l'équipe.", 3.6, 100),
         "passive": ("Dévotion Silencieuse", "Après une parade parfaite, offre un bouclier mnésique de 14% PV max au personnage entrant.")},
    4:  {"id": "isolde", "rarity": "SR", "faction": "archivistes", "discipline": "reliure", "role": "Striker", "range": "melee", "starter": False,
         "hp": 1060, "atk": 152, "def": 86, "spd": 1.15,
         "combo": ("Taille de Velours", "Coups tranchants larges des Ciseaux du Censeur à cadence élevée."),
         "skill": ("Censure Net", "Tranche en croix vers l'avant, appliquant Saignement Mnésique et brisant les boucliers.", 2.2, 5.5),
         "ult": ("Verdict de l'Inquisitrice", "Referme deux lames spectrales géantes sur la cible principale avec un taux critique garanti contre les ennemis affaiblis.", 4.4, 100),
         "passive": ("Zèle Impitoyable", "+25% dégâts critiques contre les ennemis portant une marque de Réaction.")},
    5:  {"id": "noemi", "rarity": "R", "faction": "archivistes", "discipline": "reliure", "role": "Support", "range": "ranged", "starter": False,
         "hp": 1080, "atk": 114, "def": 90, "spd": 1.05,
         "combo": ("Étincelles d'Opaline", "Projectiles lumineux tirés depuis sa lanterne-encensoir."),
         "skill": ("Flamme de Digue", "Pose une lanterne au sol qui éclaire la zone, repousse les ombres et soigne périodiquement.", 1.4, 7.0),
         "ult": ("Veillée des Cent Phares", "Inonde l'arène d'une lumière chaude qui protège les Diurnes figés et réduit le Contrecoup de 40%.", 3.2, 100),
         "passive": ("Courage Candide", "Les Diurnes proches de Noémi subissent 35% de dégâts en moins.")},
    6:  {"id": "kaelen", "rarity": "SSR", "faction": "ephemeres", "discipline": "dissonance", "role": "Duelist", "range": "melee", "starter": False,
         "hp": 1220, "atk": 162, "def": 84, "spd": 1.14,
         "combo": ("Fauchage de Cendre", "Grands arcs de Faux-Pendule laissant des traînées incandescentes."),
         "skill": ("Entaille de Minuit", "Bondit en avant et fend la garde adverse d'une onde de cendre rouge.", 2.3, 5.0),
         "ult": ("Embrasement du Déserteur", "Consomme de la surcharge pour déclencher trois fauchages circulaires dévastateurs.", 4.9, 100),
         "passive": ("Cœur de Braise", "Sous Combustion Propre, gagne +20% Vitesse d'attaque et +15% Taux Critique.")},
    7:  {"id": "lyra", "rarity": "SR", "faction": "ephemeres", "discipline": "dissonance", "role": "Striker", "range": "mid", "starter": False,
         "hp": 1020, "atk": 149, "def": 78, "spd": 1.22,
         "combo": ("Danse des Éventails", "Coups ultra-rapides mêlant dagues et rubans de soie vermillon."),
         "skill": ("Toile Écarlate", "Lance ses éventails en boomerang, attirant les cibles légères et appliquant Dissonance.", 1.95, 4.5),
         "ult": ("Rideau du Théâtre Rouge", "Tisse une tempête de soie et de lames autour d'elle tout en devenant brièvement intouchable.", 4.3, 100),
         "passive": ("Pas d'Ombre", "L'Esquive Parfaite réduit immédiatement le cooldown de sa Compétence de 2,5s.")},
    8:  {"id": "darius", "rarity": "SR", "faction": "ephemeres", "discipline": "dissonance", "role": "Support", "range": "melee", "starter": False,
         "hp": 1280, "atk": 124, "def": 104, "spd": 1.00,
         "combo": ("Scalpel Chirurgical", "Coups précis aux points vitaux avec gantelets-scalpels."),
         "skill": ("Sérum d'Oubli", "Brise une fiole de soin d'urgence, restaurant des PV et dissipant les malus.", 1.6, 6.5),
         "ult": ("Protocole de la Lanternerie", "Déploie un champ d'injection mnésique qui soigne massivement et confère une immunité brève au Contrecoup.", 3.5, 100),
         "passive": ("Serment de Pont-Brisé", "Lorsqu'un allié tombe sous 30% PV, lui restaure automatiquement 15% PV (CD 25s).")},
    9:  {"id": "soren", "rarity": "R", "faction": "ephemeres", "discipline": "dissonance", "role": "Vanguard", "range": "melee", "starter": False,
         "hp": 1460, "atk": 112, "def": 134, "spd": 0.94,
         "combo": ("Heurt de Miroir", "Frappes lourdes d'égide qui repoussent les assaillants."),
         "skill": ("Rempart Fracturé", "Plante son bouclier-miroir, absorbant les coups et renvoyant 45% des dégâts bloqués.", 1.7, 6.0),
         "ult": ("Égide des Jumeaux", "Érige un mur cristallin protégeant alliés et Diurnes figés pendant 8s.", 3.3, 100),
         "passive": ("Lien Gémellaire", "Si Maelis est dans l'équipe, +20% DÉF et +15% ATQ pour les deux jumeaux.")},
    10: {"id": "maelis", "rarity": "R", "faction": "ephemeres", "discipline": "dissonance", "role": "Striker", "range": "ranged", "starter": False,
         "hp": 980, "atk": 138, "def": 74, "spd": 1.08,
         "combo": ("Flèches de Cristal", "Salve musicale tirée à distance depuis sa harpe-arc d'or."),
         "skill": ("Note Tendue", "Décoche une corde vibrante qui perce plusieurs ennemis en ligne droite.", 2.0, 5.0),
         "ult": ("Aria de Rupture", "Fait pleuvoir douze cordes dorées cristallines qui explosent à l'impact.", 4.0, 100),
         "passive": ("Écho du Frère", "Gagne +18% dégâts à distance lorsque protégée par un bouclier.")},
    11: {"id": "aurelia", "rarity": "UR", "faction": "cour", "discipline": "transmutation", "role": "Controller", "range": "mid", "starter": False,
         "hp": 1240, "atk": 172, "def": 98, "spd": 1.10,
         "combo": ("Estoc Valserose", "Coups d'ombrelle-rapière suivis d'éventails de pétales de verre pourpre."),
         "skill": ("Cristallisation des Larmes", "Transforme l'air autour des ennemis en épines de cristal doré qui les immobilisent.", 2.35, 6.0),
         "ult": ("Reflet du Pavillon Brisé", "Invoque une galerie de miroirs géants qui dupliquent toutes les attaques et déclenchent une pluie d'or meurtrière.", 5.4, 100),
         "passive": ("Souveraine Impitoyable", "Chaque Réaction de Transmutation confère 12% Dégâts Élémentaires cumulables 3 fois.")},
    12: {"id": "julien", "rarity": "SR", "faction": "cour", "discipline": "transmutation", "role": "Striker", "range": "ranged", "starter": False,
         "hp": 1010, "atk": 154, "def": 80, "spd": 1.16,
         "combo": ("Donne Dorée", "Lance des éventails de Cartes-Lames tranchantes à longue distance."),
         "skill": ("Enchère Truquée", "Jette 5 cartes explosives en cône ; chaque coup critique vole de l'énergie d'Ultime.", 2.05, 5.0),
         "ult": ("Adjugé au Néant", "Fait pleuvoir un jeu complet de lames de verre doré sur l'ennemi le plus fort.", 4.35, 100),
         "passive": ("Sourire d'Or", "+15% Taux Critique de base pour l'utilisateur.")},
    13: {"id": "viktorien", "rarity": "SSR", "faction": "cour", "discipline": "transmutation", "role": "Vanguard", "range": "melee", "starter": False,
         "hp": 1620, "atk": 156, "def": 138, "spd": 0.90,
         "combo": ("Fracassement d'Obsidienne", "Coups écrasants de l'espadon *Glas* à large rayon d'impact."),
         "skill": ("Poids du Dock", "Écrase le sol avec Glas, générant une onde de choc et réduisant l'ATQ ennemie de 20%.", 2.25, 6.0),
         "ult": ("Sentence d'Obsidienne", "Charge lourde suivie d'un coup descendant titanesque qui brise instantanément la posture des boss.", 4.8, 100),
         "passive": ("Peau de Fer et de Givre", "Résistance accrue à l'interruption ; gagne +30% ATQ lorsqu'il bloque ou encaisse.")},
    14: {"id": "celeste", "rarity": "SR", "faction": "cour", "discipline": "transmutation", "role": "Duelist", "range": "mid", "starter": False,
         "hp": 1030, "atk": 145, "def": 82, "spd": 1.18,
         "combo": ("Valse Enchaînée", "Acrobaties de pointes et fouets de chaînes dorées à portée intermédiaire."),
         "skill": ("Entrave de Vitrine", "Projette ses chaînes pour attirer et étourdir brièvement une cible.", 1.9, 5.5),
         "ult": ("Rupture de la Poupée", "Brise ses chaînes dorées dans une explosion radiale kintsugi, augmentant sa vitesse de 30%.", 4.25, 100),
         "passive": ("Fissure Dorée", "Sous 50% PV, inflige +28% de dégâts grâce à l'éveil kintsugi.")},
    15: {"id": "malachie", "rarity": "R", "faction": "cour", "discipline": "transmutation", "role": "Controller", "range": "mid", "starter": False,
         "hp": 1150, "atk": 122, "def": 94, "spd": 0.98,
         "combo": ("Balancier de l'Encensoir", "Frappes rotatives à l'encensoir-fléau laissant des nuages d'encens violet."),
         "skill": ("Absolution Amère", "Crée un brouillard d'encens qui inflige des dégâts continus et draine légèrement la cible.", 1.65, 6.0),
         "ult": ("Liturgie de l'Ombre", "Frappe le sol du chapelet de verre, réduisant la DÉF des ennemis de 25% pendant 10s.", 3.6, 100),
         "passive": ("Confesseur", "Augmente de 20% la durée des affaiblissements appliqués aux ennemis.")},
    16: {"id": "alaric", "rarity": "UR", "faction": "horlogers", "discipline": "horlogerie", "role": "Controller", "range": "ranged", "starter": False,
         "hp": 1260, "atk": 168, "def": 108, "spd": 1.02,
         "combo": ("Orbes du Méridien", "Projette des arcs de laiton et des cadrans lumineux guidés."),
         "skill": ("Paradoxe de Six Secondes", "Pose un champ d'engrenages qui fige les projectiles ennemis et accélère les alliés.", 2.15, 6.5),
         "ult": ("Grand Astrolabe Zéro", "Alignement céleste mécanique qui ralentit le temps de toute la carte de 60% et déclenche une pluie d'engrenages dorés.", 5.1, 100),
         "passive": ("Ouïe Absolue", "Élargit de +0,06s la fenêtre d'Esquive et de Parade Parfaites pour toute l'équipe.")},
    17: {"id": "eleonore", "rarity": "SR", "faction": "horlogers", "discipline": "horlogerie", "role": "Duelist", "range": "melee", "starter": False,
         "hp": 1100, "atk": 146, "def": 88, "spd": 1.16,
         "combo": ("Tracé du Compas", "Coups d'estoc et cercles précis du Compas-Épée laissant des lignes cyan."),
         "skill": ("Triangulation", "Téléportation courte vers l'ennemi marqué avec coup critique de percée.", 2.1, 5.0),
         "ult": ("Cartographie de Faille", "Trace un pentagramme cyan sous l'ennemi qui explose en trois ondes temporelles.", 4.3, 100),
         "passive": ("Lectrice d'Anomalies", "+20% dégâts contre les Boss et Élites.")},
    18: {"id": "alba", "rarity": "SSR", "faction": "horlogers", "discipline": "horlogerie", "role": "Striker", "range": "melee", "starter": False,
         "hp": 1210, "atk": 164, "def": 100, "spd": 1.15,
         "combo": ("Harmonique Cristalline", "Coups purs et fluides de la Lame-Diapason émettant des ondes sonores."),
         "skill": ("Résonance du Cœur Ambré", "Charge sa lame d'énergie dorée et libère une onde tranchante à haute fréquence.", 2.35, 5.0),
         "ult": ("Battement d'Une Seconde", "Surpasse sa limite mécanique dans une danse lumineuse fulgurante, infligeant 7 frappes critiques.", 5.0, 100),
         "passive": ("Âme Artificielle", "Immunisée au premier Contrecoup de chaque combat et +18% recharge d'Ultime.")},
    19: {"id": "hadrien", "rarity": "SR", "faction": "horlogers", "discipline": "horlogerie", "role": "Striker", "range": "mid", "starter": False,
         "hp": 1040, "atk": 155, "def": 84, "spd": 1.12,
         "combo": ("Aiguilles Jumelles", "Frappes doubles croisées rapides avec projections horlogères."),
         "skill": ("Accélération Forcée", "Double sa cadence d'attaque pendant 5s au prix d'une légère perte de PV.", 2.0, 5.5),
         "ult": ("Horloge Souveraine", "Concentre trois cadrans autour de lui pour écraser la zone sous une pression temporelle.", 4.45, 100),
         "passive": ("Obsession Calculée", "+22% dégâts lorsque le Carburant actif est Extraction sur Vivant.")},
    20: {"id": "yuna", "rarity": "R", "faction": "horlogers", "discipline": "horlogerie", "role": "Support", "range": "mid", "starter": False,
         "hp": 1140, "atk": 124, "def": 96, "spd": 1.04,
         "combo": ("Souffle d'Ambre", "Arcs de verre en fusion et étincelles chaudes lancés à la canne de verrier."),
         "skill": ("Trempe Protectrice", "Enveloppe l'allié actif d'un bouclier de verre trempé qui explose en fin de durée.", 1.55, 6.0),
         "ult": ("Fournaise de Basse-Horloge", "Crée un dôme protecteur incandescent qui soigne les alliés et brûle les ennemis.", 3.5, 100),
         "passive": ("Artisane Patiente", "Augmente la solidité de tous les boucliers de l'équipe de 20%.")},
    21: {"id": "orphee", "rarity": "UR", "faction": "egares", "discipline": "echo_pur", "role": "Controller", "range": "ranged", "starter": False,
         "hp": 1200, "atk": 176, "def": 92, "spd": 1.12,
         "combo": ("Essaim du Quai 13", "Coups spectraux de la Clé-Lame accompagnés de nuées de papillons de verre."),
         "skill": ("Écho des 312 Noms", "Libère un tourbillon de papillons qui figent les ennemis et résonnent avec toute autre Discipline.", 2.4, 5.5),
         "ult": ("Aube de 1924", "Réécrit localement l'Heure Blanche : neige ascendante dorée, régénération d'équipe et déflagration kintsugi massive.", 5.5, 100),
         "passive": ("Première Rémanence", "Déclencher une Réaction avec Écho Pur restaure 8 pts d'Énergie d'Ultime à toute l'équipe.")},
    22: {"id": "iris", "rarity": "SSR", "faction": "egares", "discipline": "echo_pur", "role": "Support", "range": "ranged", "starter": False,
         "hp": 1160, "atk": 144, "def": 96, "spd": 1.08,
         "combo": ("Rubans d'Azur", "Vagues lumineuses douces projetées par ses rubans et notes cristallines."),
         "skill": ("Mélodie de la Boîte à Musique", "Joue la berceuse oubliée, soignant continuellement l'équipe et augmentant l'ATQ de 22%.", 1.7, 6.5),
         "ult": ("Dernier Quai Lumineux", "Ouvre une mer d'étoiles inversées qui réinitialise tous les cooldowns de Compétence alliés.", 4.1, 100),
         "passive": ("Lien du Ruban", "Si Séraphine Valmont est dans l'équipe, les deux sœurs gagnent +25% Soins et +20% Dégâts.")},
    23: {"id": "dante", "rarity": "R", "faction": "egares", "discipline": "echo_pur", "role": "Vanguard", "range": "melee", "starter": False,
         "hp": 1490, "atk": 120, "def": 128, "spd": 0.96,
         "combo": ("Clé de Rail", "Coups solides de clé ferroviaire en bronze mêlés à des flammes de lanterne ocre."),
         "skill": ("Signal d'Arrêt", "Plante la lanterne au sol pour provoquer les ennemis loin des Diurnes figés.", 1.75, 6.0),
         "ult": ("Passage de la Ligne 13", "Fait traverser un tramway fantôme en ligne droite, renversant et repoussant tous les ennemis.", 3.9, 100),
         "passive": ("Gardien du Quai", "Réduit les dégâts subis à l'arrêt ou en parade de 25%.")},
    24: {"id": "veronica", "rarity": "SSR", "faction": "egares", "discipline": "echo_pur", "role": "Striker", "range": "ranged", "starter": False,
         "hp": 1080, "atk": 170, "def": 82, "spd": 1.14,
         "combo": ("Requiem — Salve & Baïonnette", "Tirs perforants longue portée suivis d'un coup de baïonnette au corps-à-corps."),
         "skill": ("Balle d'Argent", "Tir chargé qui traverse toutes les armures et interrompt instantanément l'attaque chargée d'un boss.", 2.45, 5.5),
         "ult": ("Contrat Rayé", "Passe en mode viseur tactique et tire trois balles mnésiques à 100% de taux critique.", 5.05, 100),
         "passive": ("Chasseuse de Factions", "+30% dégâts sur cible unique isolée ou boss.")},
}

FACTIONS_INFO = {
    "archivistes": {"name": "Ordre des Archivistes du Silence", "color": "#C9AE74", "bg": "#10141D", "subtitle": "#A6C0F0"},
    "ephemeres":   {"name": "Les Éphémères (Résistance de l'Aube)", "color": "#A63429", "bg": "#141216", "subtitle": "#D94A38"},
    "cour":        {"name": "La Cour de l'Éclipse", "color": "#DFC48C", "bg": "#140B14", "subtitle": "#D49AD6"},
    "horlogers":   {"name": "Le Conclave des Horlogers", "color": "#D4AE5E", "bg": "#0D1521", "subtitle": "#5CE1E6"},
    "egares":      {"name": "Les Égarés & Rémanences Éveillées", "color": "#7CC6FE", "bg": "#0B111C", "subtitle": "#DEC078"},
}


def parse_cahier_v3():
    cahier = (UNIVERSE_DIR / "06_CAHIER_PRODUCTION_V3.md").read_text(encoding="utf-8")
    sections = re.split(r"^### (\d{2})\s+·\s+", cahier, flags=re.M)
    parsed = {}
    for i in range(1, len(sections), 2):
        num = int(sections[i])
        body = sections[i + 1]
        exprs = re.findall(r"`\d{2}\s*·\s*([^`]+)`\s*\(([^)]+)\)", body)
        quote_m = re.search(r"\*\*Citation\*\*\s*:\s*«\s*([^»]+)\s*»", body)
        pal = re.findall(r"#[0-9A-Fa-f]{6}", body)
        parsed[num] = {
            "expressions": [{"label": e[0].strip(), "detail": e[1].strip()} for e in exprs[:3]],
            "short_quote": quote_m.group(1).replace(" / ", "\n").strip() if quote_m else "",
            "cahier_palette": pal[:5],
        }
    return parsed


def parse_characters(cahier_data):
    chars = []
    for md_path in sorted(CHARS_DIR.glob("*.md")):
        txt = md_path.read_text(encoding="utf-8")
        num_m = re.match(r"(\d{2})_([a-z0-9_]+)\.md", md_path.name)
        num = int(num_m.group(1))
        slug = num_m.group(2)
        meta = CHAR_META[num]
        cah = cahier_data.get(num, {})

        name_m = re.search(r"^#\s+\d{2}\s+—\s+(.+)$", txt, re.M)
        title_m = re.search(r"^###\s+\*«(.+?)»\*", txt, re.M)
        age_m = re.search(r"\*\*Âge\*\*\s*:\s*(.+)", txt)
        role_lore_m = re.search(r"\*\*Rôle narratif\*\*\s*:\s*(.+)", txt)
        weapon_m = re.search(r"\*\*Relique / Arme\*\*\s*:\s*(.+)", txt)
        quote_m = re.search(r"^>\s*\*«(.+?)»\*", txt, re.M | re.S)

        def get_sec(header):
            m = re.search(rf"##\s+{re.escape(header)}\s*\n(.*?)(?=\n##\s|\Z)", txt, re.S)
            return m.group(1).strip() if m else ""

        pal = re.findall(r"#[0-9A-Fa-f]{6}", get_sec("Fiche Charadesign (VectorCraft)"))
        if len(pal) < 5:
            pal = cah.get("cahier_palette", ["#1D2640", "#F4EFE6", "#C9AE74", "#7D74A8", "#C8D4E6"])

        name = name_m.group(1).strip() if name_m else slug
        title = title_m.group(1).strip() if title_m else ""
        weapon = re.sub(r"\*", "", weapon_m.group(1)).strip() if weapon_m else "Relique"

        # Génération C1 -> C6 cohérente et thématique
        skill_name = meta["skill"][0]
        ult_name = meta["ult"][0]
        constellations = [
            {"level": 1, "name": f"Éclat I — {skill_name.split('—')[0].strip()}", "desc": f"Augmente les dégâts de {skill_name} de 20% et réduit son temps de recharge de 15%."},
            {"level": 2, "name": "Éclat II — Fil d'Argent Scellé", "desc": "L'Esquive et la Parade Parfaites confèrent +15% ATQ et +10 Énergie d'Ultime."},
            {"level": 3, "name": "Éclat III — Maîtrise de Relique", "desc": f"Niveau de {skill_name} +3. Les attaques normales gagnent +12% de portée et d'impact."},
            {"level": 4, "name": "Éclat IV — Mémoire Inaltérable", "desc": "Réduit de 35% la pénalité de Contrecoup et augmente la synergie des Réactions Mnésiques de 25%."},
            {"level": 5, "name": "Éclat V — Sceau Souverain", "desc": f"Niveau de {ult_name} +3. L'Ultime brise 30% de posture supplémentaire sur les Boss."},
            {"level": 6, "name": f"Éclat VI — Éveil Absolu de {name.split()[0]}", "desc": f"Lors de l'activation de {ult_name}, déclenche instantanément une Réaction Mnésique majeure et augmente les Dégâts Critiques de 40% pendant 12s."},
        ]

        chars.append({
            "num": num,
            "id": meta["id"],
            "slug": f"{num:02d}_{slug}",
            "name": name,
            "short_name": {
                "seraphine": "Séraphine", "cassien": "Cassien", "eliott": "Eliott", "isolde": "Isolde", "noemi": "Noémi",
                "kaelen": "Kaelen", "lyra": "Lyra", "darius": "Darius", "soren": "Soren", "maelis": "Maelis",
                "aurelia": "Aurélia", "julien": "Julien", "viktorien": "Viktorien", "celeste": "Céleste", "malachie": "Malachie",
                "alaric": "Alaric", "eleonore": "Néo", "alba": "Alba", "hadrien": "Hadrien", "yuna": "Yuna",
                "orphee": "Orphée-Zéro", "iris": "Iris", "dante": "Dante", "veronica": "Véronica",
            }[meta["id"]],
            "title": title,
            "age": age_m.group(1).strip() if age_m else "Inconnu",
            "faction": meta["faction"],
            "faction_name": FACTIONS_INFO[meta["faction"]]["name"],
            "discipline": meta["discipline"],
            "rarity": meta["rarity"],
            "role": meta["role"],
            "range": meta["range"],
            "starter": meta["starter"],
            "narrative_role": role_lore_m.group(1).strip() if role_lore_m else "",
            "weapon": weapon,
            "quote": quote_m.group(1).strip() if quote_m else cah.get("short_quote", ""),
            "psychology": get_sec("Portrait Psychologique"),
            "history": get_sec("Histoire & Traumatisme Fondateur"),
            "secret": get_sec("Le Secret Inavouable"),
            "powers_lore": get_sec("Pouvoirs & Coût Mnésique"),
            "palette": pal[:6],
            "expressions": cah.get("expressions", [
                {"label": "CALME", "detail": "Expression neutre"},
                {"label": "TROUBLE", "detail": "Émotion contenue"},
                {"label": "RÉSOLUTION", "detail": "Regard combatif"},
            ]),
            "assets": {
                "hd": f"res://assets/hd/{num:02d}_{slug}_hd.png",
                "portrait_0": f"res://assets/portraits/{num:02d}_{slug}_expr_0.png",
                "portrait_1": f"res://assets/portraits/{num:02d}_{slug}_expr_1.png",
                "portrait_2": f"res://assets/portraits/{num:02d}_{slug}_expr_2.png",
                "avatar": f"res://assets/portraits/{num:02d}_{slug}_avatar.png",
                "spritesheet": f"res://assets/pixel/characters/{num:02d}_{slug}_sheet.png",
            },
            "stats": {
                "hp": meta["hp"],
                "atk": meta["atk"],
                "def": meta["def"],
                "spd": meta["spd"],
                "crit_rate": 0.08 if meta["rarity"] in ("UR", "SSR") else 0.06,
                "crit_dmg": 1.65 if meta["rarity"] == "UR" else 1.50,
            },
            "awakening_bonus_per_rank": 0.14 if meta["rarity"] == "R" else (0.11 if meta["rarity"] == "SR" else 0.08),
            "kit": {
                "combo": {"name": meta["combo"][0], "desc": meta["combo"][1], "multipliers": [0.85, 1.0, 1.45]},
                "skill": {"name": meta["skill"][0], "desc": meta["skill"][1], "mult": meta["skill"][2], "cooldown": meta["skill"][3]},
                "ultimate": {"name": meta["ult"][0], "desc": meta["ult"][1], "mult": meta["ult"][2], "cost": meta["ult"][3]},
                "passive": {"name": meta["passive"][0], "desc": meta["passive"][1]},
            },
            "constellations": constellations,
        })
    return chars


def build_banners(chars):
    by_faction = {}
    for c in chars:
        by_faction.setdefault(c["faction"], []).append(c["id"])

    return {
        "rates": {
            "UR": 0.002,   # 0.2% Mythique (sans pitié facile, spark à 250)
            "SSR": 0.018,  # 1.8% (soft pity 65, hard pity 80)
            "SR": 0.100,   # 10.0% (garanti tous les 10 tirages)
            "R": 0.880,    # 88.0%
        },
        "pity": {
            "ssr_soft": 65,
            "ssr_hard": 80,
            "sr_hard": 10,
            "spark_threshold": 250,
            "cost_single": 160,
            "cost_ten": 1600,
        },
        "banners": [
            {
                "id": "permanent_val_dorphee",
                "name": "Écho de Val-d'Orphée (Permanente)",
                "subtitle": "Toutes les âmes liées à la Treizième Heure.",
                "unlock_act": 1,
                "featured_ur": ["orphee", "cassien", "aurelia", "alaric"],
                "featured_ssr": ["seraphine", "kaelen", "viktorien", "alba", "iris", "veronica"],
                "pool": [c["id"] for c in chars],
                "rate_up_ids": [],
                "spark_choices": [c["id"] for c in chars if c["rarity"] in ("UR", "SSR")],
                "accent_color": "#C9AE74",
            },
            {
                "id": "faction_archivistes",
                "name": "Bannière I — Les Reliures du Silence",
                "subtitle": "Rate-Up : Ordre des Archivistes (Cassien Vane UR, Séraphine SSR).",
                "unlock_act": 1,
                "featured_ur": ["cassien"],
                "featured_ssr": ["seraphine"],
                "pool": [c["id"] for c in chars],
                "rate_up_ids": by_faction["archivistes"],
                "spark_choices": ["cassien", "seraphine", "eliott", "isolde"],
                "accent_color": "#A6C0F0",
            },
            {
                "id": "faction_ephemeres",
                "name": "Bannière II — Braises de Pont-Brisé",
                "subtitle": "Rate-Up : Les Éphémères (Kaelen Moreau SSR, Lyra, Darius).",
                "unlock_act": 1,
                "featured_ur": ["orphee"],
                "featured_ssr": ["kaelen"],
                "pool": [c["id"] for c in chars],
                "rate_up_ids": by_faction["ephemeres"],
                "spark_choices": ["orphee", "kaelen", "lyra", "darius"],
                "accent_color": "#D94A38",
            },
            {
                "id": "faction_cour",
                "name": "Bannière III — Enchères de Valserose",
                "subtitle": "Rate-Up : La Cour de l'Éclipse (Aurélia UR, Viktorien SSR).",
                "unlock_act": 2,
                "featured_ur": ["aurelia"],
                "featured_ssr": ["viktorien"],
                "pool": [c["id"] for c in chars],
                "rate_up_ids": by_faction["cour"],
                "spark_choices": ["aurelia", "viktorien", "julien", "celeste"],
                "accent_color": "#D49AD6",
            },
            {
                "id": "faction_horlogers",
                "name": "Bannière IV — Le Méridien Zéro",
                "subtitle": "Rate-Up : Conclave des Horlogers (Alaric UR, Alba SSR).",
                "unlock_act": 3,
                "featured_ur": ["alaric"],
                "featured_ssr": ["alba"],
                "pool": [c["id"] for c in chars],
                "rate_up_ids": by_faction["horlogers"],
                "spark_choices": ["alaric", "alba", "eleonore", "hadrien"],
                "accent_color": "#5CE1E6",
            },
            {
                "id": "faction_egares",
                "name": "Bannière V — Ligne 13 & Rémanences",
                "subtitle": "Rate-Up : Les Égarés (Orphée-Zéro UR, Iris & Véronica SSR).",
                "unlock_act": 4,
                "featured_ur": ["orphee"],
                "featured_ssr": ["iris", "veronica"],
                "pool": [c["id"] for c in chars],
                "rate_up_ids": by_faction["egares"],
                "spark_choices": ["orphee", "iris", "veronica", "dante"],
                "accent_color": "#7CC6FE",
            },
        ],
    }


def build_disciplines():
    return {
        "disciplines": {
            "reliure":       {"name": "La Reliure (Tissage d'Argent)", "color": "#C8D4E6", "desc": "Lie, suture et immobilise les Rémanences par des fils argentés."},
            "dissonance":    {"name": "La Dissonance (Rupture)", "color": "#D94A38", "desc": "Brise la cohésion mnésique par des ondes de cendre et verre noir."},
            "transmutation": {"name": "La Transmutation (Alchimie Dorée)", "color": "#DFC48C", "desc": "Cristallise, vole et retourne les émotions en éclats d'or."},
            "horlogerie":    {"name": "L'Horlogerie (Mécanique Blanche)", "color": "#5CE1E6", "desc": "Ralentit, accélère ou met en boucle localement le temps."},
            "echo_pur":      {"name": "L'Écho Pur (Anomalie)", "color": "#7CC6FE", "desc": "Réécrit l'espace de l'Heure Blanche par saturation émotionnelle."},
        },
        "reactions": {
            "dissonance+reliure":       {"name": "Couture Brisée", "mult": 1.65, "effect": "burst_shatter", "color": "#E87A90", "desc": "Fait exploser les fils d'argent liés, brisant 35% de posture."},
            "reliure+transmutation":    {"name": "Reliure d'Or", "mult": 1.45, "effect": "snare_gold", "color": "#E6D28A", "desc": "Pétrifie les ennemis dans un verre doré pendant 2,5s."},
            "horlogerie+reliure":       {"name": "Page Figée", "mult": 1.40, "effect": "time_bind", "color": "#94D8F0", "desc": "Prolonge tous les affaiblissements actifs et ralentit de 40%."},
            "echo_pur+reliure":         {"name": "Suture d'Âme", "mult": 1.50, "effect": "heal_pulse", "color": "#B8E2FF", "desc": "Inflige des dégâts sacrés et soigne 8% PV à l'équipe."},
            "dissonance+transmutation": {"name": "Verre Noir en Fusion", "mult": 1.75, "effect": "dot_burn", "color": "#FF7844", "desc": "Brûlure mnésique intense sur 5s et explosion à retardement."},
            "dissonance+horlogerie":    {"name": "Décalage Brutal", "mult": 1.60, "effect": "aoe_shock", "color": "#B888FF", "desc": "Onde temporelle instable projetant les ennemis en zone."},
            "dissonance+echo_pur":      {"name": "Hurlement du Quai 13", "mult": 1.85, "effect": "true_dmg", "color": "#FF5C8A", "desc": "Dégâts bruts ignorant 100% de la défense adverse."},
            "horlogerie+transmutation": {"name": "Alchimie Chronique", "mult": 1.55, "effect": "energy_refund", "color": "#FFE066", "desc": "Génère 15 Énergie d'Ultime et réduit les cooldowns de 1,5s."},
            "echo_pur+transmutation":   {"name": "Larmes de Kintsugi", "mult": 1.50, "effect": "shield_team", "color": "#F2D492", "desc": "Octroie un bouclier cristallin et augmente l'ATQ de 15%."},
            "echo_pur+horlogerie":      {"name": "63e Minute", "mult": 1.70, "effect": "white_hour_slow", "color": "#7CC6FE", "desc": "Ralentit tous les ennemis proches pendant 3s."},
        },
        "fuels": {
            "eclats": {
                "id": "eclats",
                "name": "Éclats de Rémanence",
                "short": "Éclats (Sûr)",
                "color": "#A6C0F0",
                "dmg_mult": 1.0,
                "energy_gain": 1.0,
                "overheat_per_hit": 0.0,
                "desc": "Carburant standard équilibré. Zéro risque de Contrecoup.",
            },
            "combustion": {
                "id": "combustion",
                "name": "Combustion Propre",
                "short": "Combustion (+55%)",
                "color": "#FF6B57",
                "dmg_mult": 1.55,
                "energy_gain": 1.35,
                "overheat_per_hit": 14.0,
                "desc": "Brûle vos souvenirs pour +55% de dégâts. À 100% de Surcharge, déclenche le Contrecoup (vision voilée & son étouffé pendant 6s).",
            },
            "extraction": {
                "id": "extraction",
                "name": "Extraction sur Vivant",
                "short": "Extraction (Risqué)",
                "color": "#DFC48C",
                "dmg_mult": 1.28,
                "energy_gain": 1.70,
                "overheat_per_hit": 6.0,
                "desc": "Draine l'énergie adverse sur coup critique et remplit l'Ultime 70% plus vite, mais réduit la DÉF de 20% et expose au Tabou de la Cour.",
            },
        },
    }


def build_districts():
    return {
        "districts": [
            {
                "id": "grande_verriere",
                "name": "La Grande Verrière & l'Archivum",
                "act": 1,
                "key_place": "La Nef des Reliures",
                "theme_music": "district_verriere",
                "palette": ["#1D2640", "#3E517A", "#C9AE74", "#E2E8F5"],
                "desc": "Ancienne gare botanique au dôme d'opale abritant sept niveaux de grimoires sans mots.",
                "enemies": ["echo_errant", "dissonance_mineure", "censeur_renegat"],
                "boss_id": "cassien_vane",
                "secrets": ["Registre de 1924", "Ruban d'Écolière", "Page Arrachée n°12"],
            },
            {
                "id": "pont_brise",
                "name": "Pont-Brisé (La Cité Basse)",
                "act": 1,
                "key_place": "Hospice de la Lanternerie",
                "theme_music": "district_pont_brise",
                "palette": ["#2E3744", "#4A352C", "#A63429", "#DDD4C3"],
                "desc": "Viaduc effondré en 1978, refuge populaire et bastion clandestin des Éphémères.",
                "enemies": ["dissonance_mineure", "mercenaire_cour", "echo_errant"],
                "boss_id": "dissonance_quai",
                "secrets": ["Carnet de Kaelen", "Boîte de Fraises Séchées", "Ordonnance de Darius"],
            },
            {
                "id": "quartier_ivoire",
                "name": "Le Quartier d'Ivoire",
                "act": 2,
                "key_place": "Le Pavillon Valserose",
                "theme_music": "district_ivoire",
                "palette": ["#4A1434", "#151218", "#DFC48C", "#F5EFE8"],
                "desc": "Demeures néo-haussmanniennes sur les falaises où l'élite achète des souvenirs purs.",
                "enemies": ["mercenaire_cour", "automate_sentinelle", "dissonance_noble"],
                "boss_id": "julien_delacroix",
                "secrets": ["Flacon de Poussière d'Or", "Portrait de Raphaël", "Croquis Caché de Céleste"],
            },
            {
                "id": "quais_brume",
                "name": "Les Quais de Brume",
                "act": 2,
                "key_place": "L'Entrepôt 9-B",
                "theme_music": "district_quais",
                "palette": ["#0F1014", "#2A2D36", "#5A2B6E", "#9BA3B0"],
                "desc": "Docks noyés de brouillard salin où les cloches de cargos fantômes sonnent à midi.",
                "enemies": ["mercenaire_cour", "dissonance_mineure", "dissonance_noble"],
                "boss_id": "viktorien_orlov",
                "secrets": ["Dossier Médical Orlov", "Chapelet Fêlé", "Manifeste du Cargo 9-B"],
            },
            {
                "id": "basse_horloge",
                "name": "Basse-Horloge",
                "act": 3,
                "key_place": "Observatoire du Méridien Zéro",
                "theme_music": "district_horloge",
                "palette": ["#0D1521", "#22487A", "#D4AE5E", "#5CE1E6"],
                "desc": "Dédale de tours horlogères sentant l'ozone et le laiton chaud, cœur du Conclave.",
                "enemies": ["automate_sentinelle", "censeur_renegat", "dissonance_noble"],
                "boss_id": "hadrien_rostand",
                "secrets": ["Plans d'Alba-09", "Bille Ambrée de Yuna", "Équation de la 63e Minute"],
            },
            {
                "id": "quai_13",
                "name": "Le Quai 13 (La Faille Originelle)",
                "act": 4,
                "key_place": "Terminus du Tramway Fantôme",
                "theme_music": "district_quai13",
                "palette": ["#0B111C", "#1E325C", "#7CC6FE", "#DEC078"],
                "desc": "Zone condamnée depuis 1924 où l'eau reflète un ciel étoilé inversé.",
                "enemies": ["dissonance_noble", "automate_sentinelle", "echo_errant"],
                "boss_id": "eclipse_de_verre",
                "secrets": ["Ticket du Tramway 1924", "Clé Originelle", "Dernière Note de la Berceuse"],
            },
        ]
    }


def build_relics_memories(chars):
    relics = []
    for c in chars:
        relics.append({
            "id": f"relic_{c['id']}",
            "owner_id": c["id"],
            "name": c["weapon"],
            "faction": c["faction"],
            "rarity": c["rarity"],
            "base_atk": 45 if c["rarity"] == "UR" else (38 if c["rarity"] == "SSR" else 30),
            "atk_per_level": 8 if c["rarity"] == "UR" else 6,
            "passive_desc": f"Affinité Signature ({c['name']}) : +15% dégâts de Compétence & Ultime (+3% par palier de raffinement).",
        })

    memory_sets = [
        {"id": "set_fil_argent", "name": "Écheveau du Silence", "bonus_2p": "+18% ATQ", "bonus_4p": "Les Réactions de Reliure réduisent la DÉF ennemie de 20% pendant 6s.", "color": "#C8D4E6"},
        {"id": "set_cendre_aube", "name": "Cendres de Pont-Brisé", "bonus_2p": "+12% Taux Critique", "bonus_4p": "Sous Combustion Propre, +35% Dégâts Critiques.", "color": "#D94A38"},
        {"id": "set_valserose", "name": "Cristal de Valserose", "bonus_2p": "+20% Dégâts de Compétence", "bonus_4p": "Déclencher une Transmutation restaure 6 Énergie d'Ultime.", "color": "#DFC48C"},
        {"id": "set_meridien", "name": "Engrenages du Méridien", "bonus_2p": "+20% Recharge d'Énergie", "bonus_4p": "L'Esquive Parfaite octroie +25% Vitesse d'attaque pendant 6s.", "color": "#5CE1E6"},
        {"id": "set_quai_13", "name": "Papillons de 1924", "bonus_2p": "+25% Dégâts d'Ultime", "bonus_4p": "Après un Ultime, l'allié suivant gagne +30% ATQ pour 8s.", "color": "#7CC6FE"},
        {"id": "set_porcelaine", "name": "Porcelaine & Kintsugi", "bonus_2p": "+24% DÉF & +15% PV", "bonus_4p": "Les parades parfaites libèrent une onde dorée infligeant 180% DÉF.", "color": "#F5EFE8"},
        {"id": "set_lanterne", "name": "Lueur d'Opaline", "bonus_2p": "+22% Efficacité des Soins & Boucliers", "bonus_4p": "Soigner un allié augmente son ATQ de 16% pendant 8s.", "color": "#E6A445"},
        {"id": "set_poussiere_or", "name": "Souvenir Pétri d'Or", "bonus_2p": "+15% Dégâts de Réaction", "bonus_4p": "Toutes les 10s, la prochaine attaque déclenche une réplique mnésique (140% ATQ).", "color": "#C9AE74"},
    ]
    return {"relics": relics, "memory_sets": memory_sets, "slots": ["Fragment", "Sceau", "Pendule", "Écho"]}


def build_enemies_bosses():
    enemies = [
        {"id": "echo_errant", "name": "Écho Errant", "hp": 320, "atk": 38, "speed": 75, "discipline": "echo_pur", "behavior": "chaser", "color": "#7CC6FE", "xp": 25},
        {"id": "dissonance_mineure", "name": "Dissonance Fissurée", "hp": 460, "atk": 52, "speed": 95, "discipline": "dissonance", "behavior": "dasher", "color": "#D94A38", "xp": 40},
        {"id": "mercenaire_cour", "name": "Spadassin de l'Éclipse", "hp": 540, "atk": 60, "speed": 88, "discipline": "transmutation", "behavior": "combo_melee", "color": "#DFC48C", "xp": 50},
        {"id": "automate_sentinelle", "name": "Sentinelle du Conclave", "hp": 620, "atk": 56, "speed": 70, "discipline": "horlogerie", "behavior": "ranged_turret", "color": "#5CE1E6", "xp": 55},
        {"id": "censeur_renegat", "name": "Censeur de Verre", "hp": 580, "atk": 64, "speed": 92, "discipline": "reliure", "behavior": "parry_bait", "color": "#A6C0F0", "xp": 60},
        {"id": "dissonance_noble", "name": "Rémanence Hurlante", "hp": 840, "atk": 76, "speed": 102, "discipline": "echo_pur", "behavior": "aoe_caster", "color": "#B368E6", "xp": 85},
    ]
    bosses = [
        {"id": "dissonance_quai", "name": "L'Écho Écorché du Viaduc", "title": "Anomalie de Pont-Brisé", "act": 1, "district": "pont_brise", "hp": 3200, "atk": 85, "phases": 2, "discipline": "dissonance", "color": "#D94A38", "reward_pearls": 320},
        {"id": "viktorien_orlov", "name": "Baron Viktorien Orlov", "title": "Le Colosse d'Obsidienne", "act": 2, "district": "quais_brume", "hp": 4600, "atk": 108, "phases": 2, "discipline": "transmutation", "color": "#9BA3B0", "reward_pearls": 400},
        {"id": "julien_delacroix", "name": "Julien « Le Souriant »", "title": "Commissaire-Priseur des Larmes", "act": 2, "district": "quartier_ivoire", "hp": 4800, "atk": 112, "phases": 2, "discipline": "transmutation", "color": "#E5B842", "reward_pearls": 450},
        {"id": "pere_malachie", "name": "Père Malachie Vernet", "title": "Le Confesseur d'Ombre", "act": 2, "district": "quartier_ivoire", "hp": 5200, "atk": 116, "phases": 2, "discipline": "transmutation", "color": "#5A2B6E", "reward_pearls": 480},
        {"id": "isolde_keren", "name": "Isolde de Keren", "title": "L'Inquisitrice de Velours", "act": 3, "district": "grande_verriere", "hp": 6000, "atk": 124, "phases": 2, "discipline": "reliure", "color": "#7AB3A8", "reward_pearls": 520},
        {"id": "cassien_vane", "name": "Maître Cassien Vane", "title": "Le Grand Conservateur", "act": 3, "district": "grande_verriere", "hp": 6800, "atk": 130, "phases": 3, "discipline": "reliure", "color": "#C9A45C", "reward_pearls": 640},
        {"id": "hadrien_rostand", "name": "Hadrien Rostand", "title": "Architecte de l'Horloge Souveraine", "act": 4, "district": "basse_horloge", "hp": 7800, "atk": 140, "phases": 3, "discipline": "horlogerie", "color": "#52A7D9", "reward_pearls": 720},
        {"id": "eclipse_de_verre", "name": "Le Cœur de l'Éclipse de Verre", "title": "Cataclysme de la 120e Minute", "act": 4, "district": "quai_13", "hp": 9600, "atk": 156, "phases": 3, "discipline": "echo_pur", "color": "#7CC6FE", "reward_pearls": 1200},
    ]
    return {"enemies": enemies, "bosses": bosses}


def build_story_acts():
    # Campagne complète en 4 Actes, 16 chapitres non-passables et interactifs (choix + mini-actions mnésiques)
    def line(speaker, expr, text, voice_id=None, choices=None, mini_action=None):
        d = {"speaker": speaker, "expr": expr, "text": text}
        if voice_id:
            d["voice"] = voice_id
        if choices:
            d["choices"] = choices
        if mini_action:
            d["mini_action"] = mini_action
        return d

    acts = [
        {
            "act": 1,
            "title": "Acte I — La 63e Minute",
            "subtitle": "L'Éveil des Failles à Val-d'Orphée",
            "chapters": [
                {
                    "id": "act1_ch1",
                    "title": "03h59 sur le Pont de Pierre",
                    "district": "grande_verriere",
                    "white_hour": True,
                    "reward_pearls": 320,
                    "reward_ink": 20,
                    "unlock_chars": ["noemi"],
                    "combat": {"type": "wave", "enemies": ["echo_errant", "dissonance_mineure"], "diurnes": 2},
                    "dialogue": [
                        line("seraphine", 0, "Trois heures cinquante-neuf. Les horloges du port hésitent… et la pluie reste suspendue dans l'air froid."),
                        line("noemi", 0, "Séraphine ! La lanterne d'opaline vibre déjà, mais… regarde mon cadran. L'Heure Blanche ne dure plus soixante minutes. On est à soixante-trois !",
                             choices=[
                                 {"label": "Rester calme et inspecter la faille", "reply": "Reste près de moi, Noémi. Une durée anormale attire toujours les Dissonances vers les passants figés.", "affinity": ("noemi", 10)},
                                 {"label": "Demander si elle a encore du carburant", "reply": "Vérifie tes Éclats de Rémanence. On n'utilisera la Combustion Propre qu'en dernier recours.", "affinity": ("noemi", 10)},
                             ]),
                        line("seraphine", 1, "Attends… Ce bruit sur les pavés… Une boîte à musique ? Non, impossible… Pourquoi cette mélodie me serre-t-elle la gorge ?",
                             mini_action={"type": "suture_fil", "prompt": "Recoudre le fil d'argent du fragment trouvé sur les rails", "success_text": "Une note cristalline résonne : le souvenir semble artificiellement coupé…"}),
                        line("noemi", 1, "Attention ! Des Dissonances jaillissent de l'ombre ! Et il y a des Diurnes figés juste derrière nous !"),
                        line("seraphine", 2, "Ne les laisse pas effleurer les passants. Rapière en main — on nettoie le secteur !"),
                    ],
                },
                {
                    "id": "act1_ch2",
                    "title": "L'Ombre du Déserteur",
                    "district": "pont_brise",
                    "white_hour": True,
                    "reward_pearls": 400,
                    "reward_ink": 25,
                    "unlock_chars": ["soren"],
                    "combat": {"type": "wave", "enemies": ["dissonance_mineure", "mercenaire_cour", "dissonance_mineure"], "diurnes": 2},
                    "dialogue": [
                        line("kaelen", 1, "Rengaine ton aiguille, petite sœur de l'Ordre. Si j'avais voulu massacrer ton escouade, je ne serais pas en train de protéger ce viaduc."),
                        line("seraphine", 2, "Kaelen Moreau… Tu as trahi l'Archivum en 2022. Que fais-tu près de ce convoi de la Cour ?"),
                        line("kaelen", 2, "J'intercepte leurs cargaisons de Diurnes endormis pendant que ton cher Maître Cassien regarde ailleurs !",
                             choices=[
                                 {"label": "« Cassien protège la ville ! »", "reply": "C'est ce qu'il t'a fait croire en recousant tes propres nuits de mars 2022 ?", "affinity": ("kaelen", 5)},
                                 {"label": "« Que sais-tu sur mars 2022 ? »", "reply": "Je sais que j'ai refusé d'exécuter des innocents. Et je sais que tu as oublié pourquoi tu as une mèche blanche.", "affinity": ("kaelen", 12)},
                             ]),
                        line("orphee", 0, "Ce n'est pas ton chagrin qui manque, Relieuse. C'est la page que ton Maître a arrachée.",
                             mini_action={"type": "ecoute_echo", "prompt": "Accorder ton ouïe à l'essaim de papillons d'Orphée-Zéro", "success_text": "À travers le cristal, tu entends brièvement une voix d'enfant chanter…"}),
                        line("kaelen", 0, "Des spadassins de la Cour approchent. On réglera nos comptes après — protège les civils figés !"),
                    ],
                },
                {
                    "id": "act1_ch3",
                    "title": "L'Hospice de la Lanternerie",
                    "district": "pont_brise",
                    "white_hour": False,
                    "reward_pearls": 320,
                    "reward_ink": 25,
                    "unlock_chars": [],
                    "combat": None,
                    "dialogue": [
                        line("darius", 0, "Entrez sans faire de bruit. Ceux qui dorment ici sont au bord du Statut de Verre — leurs doigts commencent déjà à se fissurer comme de la porcelaine."),
                        line("lyra", 0, "Voilà donc la prodige de la Grande Verrière. Dis-moi, Relieuse, ça fait quoi de voir ce que coûte la paix de la Haute-Ville ?"),
                        line("soren", 1, "Fais attention à la Poussière d'Or qui circule en bas… Ma sœur Maelis a failli en respirer hier soir.",
                             choices=[
                                 {"label": "Promettre d'enquêter sur la Poussière d'Or", "reply": "Alors suis la piste des Quais de Brume. C'est là que la Cour embarque les flacons.", "affinity": ("darius", 12)},
                                 {"label": "Examiner les blessures mnésiques d'un patient", "reply": "Darius apprécie ton geste : les fils sont tranchés net, signe d'une Extraction chirurgicale.", "affinity": ("lyra", 10)},
                             ]),
                        line("darius", 2, "Ne me demande pas qui ils étaient hier. Aide-moi plutôt à empêcher que la 63e minute ne les efface demain."),
                    ],
                },
                {
                    "id": "act1_ch4",
                    "title": "L'Écho Écorché du Viaduc",
                    "district": "pont_brise",
                    "white_hour": True,
                    "reward_pearls": 640,
                    "reward_ink": 40,
                    "unlock_chars": ["eliott"],
                    "combat": {"type": "boss", "boss_id": "dissonance_quai", "diurnes": 2},
                    "dialogue": [
                        line("eliott", 2, "Séraphine ! La passerelle de verre tremble, la faille de Pont-Brisé vient de vomir une Rémanence de classe majeure !"),
                        line("seraphine", 2, "Eliott, tes mains de porcelaine… Tu peux encore tenir ton Archet-Lame ?"),
                        line("eliott", 0, "Celles-ci ne tremblent jamais. Reste derrière mon accord majeur si elle charge !"),
                        line("kaelen", 2, "Elle va briser la passerelle ! Préparez vos parades parfaites et brisez sa posture !"),
                    ],
                },
            ],
        },
        {
            "act": 2,
            "title": "Acte II — Le Bal de Porcelaine",
            "subtitle": "Trahisons, Enchères et Larmes d'Or",
            "chapters": [
                {
                    "id": "act2_ch1",
                    "title": "Les Quais de Brume",
                    "district": "quais_brume",
                    "white_hour": True,
                    "reward_pearls": 400,
                    "reward_ink": 30,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "viktorien_orlov", "diurnes": 1},
                    "dialogue": [
                        line("veronica", 0, "Si vous comptez entrer dans l'Entrepôt 9-B, évitez de faire du bruit. Le Baron Orlov paie cher pour ses cuves médicales."),
                        line("viktorien", 2, "Des Archivistes et des rats de Pont-Brisé sur mes quais… Vous ne toucherez pas à cette cargaison."),
                        line("seraphine", 2, "Vous volez la mémoire d'hommes et de femmes innocents, Baron !"),
                        line("viktorien", 0, "Pour que ma fille ouvre les yeux demain matin, je tiendrai la pelle moi-même. En garde !"),
                    ],
                },
                {
                    "id": "act2_ch2",
                    "title": "Trêve au Pavillon Valserose",
                    "district": "quartier_ivoire",
                    "white_hour": False,
                    "reward_pearls": 320,
                    "reward_ink": 30,
                    "unlock_chars": [],
                    "combat": None,
                    "dialogue": [
                        line("aurelia", 0, "Bienvenue au Gala d'Hiver, chers invités. Ce soir, les armes restent au vestiaire… du moins, celles qui se voient."),
                        line("celeste", 1, "S'il vous plaît… Ne me regardez pas comme une œuvre en vitrine. Si Julien voit que je vous parle, il vendra un autre de mes étés…",
                             mini_action={"type": "inspection_souvenir", "prompt": "Cacher discrètement le carnet de croquis de Céleste sous sa cape", "success_text": "Céleste relève les yeux vers toi avec une lueur d'espoir fragile."}),
                        line("aurelia", 1, "Cassien… Tu es donc venu. Toujours aussi prompt à juger mes larmes derrière ton manteau d'encre ?"),
                        line("cassien", 1, "Aurélia. Ce que tu fais aux Diurnes dépasse même ce que l'Heure Blanche peut pardonner."),
                    ],
                },
                {
                    "id": "act2_ch3",
                    "title": "L'Enchère du Lot 01-Iris",
                    "district": "quartier_ivoire",
                    "white_hour": True,
                    "reward_pearls": 520,
                    "reward_ink": 35,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "julien_delacroix", "diurnes": 2},
                    "dialogue": [
                        line("julien", 0, "Mesdames et messieurs, notre pièce maîtresse : un souvenir d'enfance authentique arraché à une sœur endormie… Le rire d'une certaine Iris Valmont !"),
                        line("seraphine", 2, "Quoi ?! Répète ce nom, Julien Delacroix ! Comment oses-tu—"),
                        line("julien", 2, "Oh, ne vous fâchez pas contre moi, Demoiselle Valmont. Demandez plutôt à l'Archiviste qui nous a cédé l'archive scellée en 2022 !",
                             choices=[
                                 {"label": "Arracher le flacon de force par les armes", "reply": "Parfait ! Voyons combien vaut la colère d'une Relieuse face à mes Cartes-Lames !", "affinity": ("seraphine", 10)},
                                 {"label": "Exiger le nom du complice au Conclave", "reply": "Un indice gratuit ? Cherchez du côté de ceux qui financent l'Horloge Souveraine…", "affinity": ("eleonore", 10)},
                             ]),
                        line("seraphine", 2, "Tu vas me rendre ce flacon jusqu'à la dernière goutte de verre !"),
                    ],
                },
                {
                    "id": "act2_ch4",
                    "title": "Siège du Salon des Miroirs",
                    "district": "quartier_ivoire",
                    "white_hour": True,
                    "reward_pearls": 640,
                    "reward_ink": 45,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "pere_malachie", "diurnes": 2},
                    "dialogue": [
                        line("malachie", 2, "Pauvres brebis attachées à vos chaînes… Laissez donc entrer les Rémanences que j'ai confessées ce soir !"),
                        line("aurelia", 2, "Malachie ! Tu oses lâcher des Dissonances dans mon propre Pavillon ?! Protégez les miroirs !"),
                        line("kaelen", 2, "Les Éphémères tiennent l'aile est, Soren a été capturé pendant la fuite de Céleste — abattez Malachie tout de suite !"),
                    ],
                },
            ],
        },
        {
            "act": 3,
            "title": "Acte III — La Fracture des Archivistes",
            "subtitle": "Le Procès du Silence au Septième Niveau",
            "chapters": [
                {
                    "id": "act3_ch1",
                    "title": "Les Registres Interdits",
                    "district": "grande_verriere",
                    "white_hour": True,
                    "reward_pearls": 480,
                    "reward_ink": 35,
                    "unlock_chars": [],
                    "combat": {"type": "wave", "enemies": ["censeur_renegat", "censeur_renegat", "automate_sentinelle"], "diurnes": 1},
                    "dialogue": [
                        line("eliott", 1, "Le Septième Niveau… même moi je n'y suis descendu qu'une seule fois. Regarde ce registre de mars 2022, Séraphine."),
                        line("seraphine", 1, "Il est scellé par le propre Fil d'Argent de Maître Cassien… Mon écriture est raturée en marge.",
                             mini_action={"type": "suture_fil", "prompt": "Défaire le sceau d'argent inversé sur le registre 2022", "success_text": "La page révèle la vérité : « Iris Valmont — Vaisseau de confinement vivant du Quai 13. Édition mnésique pratiquée sur S. Valmont. »"}),
                        line("isolde", 2, "Vous n'auriez jamais dû descendre ici. Le Silence exige que personne ne rouvre cette tombe !"),
                    ],
                },
                {
                    "id": "act3_ch2",
                    "title": "Le Verdict de Velours",
                    "district": "grande_verriere",
                    "white_hour": True,
                    "reward_pearls": 560,
                    "reward_ink": 40,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "isolde_keren", "diurnes": 1},
                    "dialogue": [
                        line("isolde", 0, "Vous n'avez jamais vu une ville devenir folle pour un seul souvenir mal enterré. Posez vos armes."),
                        line("veronica", 2, "Toujours prompte à signer les exécutions, Isolde ? Cette fois, c'est toi qui réponds de tes ciseaux."),
                        line("isolde", 2, "Très bien. Voyons si votre vérité survit à la sentence de l'Archivum !"),
                    ],
                },
                {
                    "id": "act3_ch3",
                    "title": "Duel de Larmes et d'Acier",
                    "district": "grande_verriere",
                    "white_hour": True,
                    "reward_pearls": 700,
                    "reward_ink": 50,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "cassien_vane", "diurnes": 0},
                    "dialogue": [
                        line("cassien", 1, "Tu as lu les registres… Alors tu sais pourquoi je ne peux pas te laisser descendre au Quai 13."),
                        line("seraphine", 2, "Vous m'avez volé son nom, Maître ! Pendant quatre ans, Iris m'a attendue toute seule dans le noir !"),
                        line("cassien", 0, "Si tu ouvres le verrou du Quai 13, Val-d'Orphée s'effondrera. Mais si tu dois me briser pour aller la voir… alors prouve-moi que tu es prête à porter le monde !"),
                    ],
                },
                {
                    "id": "act3_ch4",
                    "title": "Le Schisme et la Grande Régulation",
                    "district": "basse_horloge",
                    "white_hour": False,
                    "reward_pearls": 400,
                    "reward_ink": 40,
                    "unlock_chars": ["yuna"],
                    "combat": None,
                    "dialogue": [
                        line("alaric", 2, "Les cloches de Basse-Horloge s'emballent. Hadrien Rostand a détourné l'énergie du Méridien Zéro — l'Heure Blanche vient de passer à 94 minutes !"),
                        line("alba", 1, "Professeur… mon cœur de verre ambré bat trop vite. Est-ce que Hadrien veut vraiment détruire toute la ville ?"),
                        line("eleonore", 2, "Il croit pouvoir figer la mort elle-même. On a besoin des Éphémères et des Archivistes réformistes — maintenant !"),
                        line("yuna", 0, "Noémi, tiens bon ! J'ai reforgé des lanternes de verre trempé pour évacuer les Diurnes de Basse-Horloge."),
                    ],
                },
            ],
        },
        {
            "act": 4,
            "title": "Acte IV — L'Éclipse de Verre",
            "subtitle": "Le Choix de l'Aube au Quai 13",
            "chapters": [
                {
                    "id": "act4_ch1",
                    "title": "L'Horloge Souveraine",
                    "district": "basse_horloge",
                    "white_hour": True,
                    "reward_pearls": 750,
                    "reward_ink": 55,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "hadrien_rostand", "diurnes": 2},
                    "dialogue": [
                        line("hadrien", 2, "Cent dix-neuf minutes ! Encore quelques tours de balancier et personne ne mourra plus jamais sans ma permission !"),
                        line("eleonore", 2, "Tu ne sauves personne, Hadrien ! Tu figes deux millions d'âmes dans du verre mort !"),
                        line("alba", 2, "Professeur Alaric… je choisis d'être mortelle pour cette seconde. Laissez-moi briser son pendule !",
                             mini_action={"type": "calibrage_horloge", "prompt": "Synchroniser les engrenages d'Alba avec le Méridien Zéro", "success_text": "L'astrolabe d'Alaric s'aligne : le bouclier temporel d'Hadrien se fissure !"}),
                    ],
                },
                {
                    "id": "act4_ch2",
                    "title": "Dernier Départ de la Ligne 13",
                    "district": "quai_13",
                    "white_hour": True,
                    "reward_pearls": 640,
                    "reward_ink": 50,
                    "unlock_chars": ["dante"],
                    "combat": {"type": "wave", "enemies": ["dissonance_noble", "dissonance_noble", "censeur_renegat"], "diurnes": 0},
                    "dialogue": [
                        line("dante", 0, "Montez sur le marchepied. Ce vieux tramway n'a qu'un seul aller simple pour le Quai 13."),
                        line("orphee", 1, "Mes trois cent douze papillons vont ouvrir une brèche dans le mur d'obsidienne. Préparez-vous à traverser."),
                        line("kaelen", 2, "Soren, Maelis et moi on garde les quais derrière vous ! Allez chercher ta sœur, Séraphine !"),
                    ],
                },
                {
                    "id": "act4_ch3",
                    "title": "La Mer d'Étoiles Inversées",
                    "district": "quai_13",
                    "white_hour": True,
                    "reward_pearls": 1200,
                    "reward_ink": 80,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "eclipse_de_verre", "diurnes": 0},
                    "dialogue": [
                        line("iris", 1, "Séraphine… ? Tu es vraiment là ? Regarde, j'ai encore le ruban bleu nuit dans mes cheveux…"),
                        line("seraphine", 1, "Iris ! Je suis désolée… J'ai mis quatre ans à me souvenir de ta voix."),
                        line("orphee", 2, "L'Éclipse de Verre atteint sa 120e minute. Elle va dévorer le ciel si le cœur de la faille n'est pas brisé maintenant !"),
                    ],
                },
                {
                    "id": "act4_ch4",
                    "title": "Lâcher la Main à l'Aube",
                    "district": "quai_13",
                    "white_hour": False,
                    "reward_pearls": 1600,
                    "reward_ink": 100,
                    "unlock_chars": [],
                    "combat": None,
                    "dialogue": [
                        line("iris", 2, "Ne pleure pas, grande sœur. Si on referme l'Heure Blanche pour que la ville voie le matin… je sais que je dois m'endormir pour de vrai."),
                        line("orphee", 2, "Et moi, je rendrai enfin leurs noms aux trois cent douze de 1924. Ce fut un honneur de veiller sous la pluie avec vous."),
                        line("seraphine", 1, "Au revoir, Orphée. Au revoir, ma petite Iris…",
                             choices=[
                                 {"label": "Refermer la Faille et accueillir l'Aube (Fin Canonique)", "reply": "Les nuages de porcelaine se dissipent en pluie tiède de 04h00. Val-d'Orphée se réveille enfin, libre — et dans ta paume reste la boîte à musique silencieuse.", "affinity": ("iris", 30)},
                                 {"label": "Conserver un ultime Éclat de la Boîte à Musique", "reply": "La faille se referme dans un chant cristallin : tant qu'une note vibrera en ton cœur, Iris vivra dans les Archives de la Nouvelle Aube.", "affinity": ("seraphine", 30)},
                             ]),
                        line("seraphine", 2, "L'aube se lève sur Val-d'Orphée. Mais les traces de la Treizième Heure appellent encore des Veilleurs — notre histoire continue !"),
                    ],
                },
            ],
        },
    ]
    return {"acts": acts}


def build_affinity_and_hub(chars):
    quests = {}
    for c in chars:
        cid = c["id"]
        num = c["num"]
        first = c["name"].split()[0]
        quests[cid] = {
            "char_id": cid,
            "title": f"Chapitre d'Affinité — {c['name']}",
            "subtitle": c["title"],
            "reward_pearls": 160,
            "dialogue": [
                {"speaker": cid, "expr": 0, "text": f"Tu as trouvé un moment entre deux patrouilles pour venir voir {first} ? Assieds-toi donc un instant."},
                {"speaker": cid, "expr": 1, "text": c["secret"][:240] + ("…" if len(c["secret"]) > 240 else ""),
                 "choices": [
                     {"label": "Écouter en silence et partager un souvenir", "reply": "Merci de ne pas me juger trop vite. À Val-d'Orphée, personne ne porte ses cicatrices par plaisir.", "affinity": (cid, 20)},
                     {"label": "Demander ce qui le/la fait tenir chaque nuit", "reply": f"Mon arme — {c['weapon']} — me rappelle pourquoi je n'ai pas le droit de renoncer.", "affinity": (cid, 20)},
                 ]},
                {"speaker": cid, "expr": 2, "text": c["quote"],
                 "mini_action": {"type": "ecoute_echo", "prompt": f"Recueillir l'Écho Intime de {c['name']}", "success_text": f"Souvenir gravé dans les Archives Mnésiques : Lien avec {c['name']} renforcé !"}},
            ],
        }

    relations = [
        {"a": "seraphine", "b": "iris", "label": "Sœurs séparées par l'effacement de 2022"},
        {"a": "seraphine", "b": "cassien", "label": "Mentor paternel & mensonge protecteur"},
        {"a": "seraphine", "b": "eliott", "label": "Dévotion silencieuse & dette de 2019"},
        {"a": "cassien", "b": "kaelen", "label": "Père spirituel & fils déserteur"},
        {"a": "isolde", "b": "veronica", "label": "Anciennes sœurs d'armes, ennemies jurées"},
        {"a": "noemi", "b": "yuna", "label": "Amitié secrète sur les toits de Basse-Horloge"},
        {"a": "kaelen", "b": "lyra", "label": "Complices de survie & amour contenu"},
        {"a": "darius", "b": "malachie", "label": "Anciens missionnaires devenus ennemis moraux"},
        {"a": "soren", "b": "maelis", "label": "Jumeaux fusionnels de la Nuit de Porcelaine"},
        {"a": "aurelia", "b": "viktorien", "label": "Alliance glaciale de prédateurs"},
        {"a": "julien", "b": "celeste", "label": "Bourreau mondain & poupée kintsugi"},
        {"a": "alaric", "b": "alba", "label": "Créateur aveugle & fille mécanique"},
        {"a": "eleonore", "b": "hadrien", "label": "Anciens fiancés devenus rivaux d'idéologie"},
        {"a": "orphee", "b": "dante", "label": "La Première Rémanence & son Passeur"},
    ]

    hub_barks = {}
    for c in chars:
        hub_barks[c["id"]] = {
            "day": [
                f"En plein jour, Val-d'Orphée semble presque ordinaire…",
                f"Je veille sur mon équipement ({c['weapon'].split('(')[0].strip()}).",
            ],
            "white_hour": [
                f"03h59… Les gouttes de pluie sont figées. Restons vigilants.",
                c["quote"].split("\n")[0],
            ],
        }

    return {"affinity_quests": quests, "relations": relations, "hub_barks": hub_barks}


def main():
    cahier = parse_cahier_v3()
    chars = parse_characters(cahier)
    assert len(chars) == 24, f"Attendu 24 persos, trouvé {len(chars)}"

    from story_and_affinity_v2 import get_story_acts_v2, get_affinity_quests_v2, get_hub_duos

    outputs = {
        "characters.json": {"version": 2, "factions": FACTIONS_INFO, "characters": chars},
        "banners.json": build_banners(chars),
        "disciplines.json": build_disciplines(),
        "districts.json": build_districts(),
        "relics_memories.json": build_relics_memories(chars),
        "enemies_bosses.json": build_enemies_bosses(),
        "story_acts.json": get_story_acts_v2(),
        "affinity_and_hub.json": {
            "affinity_quests": get_affinity_quests_v2(chars),
            "relations": build_affinity_and_hub(chars)["relations"],
            "hub_barks": build_affinity_and_hub(chars)["hub_barks"],
            "hub_duos": get_hub_duos(),
        },
    }

    for fname, payload in outputs.items():
        out_path = DATA_DIR / fname
        out_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding="utf-8")
        print(f"OK -> {out_path.name} ({out_path.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
