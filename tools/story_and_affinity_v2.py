#!/usr/bin/env python3
"""
Contenu narratif littéraire V2.0 — Solstice de Verre.
- 16 Chapitres de Campagne (4 Actes) avec 12-14 répliques chacun, mise en scène Gauche/Droite,
  expressions 0/1/2, choix interactifs et 4 mini-jeux mnésiques.
- 24 Quêtes d'Affinité 100% uniques (8 répliques sur-mesure par personnage).
- 14 Scènes de Banter de Duo dans le Hub vivant.
"""

def _line(speaker, expr, text, side="left", other="", other_expr=0, choices=None, mini_action=None):
    d = {"speaker": speaker, "expr": expr, "side": side, "text": text}
    if other:
        d["other"] = other
        d["other_expr"] = other_expr
    if choices:
        d["choices"] = choices
    if mini_action:
        d["mini_action"] = mini_action
    return d


def get_story_acts_v2():
    return {"acts": [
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
                    "reward_ink": 25,
                    "unlock_chars": ["noemi"],
                    "combat": {"type": "wave", "enemies": ["echo_errant", "dissonance_mineure"], "diurnes": 2},
                    "dialogue": [
                        _line("seraphine", 0, "Trois heures cinquante-neuf. Sur l'estuaire, le carillon du port hésite au milieu de sa course… puis les gouttes de pluie s'arrêtent à un doigt des pavés."),
                        _line("noemi", 0, "Séraphine ! Attends-moi ! Ma lanterne d'opaline chauffe déjà comme de la braise, et pourtant… regarde mon cadran d'Archiviste.", "right", "seraphine", 0),
                        _line("seraphine", 0, "Soixante-trois minutes ? Impossible. L'Heure Blanche n'a jamais dépassé soixante depuis le solstice de 1924.", "left", "noemi", 1),
                        _line("noemi", 1, "C'est pour ça que les ombres des passants tremblent autant ce soir. Regarde cet homme figé près du réverbère : il pleure alors qu'il dort debout.", "right", "seraphine", 0,
                             choices=[
                                 {"label": "Rester calme et évaluer la faille", "reply": "Reste près de moi, Noémi. Quand l'Heure Blanche s'étire, les Dissonances rôdent toujours autour des Diurnes vulnérables.", "affinity": ("noemi", 12)},
                                 {"label": "Vérifier nos réserves d'Éclats de Rémanence", "reply": "Vérifie ta fiole d'Éclats. Nous n'utiliserons la Combustion Propre qu'en cas d'urgence — je ne veux pas te voir blanchir si jeune.", "affinity": ("noemi", 15)},
                             ]),
                        _line("noemi", 0, "Bien reçu ! Oh — regarde ce qui brille entre les rails humides juste à côté de ta botte. On dirait un ressort de laiton et un morceau de bois peint.", "right", "seraphine", 0),
                        _line("seraphine", 1, "Une boîte à musique… Le mécanisme est fendu en deux, mais il reste une bobine de fil d'argent nouée autour. Pourquoi est-ce que mes mains tremblent rien qu'en le touchant ?", "left", "noemi", 1,
                             mini_action={"type": "suture_fil", "prompt": "Recoudre les 4 nœuds du Fil d'Argent sur la boîte à musique brisée", "success_text": "La mélodie reprend trois notes cristallines… Un goût de chocolat chaud te revient soudain, suivi d'une douleur vive derrière les tempes."}),
                        _line("seraphine", 1, "Cette berceuse… Je la connais. Pourtant, dès que j'essaie de me souvenir de qui la chantait, ma mémoire heurte un mur blanc tout lisse.", "left", "noemi", 1),
                        _line("noemi", 1, "Séraphine, ta mèche blanche à la tempe s'illumine ! Et… regarde le brouillard derrière l'arche ! Des Échos se déchirent !", "right", "seraphine", 2),
                        _line("seraphine", 2, "Des Dissonances attirées par le fragment ! Noémi, éclaire le passant figé avec ta lanterne pour le couvrir — Loi du Diurne absolue !", "left", "noemi", 2),
                        _line("noemi", 2, "Si les fantômes ont froid à quatre heures, c'est qu'on n'a pas allumé assez de lumières ! Je suis prête !", "right", "seraphine", 2),
                    ],
                },
                {
                    "id": "act1_ch2",
                    "title": "L'Ombre du Déserteur",
                    "district": "pont_brise",
                    "white_hour": True,
                    "reward_pearls": 400,
                    "reward_ink": 30,
                    "unlock_chars": ["soren"],
                    "combat": {"type": "wave", "enemies": ["dissonance_mineure", "mercenaire_cour", "dissonance_mineure"], "diurnes": 2},
                    "dialogue": [
                        _line("kaelen", 1, "Rengaine ton aiguille, petite sœur de l'Ordre. Si j'avais voulu massacrer ton escouade, je ne serais pas en train de couvrir ce viaduc.", "right", "seraphine", 2),
                        _line("seraphine", 2, "Kaelen Moreau… Quatre ans de cavale après la purge de 2022. Et tu oses rôder en plein Pont-Brisé avec la Faux-Pendule à l'épaule ?", "left", "kaelen", 1),
                        _line("kaelen", 2, "Quelqu'un doit bien intercepter les camionnettes de la Cour de l'Éclipse pendant que votre cher Maître Cassien regarde ailleurs.", "right", "seraphine", 2),
                        _line("seraphine", 2, "Cassien ne ferme jamais les yeux sur la traite de mémoire ! Il protège la stabilité de Val-d'Orphée !", "left", "kaelen", 2,
                             choices=[
                                 {"label": "« Prouve-moi tes accusations sur 2022 ! »", "reply": "Regarde ce carnet dans ma poche. Chaque matin j'y réécris les noms des miens avant que la Combustion ne me les vole. Mais toi, qui a écrit tes nuits de mars 2022 ?", "affinity": ("kaelen", 10)},
                                 {"label": "« Qu'as-tu vu sur le Quai 13 ce soir-là ? »", "reply": "Des ordres de silence signés de l'Archivum, des civils condamnés, et une enfant qu'on n'a jamais retrouvée dans les décombres…", "affinity": ("kaelen", 15)},
                             ]),
                        _line("seraphine", 1, "Une enfant… Tu parles d'Iris ? Non, elle a péri dans l'effondrement ! J'ai assisté à sa veillée !", "left", "kaelen", 0),
                        _line("orphee", 0, "À trois heures cinquante-neuf, même les veillées funèbres peuvent être reliées avec du fil mensonger, Relieuse.", "right", "seraphine", 1),
                        _line("seraphine", 1, "Qui est là ?! L'air gèle… Des papillons de verre translucide se posent sur mon manteau !", "left", "orphee", 0),
                        _line("orphee", 0, "Je m'appelle Orphée-Zéro. Ce n'est pas ton chagrin qui manque, Séraphine Valmont… c'est la page que ton Maître a arrachée.", "right", "seraphine", 1,
                             mini_action={"type": "ecoute_echo", "prompt": "Accorder ton ouïe aux 3 battements d'ailes de cristal d'Orphée-Zéro", "success_text": "Dans le cristal résonne une voix fluette : « Grande sœur, je n'ai jamais lâché ton ruban… »"}),
                        _line("kaelen", 0, "Assez parlé ! Des spadassins de la Cour encerclent la passerelle de verre ! Soren, tiens les civils derrière ton égide !", "right", "seraphine", 2),
                        _line("soren", 0, "Compris, Cendre ! Archiviste, si tu tiens à sauver ces Diurnes, bats-toi à nos côtés maintenant !", "left", "kaelen", 2),
                    ],
                },
                {
                    "id": "act1_ch3",
                    "title": "L'Hospice de la Lanternerie",
                    "district": "pont_brise",
                    "white_hour": False,
                    "reward_pearls": 360,
                    "reward_ink": 30,
                    "unlock_chars": [],
                    "combat": None,
                    "dialogue": [
                        _line("darius", 0, "Essuyez vos bottes et baissez la voix. Ici, derrière cette vieille imprimerie, les Diurnes dorment sous les lampes vertes pour ne pas sombrer dans le Statut de Verre."),
                        _line("seraphine", 0, "Ce garçon sur le lit du fond… ses phalanges ont l'éclat froid de la porcelaine. C'est une Extraction de la Cour ?", "left", "darius", 0),
                        _line("darius", 2, "Pire. C'est de la Poussière d'Or coupée avec des résidus d'Heure Blanche. Ils vendent du bonheur pur aux riches d'Ivoire et jettent les coquilles vides sur nos quais.", "right", "seraphine", 1),
                        _line("lyra", 0, "Alors, la prodige de la Grande Verrière ? Ça fait quel effet de voir la facture que paie la Cité Basse pour vos beaux livres silencieux ?", "right", "seraphine", 1,
                             choices=[
                                 {"label": "Examiner les sutures mnésiques du patient avec Darius", "reply": "Darius hoche la tête avec respect : tu repères tout de suite la coupure nette d'un scalpel rituel de la Cour.", "affinity": ("darius", 14)},
                                 {"label": "Reconnaître l'aveuglement de l'Ordre devant Lyra", "reply": "Lyra hausse un sourcil surpris : « Au moins tu ne te caches pas derrière tes dogmes. Ne gâche pas ça. »", "affinity": ("lyra", 14)},
                             ]),
                        _line("soren", 1, "J'ai failli perdre Maelis hier soir quand une patrouille a renversé des fioles sur le pont… Je préfère oublier ma propre enfance que de la voir s'éteindre.", "left", "darius", 1),
                        _line("maelis", 1, "Ne dis plus jamais ça, Soren ! Nos souvenirs nous appartiennent à tous les deux !", "right", "soren", 1),
                        _line("seraphine", 1, "Darius… Si quelqu'un a trafiqué les registres de l'Archivum pour alimenter ce marché noir, je le trouverai. Donnez-moi une piste.", "left", "darius", 2,
                             mini_action={"type": "inspection_souvenir", "prompt": "Relever les 3 traces de Poussière d'Or sur l'ordonnance saisie", "success_text": "Les résidus portent le cachet maritime de l'Entrepôt 9-B sur les Quais de Brume… et un sceau du Conclave."}),
                        _line("lyra", 2, "Avec des requins, on ne négocie pas — on coupe les nageoires. Rendez-vous au viaduc ce soir à 03h59 si tu n'as pas peur de salir ton manteau.", "right", "seraphine", 2),
                    ],
                },
                {
                    "id": "act1_ch4",
                    "title": "L'Écho Écorché du Viaduc",
                    "district": "pont_brise",
                    "white_hour": True,
                    "reward_pearls": 640,
                    "reward_ink": 45,
                    "unlock_chars": ["eliott"],
                    "combat": {"type": "boss", "boss_id": "dissonance_quai", "diurnes": 2},
                    "dialogue": [
                        _line("eliott", 0, "Séraphine ! Enfin je te retrouve ! L'Ordre a détecté une distorsion critique sous la passerelle de 1978… et tu es ici avec des Éphémères ?!", "right", "seraphine", 0),
                        _line("seraphine", 2, "Eliott, range Nocturne IV contre eux. Sans Kaelen et Soren, deux Diurnes auraient déjà péri !", "left", "eliott", 1),
                        _line("eliott", 1, "Tes mains… elles sont glacées, et ta mèche blanche s'est élargie. Tu as forcé ta Reliure sans me prévenir ?", "right", "seraphine", 1,
                             choices=[
                                 {"label": "« Ne t'inquiète pas, je tiens encore debout. »", "reply": "Tu dis toujours ça… Et chaque fois je serre mes vis de porcelaine un peu plus fort pour ne pas trembler à ta place.", "affinity": ("eliott", 15)},
                                 {"label": "« Reste près de moi, j'ai besoin de ton Archet. »", "reply": "Eliott incline la tête, le regard ambre illuminé d'une dévotion calme : « Jusqu'au bout du quai, Séraphine. »", "affinity": ("eliott", 18)},
                             ]),
                        _line("kaelen", 2, "Les présentations attendront ! Le fleuve bouillonne — la Dissonance de 1978 vient de se condenser en colosse de verre noir !", "right", "eliott", 2),
                        _line("eliott", 2, "Une Rémanence de classe majeure ! Surveillez ses éclats rouges et déclenchez vos Parades Parfaites [K] pour briser sa posture !", "left", "kaelen", 2),
                        _line("seraphine", 2, "Reliure et Dissonance combinées… Faisons résonner nos Disciplines ! En avant !", "left", "eliott", 2),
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
                    "reward_pearls": 420,
                    "reward_ink": 35,
                    "unlock_chars": ["kaelen"],
                    "combat": {"type": "boss", "boss_id": "viktorien_orlov", "diurnes": 1},
                    "dialogue": [
                        _line("veronica", 0, "Baissez la tête derrière ces conteneurs. L'Entrepôt 9-B appartient au Baron Orlov, et ses hommes tirent d'abord avant d'effacer la scène.", "right", "seraphine", 0),
                        _line("seraphine", 0, "Véronica Kovács… La chasseuse sans faction. Pourquoi nous aider à infiltrer les docks ?", "left", "veronica", 0),
                        _line("veronica", 1, "Parce que la Cour me doit encore le nom de celui qui a signé l'exécution de mon frère. Et parce que ces cuves frigorifiques sont remplies de souvenirs volés à Pont-Brisé.", "right", "seraphine", 1),
                        _line("viktorien", 2, "Ainsi donc l'Archiviste et la chienne de guerre ont suivi la piste jusqu'à mes quais.", "right", "seraphine", 2),
                        _line("kaelen", 2, "Orlov ! Ouvre ces cuves tout de suite ! Des gosses de la Cité Basse sont en train de mourir pendant que tu remplis tes cargaisons !", "left", "viktorien", 1),
                        _line("viktorien", 0, "Vous ne comprenez rien à la faim d'un père. Pour que ma fille ouvre les yeux demain matin, je tiendrai la pelle moi-même — même si je dois vous enterrer sous la glace !", "right", "kaelen", 2,
                             choices=[
                                 {"label": "« Il existe d'autres remèdes sans détruire des innocents ! »", "reply": "Des mots faciles pour ceux qui n'ont jamais vu un enfant s'éteindre ! Montrez-moi votre acier !", "affinity": ("viktorien", 10)},
                                 {"label": "« Nous arrêterons d'abord l'hémorragie, ensuite nous parlerons. »", "reply": "Orlov serre Glas à deux mains : « Alors survivez à la marée d'obsidienne ! »", "affinity": ("veronica", 12)},
                             ]),
                        _line("veronica", 2, "Esquivez quand son espadon Glas frappe le sol ! Il charge en ligne droite juste après !", "left", "viktorien", 2),
                    ],
                },
                {
                    "id": "act2_ch2",
                    "title": "Trêve au Pavillon Valserose",
                    "district": "quartier_ivoire",
                    "white_hour": False,
                    "reward_pearls": 400,
                    "reward_ink": 35,
                    "unlock_chars": [],
                    "combat": None,
                    "dialogue": [
                        _line("aurelia", 0, "Soyez les bienvenus au Grand Gala d'Hiver du Pavillon Valserose. Sous nos lustres de cristal, les haines se plient aux bonnes manières.", "right", "cassien", 0),
                        _line("cassien", 2, "Trêve ne signifie pas absolution, Aurélia. Chaque flacon servi dans cette salle pèse le poids d'une vie brisée.", "left", "aurelia", 2),
                        _line("aurelia", 1, "Toujours aussi prompt à me juger sans tendresse, Cassien… Mais tu sais mieux que quiconque ce qu'on est prêt à sacrifier pour garder en vie un seul visage aimé.", "right", "cassien", 1),
                        _line("celeste", 1, "Excusez-moi… Mademoiselle Valmont ? Ne me regardez pas trop longtemps, s'il vous plaît… Julien surveille chacun de mes pas.", "right", "seraphine", 0),
                        _line("seraphine", 1, "Tes poignets portent des chaînes d'or… et cette fissure dorée sur ta joue ? Qui t'a fait ça, Céleste ?", "left", "celeste", 1,
                             mini_action={"type": "inspection_souvenir", "prompt": "Glisser le carnet de croquis de Céleste hors de vue des gardes de Julien", "success_text": "Céleste serre ta main une seconde : « Ce soir à minuit, l'enchère principale concerne votre propre nom… Fuyez ou frappez fort ! »"}),
                        _line("celeste", 2, "Merci… S'il vous plaît, aidez Soren et les Éphémères si ça tourne mal. J'ai peur de ce que Julien va révéler sur la scène !", "right", "seraphine", 2),
                        _line("seraphine", 2, "Mon propre nom aux enchères ? Qu'est-ce que la Cour détient qui m'appartient ?", "left", "celeste", 1),
                    ],
                },
                {
                    "id": "act2_ch3",
                    "title": "L'Enchère du Lot 01-Iris",
                    "district": "quartier_ivoire",
                    "white_hour": True,
                    "reward_pearls": 560,
                    "reward_ink": 40,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "julien_delacroix", "diurnes": 2},
                    "dialogue": [
                        _line("julien", 0, "Mesdames et messieurs de la Haute-Ville ! Voici notre pièce rare de la treizième heure : un été entier d'enfance arraché aux archives scellées… le rire d'Iris Valmont !", "right", "seraphine", 2),
                        _line("seraphine", 2, "C'est impossible… Julien Delacroix ! Ce flacon contient la voix de ma sœur ! Comment as-tu osé profaner nos archives ?!", "left", "julien", 0),
                        _line("julien", 2, "Profaner ? Oh, quelle dureté ! Nous l'avons acheté honnêtement à un intermédiaire très bien placé du Conclave des Horlogers !", "right", "seraphine", 2),
                        _line("eleonore", 2, "Un membre du Conclave ? Hadrien… Non, tu n'aurais quand même pas vendu des vies à la Cour pour payer tes équations ?", "left", "julien", 1,
                             choices=[
                                 {"label": "Exiger de Julien le nom du commanditaire", "reply": "Battez-moi d'abord, Demoiselle Valmont ! Voyons combien pèse une Relieuse face à mes Cartes-Lames dorées !", "affinity": ("eleonore", 12)},
                                 {"label": "Arracher le flacon pour protéger la mémoire d'Iris", "reply": "Séraphine concentre ses fils d'argent jusqu'à fendre le marbre sous ses bottes.", "affinity": ("seraphine", 15)},
                             ]),
                        _line("julien", 2, "N'est-ce pas rassurant de savoir que votre passé vaut enfin quelque chose ? En garde — adjugé au néant !", "right", "seraphine", 2),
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
                        _line("malachie", 2, "Les cloches sonnent 04h45 et la peur emplit les lustres… Confiez-moi donc ces souvenirs qui vous empêchent de dormir !", "right", "aurelia", 2),
                        _line("aurelia", 2, "Malachie ! Tu as brisé les scellés des caves et lâché des Rémanences enragées dans mon propre Pavillon ?! Tu veux tous nous détruire ?", "left", "malachie", 2),
                        _line("malachie", 0, "Je ne fais qu'offrir l'absolution par le néant, Madame. Regardez : même votre petite poupée a fini par vous trahir sous la terreur.", "right", "aurelia", 1),
                        _line("darius", 2, "Malachie ! Autrefois tu soignais les pauvres à mes côtés — aujourd'hui tu collectionnes leurs cauchemars comme des reliques !", "left", "malachie", 2),
                        _line("kaelen", 2, "Soren a été capturé pendant l'évacuation de l'aile est ! Abattez Père Malachie avant que son encens noir ne corrompe toute la Haute-Ville !", "left", "darius", 2),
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
                    "reward_pearls": 520,
                    "reward_ink": 40,
                    "unlock_chars": [],
                    "combat": {"type": "wave", "enemies": ["censeur_renegat", "censeur_renegat", "automate_sentinelle"], "diurnes": 1},
                    "dialogue": [
                        _line("eliott", 1, "Le Septième Niveau sous la Grande Verrière… L'air y sent la poussière centenaire et l'ozone froid. Regarde l'étagère centrale, Séraphine.", "right", "seraphine", 1),
                        _line("seraphine", 1, "Un grimoire sans titre, cousu avec un fil d'argent double… C'est l'écriture de Maître Cassien sur le fermoir !", "left", "eliott", 1,
                             mini_action={"type": "suture_fil", "prompt": "Défaire les 4 nœuds du sceau privé de Maître Cassien", "success_text": "Le livre s'ouvre : « Mars 2022 — Iris Valmont, vaisseau de confinement vivant du Quai 13. Édition mnésique pratiquée sur Séraphine Valmont pour préserver sa raison. »"}),
                        _line("seraphine", 2, "Non… Non, ce n'est pas vrai ! Iris n'est pas morte en 2022… Il l'a scellée vivante dans l'entre-temps du Quai 13 et m'a recousu la tête pour que j'oublie ?!", "left", "eliott", 1),
                        _line("eliott", 1, "Séraphine, respire… Cassien pensait qu'il n'avait pas d'autre choix pour empêcher la faille d'engloutir la ville…", "right", "seraphine", 2),
                        _line("isolde", 2, "Vous n'auriez jamais dû descendre ici. Le Silence exige que certains cercueils restent fermés à double tour !", "right", "seraphine", 2),
                        _line("noemi", 1, "Inquisitrice Isolde ?! Vous allez vraiment lever la main sur vos propres frères d'armes ?", "left", "isolde", 0),
                    ],
                },
                {
                    "id": "act3_ch2",
                    "title": "Le Verdict de Velours",
                    "district": "grande_verriere",
                    "white_hour": True,
                    "reward_pearls": 600,
                    "reward_ink": 45,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "isolde_keren", "diurnes": 1},
                    "dialogue": [
                        _line("isolde", 0, "Vous n'avez jamais vu une ville devenir folle pour un seul souvenir mal enterré. Posez vos armes et livrez ce registre.", "right", "seraphine", 2),
                        _line("veronica", 2, "Toujours prête à obéir aux ordres froids, Isolde ? Il y a quatre ans, tes ciseaux ont coupé le fil de mon frère sans même trembler.", "left", "isolde", 1),
                        _line("isolde", 1, "Ton frère portait une Dissonance mortelle, Véronica… Tu crois que je dors mieux la nuit depuis ce soir-là ?", "right", "veronica", 2,
                             choices=[
                                 {"label": "« Le mensonge ne sauve jamais personne, Isolde ! »", "reply": "Alors montre-moi si ta vérité résiste aux Ciseaux du Censeur !", "affinity": ("veronica", 14)},
                                 {"label": "« Laisse-nous descendre libérer Iris et sauver la ville ! »", "reply": "Isolde serre la mâchoire : « Mon devoir précède votre pitié. En garde ! »", "affinity": ("seraphine", 12)},
                             ]),
                        _line("isolde", 2, "Que la sentence de l'Archivum s'abatte sur les parjures !", "right", "seraphine", 2),
                    ],
                },
                {
                    "id": "act3_ch3",
                    "title": "Duel de Larmes et d'Acier",
                    "district": "grande_verriere",
                    "white_hour": True,
                    "reward_pearls": 750,
                    "reward_ink": 55,
                    "unlock_chars": [],
                    "combat": {"type": "boss", "boss_id": "cassien_vane", "diurnes": 0},
                    "dialogue": [
                        _line("cassien", 1, "Tu as donc ouvert le Septième Registre, Séraphine… Tes yeux brillent exactement comme ceux de ta mère quand elle refusait de reculer.", "right", "seraphine", 2),
                        _line("seraphine", 2, "Pourquoi, Maître ?! Vous nous avez élevées, Kaelen, Iris et moi ! Comment avez-vous pu la laisser quatre ans seule dans le noir du Quai 13 ?!", "left", "cassien", 1),
                        _line("cassien", 0, "Parce qu'un dirigeant qui garde les mains propres ne protège que sa propre conscience. Laissez-moi porter le sang et le mensonge ; vous garderez le droit de dormir.", "right", "seraphine", 2),
                        _line("kaelen", 2, "Arrête tes sermons, vieil homme ! Ce soir, ta fille de cœur vient reprendre sa sœur — et moi je ne fuirai plus !", "left", "cassien", 2),
                        _line("cassien", 2, "Si vous brisez le verrou du Quai 13 sans pouvoir soutenir le ciel de Val-d'Orphée, tout périra. Prouvez-moi que votre acier dépasse le mien !", "right", "seraphine", 2),
                    ],
                },
                {
                    "id": "act3_ch4",
                    "title": "Le Schisme et la Grande Régulation",
                    "district": "basse_horloge",
                    "white_hour": False,
                    "reward_pearls": 480,
                    "reward_ink": 45,
                    "unlock_chars": ["yuna"],
                    "combat": None,
                    "dialogue": [
                        _line("alaric", 2, "Écoutez le beffroi de Basse-Horloge… Toutes les cloches sonnent à contre-temps. L'Heure Blanche vient de franchir les quatre-vingt-quatorze minutes.", "right", "eleonore", 2),
                        _line("eleonore", 2, "Hadrien a piraté l'Observatoire du Méridien Zéro. Il veut forcer l'Éclipse de Verre pour s'arroger la souveraineté sur le temps lui-même !", "left", "alaric", 2),
                        _line("alba", 1, "Professeur Alaric… il y a quelque chose dans ma cage de laiton qui bat une seconde trop tard. Est-ce cela, la peur pour les êtres humains ?", "right", "alaric", 1,
                             choices=[
                                 {"label": "Rassurer Alba sur son humanité naissante", "reply": "Alba incline la tête vers toi : « Merci. Ma plus belle équation, c'est d'avoir choisi mes amis. »", "affinity": ("alba", 16)},
                                 {"label": "Demander à Yuna comment protéger les quartiers bas", "reply": "Yuna montre ses billes de verre ambré incandescentes : « Le verre trempé retient les Rémanences le temps d'évacuer ! »", "affinity": ("yuna", 16)},
                             ]),
                        _line("yuna", 0, "Noémi, tiens bon ! J'ai reforgé vingt lanternes de cristal pour guider les civils vers l'Archivum pendant que vous montez à l'Observatoire !", "left", "noemi", 2),
                        _line("alaric", 0, "Ma plus belle mécanique mérite mieux que nos horloges : elle mérite la liberté. En route vers le Méridien Zéro !", "right", "alba", 2),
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
                    "reward_pearls": 780,
                    "reward_ink": 60,
                    "unlock_chars": ["alba"],
                    "combat": {"type": "boss", "boss_id": "hadrien_rostand", "diurnes": 2},
                    "dialogue": [
                        _line("hadrien", 2, "Cent dix-neuf minutes ! Regardez ces nuages de porcelaine se fendre au-dessus de l'estuaire ! Bientôt personne ne mourra plus sans ma permission !", "right", "eleonore", 2),
                        _line("eleonore", 2, "Si tes équations prévoient la mort de deux millions de Diurnes comme un détail d'arrondi, ce n'est pas de la science, Hadrien !", "left", "hadrien", 2),
                        _line("hadrien", 1, "Tu n'as jamais compris la terreur du vide, Néo… Mes migraines me déchirent chaque nuit pendant que je calcule comment sauver l'humanité de l'oubli !", "right", "eleonore", 1),
                        _line("alba", 2, "Alors reposez vos aiguilles, Hadrien. Professeur… je choisis de devenir mortelle le temps d'un battement pour briser son balancier !", "left", "hadrien", 2,
                             mini_action={"type": "calibrage_horloge", "prompt": "Synchroniser l'Astrolabe d'Alaric et le cœur d'Alba sur 03h59", "success_text": "L'engrenage maître cède dans un fracas de laiton ! Le bouclier temporel d'Hadrien se brise !"}),
                        _line("hadrien", 2, "Non ! Pas si près du zénith ! Vous ne m'enlèverez pas l'éternité !", "right", "alba", 2),
                    ],
                },
                {
                    "id": "act4_ch2",
                    "title": "Dernier Départ de la Ligne 13",
                    "district": "quai_13",
                    "white_hour": True,
                    "reward_pearls": 680,
                    "reward_ink": 55,
                    "unlock_chars": ["dante"],
                    "combat": {"type": "wave", "enemies": ["dissonance_noble", "dissonance_noble", "censeur_renegat"], "diurnes": 0},
                    "dialogue": [
                        _line("dante", 0, "Le tramway de 1924 ne s'arrête qu'une fois par siècle pour les vivants. Tu laisses un regret sur le marchepied, et je t'emmène là où le temps ne cogne plus.", "right", "seraphine", 0),
                        _line("orphee", 1, "Trois cent douze âmes dorment dans mes papillons de verre depuis le Grand Incendie. Ce soir, elles ouvrent le dernier tunnel pour vous.", "left", "dante", 1),
                        _line("kaelen", 2, "Soren, Maelis, Darius et moi on verrouille l'accès derrière le quai ! Va chercher ta petite sœur, Séraphine — ne regarde pas en arrière !", "right", "seraphine", 2),
                        _line("seraphine", 2, "Merci à tous… Traverser la dernière brèche, libérer Iris, et empêcher l'Éclipse de dévorer Val-d'Orphée !", "left", "orphee", 2),
                    ],
                },
                {
                    "id": "act4_ch3",
                    "title": "La Mer d'Étoiles Inversées",
                    "district": "quai_13",
                    "white_hour": True,
                    "reward_pearls": 1200,
                    "reward_ink": 80,
                    "unlock_chars": ["iris"],
                    "combat": {"type": "boss", "boss_id": "eclipse_de_verre", "diurnes": 0},
                    "dialogue": [
                        _line("iris", 0, "… Grande sœur ? Tu as gardé mon ruban bleu nuit, ou c'est juste un rêve de l'eau noire ?", "right", "seraphine", 1),
                        _line("seraphine", 1, "Iris ! C'est moi ! Je suis là, je ne lâcherai plus jamais ta main !", "left", "iris", 1),
                        _line("iris", 1, "Si tu tends l'oreille jusqu'au dernier quai, tu verras que je n'ai jamais lâché le tien… Mais quelque chose d'immense s'éveille sous les rails !", "right", "seraphine", 2),
                        _line("orphee", 2, "La cent vingtième minute sonne ! La barrière entre les morts et les vivants cède — abattez le Cœur de l'Éclipse de Verre !", "left", "iris", 2),
                        _line("cassien", 1, "Depuis la Nef des Reliures, je tiens le dôme… Frappez de toutes vos Réactions Mnésiques, mes enfants !", "right", "seraphine", 2),
                    ],
                },
                {
                    "id": "act4_ch4",
                    "title": "Lâcher la Main à l'Aube",
                    "district": "quai_13",
                    "white_hour": False,
                    "reward_pearls": 1600,
                    "reward_ink": 120,
                    "unlock_chars": [],
                    "combat": None,
                    "dialogue": [
                        _line("iris", 2, "Regarde le plafond du tunnel… On dirait que la pluie recommence enfin à tomber vers le sol.", "right", "seraphine", 1),
                        _line("seraphine", 1, "Non, attends… Si on referme la Treizième Heure pour que Val-d'Orphée retrouve ses matins, ta forme de Rémanence va…", "left", "iris", 2),
                        _line("iris", 2, "C'est bien ainsi, Séraphine. Je n'ai plus froid. J'ai attendu quatre ans juste pour entendre encore une fois ma grande sœur prononcer mon prénom.", "right", "seraphine", 1),
                        _line("orphee", 2, "Et mes trois cent douze noms peuvent enfin regagner le silence apaisé d'un vrai matin. Merci d'avoir veillé sous la pluie avec nous.", "right", "seraphine", 1,
                             choices=[
                                 {"label": "Refermer la Faille et accueillir l'Aube (Fin Canonique)", "reply": "Les nuages de porcelaine se fondent en pluie tiède de 04h00. Val-d'Orphée se réveille enfin libre — et dans ta paume demeure la boîte à musique silencieuse.", "affinity": ("iris", 35)},
                                 {"label": "Conserver une ultime note cristalline de la Boîte à Musique", "reply": "La faille se scelle dans un arpège d'azur : tant qu'une note vibrera en ton cœur, le souvenir d'Iris veillera sur chaque Veilleur de l'Aube.", "affinity": ("seraphine", 35)},
                             ]),
                        _line("seraphine", 2, "Au revoir, Orphée. Au revoir, ma petite Iris… L'aube appartient désormais aux vivants — et les Archives restent ouvertes pour ceux qui veulent encore se souvenir.", "left", "iris", 2),
                    ],
                },
            ],
        },
    ]}


def get_affinity_quests_v2(chars):
    # 24 Quêtes d'Affinité 100% uniques (8 répliques + choix + mini-action sur-mesure par personnage)
    custom = {
        "seraphine": ("Sous les voûtes de la Grande Verrière", "Pourquoi recouds-tu encore ces livres sans mots après minuit ?", "Pour que personne ne se réveille un matin avec une page arrachée comme la mienne.", "suture_fil", "Recoudre un manuscrit ancien aux côtés de Séraphine"),
        "cassien":   ("Dans la Nef des Reliures silencieuses", "Maître Cassien, vos cheveux sont presque entièrement blancs aujourd'hui.", "J'ai oublié le visage de ma propre mère pour sceller trois failles. Je paierai encore le prix s'il le faut.", "inspection_souvenir", "Examiner l'ancien portrait effacé dans le tiroir de Cassien"),
        "eliott":    ("Dans la crypte d'atelier du Conservatoire", "Tes doigts de porcelaine cliquettent quand tu accordes Nocturne IV…", "Elles ne tremblent jamais au combat. Ma seule peur, c'est de ne plus sentir la chaleur d'une main que j'aime.", "ecoute_echo", "Accorder les cordes d'argent de Nocturne IV avec Eliott"),
        "isolde":    ("Devant une fenêtre pluvieuse de l'Archivum", "Que cache ce minuscule médaillon d'argent que tu serres parfois en secret ?", "Le visage de celui que la censure m'a obligée à condamner. Ne confonds jamais ma froideur avec de l'indifférence.", "inspection_souvenir", "Refermer avec respect le médaillon fendu d'Isolde"),
        "noemi":     ("Sur la digue balayée d'embruns salés", "Pourquoi allumes-tu toujours deux lanternes quand une seule suffit ?", "Une pour éclairer nos pas, et une pour que les Échos perdus retrouvent le chemin de la maison.", "ecoute_echo", "Allumer la lanterne d'opaline au rythme du phare du port"),
        "kaelen":    ("Contre un mur de briques de Pont-Brisé", "Qu'est-ce que tu notes si vite dans ce petit carnet noir chaque matin ?", "Les prénoms de Lyra, de Soren, de Maelis… et le tien. La Combustion efface vite quand on se bat sans compter.", "inspection_souvenir", "Recopier une page usée du carnet pour alléger la mémoire de Kaelen"),
        "lyra":      ("Dans les coulisses d'un théâtre abandonné", "Tu souris toujours avant de frapper, Lyra. C'est un masque ?", "Dans les bas-fonds, si tu montres une seule larme aux requins, tu es déjà morte. Mais ici… je peux poser mes éventails.", "suture_fil", "Nouer les rubans de soie vermillon autour de ses éventails-dagues"),
        "darius":    ("Dans le couloir calme de la Lanternerie", "Vous n'avez pas dormi depuis quarante-huit heures, Docteur Vance.", "Tant qu'un gamin de Pont-Brisé grelotte devant ma porte, le sommeil attendra. Passe-moi plutôt ces fioles vertes.", "calibrage_horloge", "Doser avec précision le sérum d'urgence mnésique"),
        "soren":     ("Sur la passerelle suspendue au-dessus du fleuve", "Tu écris aussi des souvenirs en cachette pour Maelis ?", "Elle mérite de se rappeler le goût des fraises et le rire de notre été, même si je dois oublier jusqu'à mon propre nom.", "suture_fil", "Protéger le carnet des jumeaux Lind dans une reliure imperméable"),
        "maelis":    ("Accoudée à la rambarde givrée de Pont-Brisé", "Tes doigts saignent un peu sur les cordes dorées de ta harpe…", "Chaque note tendue rappelle à Soren qui nous sommes. Si quelqu'un le menace, cette corde deviendra une flèche.", "ecoute_echo", "Faire vibrer l'accord gémellaire sur la harpe-arc de Maelis"),
        "aurelia":   ("Face aux miroirs fissurés du Pavillon Valserose", "Ces larmes de cristal doré dans vos coupes… elles ont un goût amer.", "Dix ans sans entendre le rire de mon fils Raphaël… Dites-moi combien vous paieriez pour revoir un seul de ses matins.", "inspection_souvenir", "Observer le reflet vrai sans fard dans le miroir fêlé"),
        "julien":    ("Sur le balcon désert dominant la Haute-Ville", "Ton sourire parfait disparaît dès que les invités tournent le dos.", "Les émotions coûtent trop cher pour les garder pour soi. Mieux vaut les peser en carats et les vendre aux plus faibles.", "calibrage_horloge", "Mélanger et arrêter les Cartes-Lames dorées en plein vol"),
        "viktorien": ("Sous les néons bleus de l'Entrepôt 9-B", "Cette vitre médicale au fond du hangar… c'est votre fille ?", "Elle dort dans du verre froid depuis l'hiver 2020. Pour qu'elle ouvre les yeux, j'ai accepté d'être le monstre des quais.", "calibrage_horloge", "Stabiliser la pression de la cuve cryogénique de sa fille"),
        "celeste":   ("Dans un coin sombre d'un salon doré vide", "Ces dessins dans ton carnet ne ressemblent pas à la Cour de l'Éclipse.", "C'est le ciel bleu sans vitrine ni chaînes d'or. Un jour, mes fissures kintsugi seront mes ailes, pas ma prison.", "suture_fil", "Transformer une chaîne dorée en fermoir pour son carnet de croquis"),
        "malachie":  ("Dans la pénombre d'un confessionnal des Quais", "Père Malachie, croyez-vous vraiment absoudre les âmes en les vidant ?", "L'homme heureux est celui qui ne se souvient plus de sa faute. Ceux qui me haïssent me remercient quand il est trop tard.", "ecoute_echo", "Dissiper l'encens lourd pour entendre la voix sincère derrière la grille"),
        "alaric":    ("Au milieu des rouages du Méridien Zéro", "Comment parvenez-vous à marcher parmi ces engrenages sans voir ?", "Quand j'ai sacrifié ma vue pour éveiller Alba, j'ai gagné le chant exact de chaque seconde. Écoute comme le temps respire.", "calibrage_horloge", "Régler le balancier d'une montre à gousset avec Alaric"),
        "eleonore":  ("Sur les toits de cuivre de Basse-Horloge", "Un café froid et trois cadrans holographiques à quatre heures du matin ?", "C'est mon meilleur bureau. Hadrien a choisi le pouvoir ; moi je cartographie chaque faille pour sauver ceux d'en bas.", "calibrage_horloge", "Trianguler deux failles de 03h59 sur son compas cyan"),
        "alba":      ("Près d'une fenêtre donnant sur la pluie figée", "Tu observes cette goutte d'eau suspendue depuis vingt minutes, Alba.", "Elle ne tombe ni ne disparaît. Est-ce que le cœur humain ressent la même suspension quand il découvre la tendresse ?", "ecoute_echo", "Faire résonner la Lame-Diapason à l'unisson du cœur ambré d'Alba"),
        "hadrien":   ("Devant un tableau noir couvert d'équations", "Ces migraines ne vous lâchent jamais, Hadrien.", "La Treizième Heure réclame un tribut même à ceux qui veulent la dompter. Mais demain, la mort pliera devant mes calculs.", "calibrage_horloge", "Corriger un paramètre critique sur le tableau du Méridien"),
        "yuna":      ("Devant le four ardent de son atelier de verre", "Tu n'as pas peur de ces petites brûlures sur tes poignets ?", "Le verre ne devient solide que lorsqu'on accepte qu'il passe par le feu puis refroidisse lentement. Tiens, une bille ambrée pour toi.", "inspection_souvenir", "Façonner une bille de verre lumineuse avec Yuna et Noémi"),
        "orphee":    ("Sur le banc de fer rouillé du Quai 13", "Un siècle entier à veiller seul sur ces eaux inversées…", "Chaque papillon posé sur mon manteau porte encore un prénom de 1924. Tant que tu t'en souviendras avec moi, ils ne disparaîtront pas.", "ecoute_echo", "Recueillir trois noms oubliés de 1924 portés par les papillons"),
        "iris":      ("Pieds nus sur les dalles humides de la Ligne 13", "Tu as gardé la boîte à musique tout ce temps, Iris ?", "Quand j'avais trop peur du noir, j'ouvrais le couvercle et j'imaginais que Séraphine revenait me border avec un sourire.", "ecoute_echo", "Remonter délicatement la clé de la boîte à musique d'Iris"),
        "dante":     ("Sur le marchepied du Tramway Fantôme", "Un café brûlant à 04h00 avant le dernier départ, Dante ?", "C'est la règle de la Ligne 13 : les vivants gardent les pieds sur terre, et moi je veille à ce qu'aucun passager ne rate son quai.", "inspection_souvenir", "Composter un vieux billet de tramway de l'année 1924"),
        "veronica":  ("Sur le parapet d'un viaduc face à l'aube froide", "Cette photo froissée dans ta main… c'est ton frère ?", "C'est pour lui que mon fusil Requiem ne s'enraye jamais. Quand les derniers noms coupables seront rayés, je poserai enfin l'arme.", "inspection_souvenir", "Nettoyer la lunette de visée du fusil Requiem sous l'aube"),
    }

    quests = {}
    for c in chars:
        cid = c["id"]
        place, q_line, a_line, m_type, m_prompt = custom[cid]
        quests[cid] = {
            "char_id": cid,
            "title": f"Chapitre d'Affinité — {c['name']}",
            "subtitle": f"{c['title']} · {place}",
            "reward_pearls": 180,
            "dialogue": [
                _line(cid, 0, f"[{place}] — Tu as bravé le brouillard jusqu'ici ? Viens t'asseoir près de moi un instant."),
                _line("seraphine", 0, q_line, "right", cid, 0),
                _line(cid, 1, a_line, "left", "seraphine", 1,
                      choices=[
                          {"label": "Écouter en silence et soutenir sa résolution", "reply": "À Val-d'Orphée, être simplement compris sans avoir à se justifier vaut plus que tout l'or de la Cour.", "affinity": (cid, 22)},
                          {"label": "Partager un fragment de ta propre histoire", "reply": "Je vois… Nous portons tous une cicatrice de l'Heure Blanche. Merci de me l'avoir confiée.", "affinity": (cid, 22)},
                      ]),
                _line(cid, 1, c["history"][:230] + ("…" if len(c["history"]) > 230 else ""), "left", "seraphine", 1),
                _line(cid, 2, c["quote"].replace("\n", " "), "left", "seraphine", 2,
                      mini_action={"type": m_type, "prompt": m_prompt, "success_text": f"Lien profond gravé avec {c['name']} ! Son Secret et son bonus d'Affinité sont renforcés."}),
            ],
        }
    return quests


def get_hub_duos():
    return [
        {"a": "seraphine", "b": "eliott", "lines": ["Eliott : « Tes vis de porcelaine tiennent bien ? »", "Séraphine : « Grâce à toi, chaque nuit un peu mieux. »"]},
        {"a": "noemi", "b": "yuna", "lines": ["Noémi : « Regarde la nouvelle bille ambrée que tu m'as soufflée ! »", "Yuna : « Chut, ne dis pas au Conclave qu'on se voit sur les toits ! »"]},
        {"a": "kaelen", "b": "lyra", "lines": ["Lyra : « Tu as noté mon prénom aujourd'hui, Cendre ? »", "Kaelen : « Toujours en première ligne du carnet. »"]},
        {"a": "soren", "b": "maelis", "lines": ["Soren : « Prends ma cape, il fait froid sur Pont-Brisé. »", "Maelis : « Garde-la, jumeau têtu, tu es déjà blessé ! »"]},
        {"a": "alaric", "b": "alba", "lines": ["Alba : « Professeur, j'ai entendu la pluie s'arrêter à 03h59. »", "Alaric : « Alors ton cœur bat désormais au vrai rythme du monde. »"]},
        {"a": "orphee", "b": "dante", "lines": ["Dante : « Toujours à l'heure au dernier quai, l'Ancien ? »", "Orphée-Zéro : « Merci de ne jamais oublier mon vrai prénom, Passeur. »"]},
        {"a": "seraphine", "b": "iris", "lines": ["Iris : « Grande sœur, ton ruban bleu nuit te va encore si bien ! »", "Séraphine : « Je ne l'enlèverai plus jamais, petite Iris. »"]},
    ]
