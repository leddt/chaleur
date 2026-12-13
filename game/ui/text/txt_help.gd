extends RefCounted
## "Comment jouer" pages and the in-game glossary, in French (paraphrased rules,
## BBCode). Page ids are stable: overview, round, step_SHIFT … step_REPLENISH,
## heat, corners, slipstream, garage.

const Steps := preload("res://ui/text/txt_steps.gd")

const _STEP_BODIES := {
	"SHIFT": "Ton rapport (1 à 4) décide du [b]nombre de cartes[/b] que tu joues ce tour.\n\n• Monter ou descendre d'[b]un[/b] rapport est gratuit.\n• Sauter [b]deux[/b] rapports d'un coup coûte [color={heat}]1 Chaleur[/color].\n• On ne passe jamais directement de la 1re à la 4e.\n\nPlus le rapport est haut, plus tu vas vite… et moins tu peux refroidir ton moteur.",
	"PLAY": "Choisis en secret autant de cartes que ton rapport (2 cartes en 2e, 3 en 3e…). Les étapes 1 et 2 se jouent ensemble : tout le monde planifie en même temps, puis les plans sont révélés.\n\n• Les cartes [color={heat}]Chaleur[/color] ne se jouent pas.\n• Les cartes [color={stress}]Stress[/color] se jouent : elles valent une carte Vitesse surprise.\n\n[b]Main encombrée[/b] : s'il te manque des cartes jouables, joue-les toutes et complète avec de la Chaleur. Ta voiture ne bouge pas ce tour et repasse en 1re.",
	"REVEAL": "À ton tour, tes cartes sont retournées.\n\n• Chaque [color={stress}]Stress[/color] retourne des cartes de ta pioche jusqu'à une carte Vitesse, qui s'ajoute à ta vitesse.\n• Ta [b]Vitesse[/b] est la somme de tes cartes : tu avances d'exactement autant de cases.\n\nLes autres voitures ne bloquent pas ton passage, mais si la case d'arrivée est pleine, tu t'arrêtes sur la première case libre derrière.",
	"ADRENALINE": "La voiture [b]en dernière position[/b] (les deux dernières si la course a commencé avec 5 voitures ou plus) reçoit de l'Adrénaline pour ce tour :\n\n• [color={adrenaline}]+1 case[/color] de déplacement, qui compte aussi comme +1 de Vitesse aux virages ;\n• [color={cool}]+1 refroidissement[/color].\n\nÀ utiliser pendant la Réaction, sinon c'est perdu.",
	"REACT": "Utilise tes options, dans l'ordre de ton choix :\n\n• [color={cool}]Refroidir[/color] : remets des cartes Chaleur de ta main dans ton moteur (3 en 1re, 1 en 2e, 0 en 3e et 4e, +1 avec l'Adrénaline).\n• [color={boost}]Boost[/color] (une fois par tour) : paie 1 Chaleur, retourne des cartes jusqu'à une carte Vitesse et avance d'autant. Le boost compte dans ta Vitesse aux virages.\n• Les symboles de tes améliorations (module Garage).\n\nLes actions marquées [color={danger}]obligatoires[/color] doivent être réglées avant de terminer.",
	"SLIPSTREAM": "Si, après ta Réaction, tu es [b]à côté[/b] d'une voiture ou [b]juste derrière[/b] (une case derrière), tu peux profiter de son aspiration : avance de [color={slip}]2 cases[/color].\n\n• L'aspiration n'augmente pas ta Vitesse pour les virages, mais les virages franchis comptent quand même.\n• Impossible au dernier tour si cela te fait franchir l'arrivée.",
	"CORNER": "Pour chaque ligne de virage franchie ce tour, compare ta [b]Vitesse[/b] à la [b]limite[/b] du virage.\n\n• Vitesse ≤ limite : rien à payer.\n• Sinon, paie la différence en [color={heat}]Chaleur[/color].\n• Pas assez de Chaleur ? [color={danger}]Tête-à-queue[/color] : tu vides ton moteur, tu recules avant le virage, tu prends 1 Stress (2 en 3e ou 4e) et tu repasses en 1re.",
	"DISCARD": "Tu peux défausser n'importe quelles cartes de ta main pour préparer les prochains tours, sauf les cartes [color={heat}]Chaleur[/color] et [color={stress}]Stress[/color] : celles-là restent coincées.\n\nGarder ses grosses cartes pour une longue ligne droite, ou se débarrasser des petites ? À toi de voir.",
	"REPLENISH": "Tes cartes jouées vont dans ta défausse, puis tu pioches jusqu'à avoir [b]7 cartes[/b] en main.\n\nQuand ta pioche est vide, ta défausse est mélangée pour en former une nouvelle : la Chaleur payée finit donc par revenir dans ta main.",
}

const _PAGES := [
	{"id": "overview", "title": "La course",
		"body": "[b]Chaleur[/b] est une course de voitures où l'on pilote avec des cartes. Le premier à franchir la ligne d'arrivée après le nombre de tours prévu gagne.\n\nTon moteur contient des cartes [color={heat}]Chaleur[/color]. Aller vite, sauter des rapports ou prendre un virage trop rapidement fait passer cette Chaleur dans ton paquet, où elle encombre ta main. Tout l'art est de doser : pousser quand ça paie, refroidir quand il le faut.\n\nChaque joueur a son paquet : cartes Vitesse 1 à 4, quelques cartes de départ et du [color={stress}]Stress[/color]. Tu complètes ta main à 7 cartes à la fin de chaque tour."},
	{"id": "round", "title": "Une manche",
		"body": "Chaque manche se joue en deux temps.\n\n[b]1. Planification[/b] (étapes 1 et 2) : tout le monde choisit en secret son rapport et ses cartes, en même temps.\n\n[b]2. Résolution[/b] (étapes 3 à 9) : on joue une voiture à la fois, de la première à la dernière. Chaque pilote révèle ses cartes, avance, réagit, profite éventuellement de l'aspiration, paie ses virages, défausse et complète sa main.\n\nLe bandeau du haut montre toujours l'étape en cours ; les étapes sautées sont grisées avec la raison."},
	{"id": "heat", "title": "La Chaleur",
		"body": "La Chaleur, c'est ton moteur qui chauffe. Tu commences avec quelques cartes Chaleur dans ton moteur (6 en général).\n\n[b]Ce qui coûte de la Chaleur[/b] (moteur → défausse) :\n• sauter deux rapports ;\n• le boost ;\n• dépasser la limite d'un virage ;\n• certaines améliorations.\n\n[b]Comment s'en débarrasser[/b] : en refroidissant pendant la Réaction, surtout en 1re (3 cartes) et en 2e (1 carte).\n\nUne carte Chaleur dans ta main ne se joue pas et ne se défausse pas : elle te prive d'une vraie carte. Moteur vide = plus de boost, plus de marge dans les virages."},
	{"id": "corners", "title": "Les virages",
		"body": "Chaque virage a une [b]ligne[/b] et une [b]limite de vitesse[/b] (le chiffre dans le panneau rond).\n\nÀ l'étape 7, pour chaque ligne franchie ce tour, dans l'ordre :\n• Vitesse ≤ limite : tout va bien.\n• Vitesse > limite : paie l'excédent en [color={heat}]Chaleur[/color].\n• Impossible de payer : [color={danger}]tête-à-queue[/color]. Tu vides ton moteur, tu reviens juste avant le virage, tu prends du [color={stress}]Stress[/color] et tu repasses en 1re.\n\nTa Vitesse compte tes cartes, le boost et l'Adrénaline, mais pas l'aspiration. Au dernier tour, les virages après l'arrivée sont ignorés."},
	{"id": "slipstream", "title": "L'aspiration",
		"body": "Coller une autre voiture, ça aide ! À l'étape 6, si tu es à côté d'une voiture ou exactement une case derrière, tu peux avancer de [color={slip}]2 cases[/color] gratuitement.\n\n• Ça ne compte pas dans ta Vitesse pour les virages… mais les lignes franchies seront vérifiées.\n• Les voitures déjà au Podium ne comptent plus.\n• Pas d'aspiration pour franchir l'arrivée au dernier tour.\n\nAstuce : finir sa Réaction juste derrière quelqu'un avant une ligne droite, c'est souvent 2 cases gratuites."},
	{"id": "garage", "title": "Le Garage",
		"body": "Le module Garage remplace tes cartes de départ par des [b]améliorations[/b] choisies avant la course, par repêchage : chacun prend une carte à la fois dans un marché commun, sur trois rondes.\n\nLes améliorations portent des [b]symboles[/b] :\n• [color={danger}]obligatoires[/color] : Chaleur à payer, mise au rebut, limite ajustée, retournement ;\n• [b]optionnels[/b] : refroidissement, récupération, aspiration renforcée, anti-stress, recyclage, jeu direct, accélération.\n\nLes coûts obligatoires se règlent avant de bouger ; les options s'utilisent pendant la Réaction, depuis la liste d'actions. Chaque option est un choix : rien ne se déclenche tout seul."},
]

const _GLOSSARY := [
	["Manche", "Un passage complet : planification de tous, puis résolution voiture par voiture."],
	["Tour de piste", "Une boucle complète du circuit. La course en compte généralement 2."],
	["Rapport", "Le rapport de vitesse, de 1 à 4 : c'est aussi le nombre de cartes à jouer."],
	["Vitesse", "La somme de tes cartes révélées (+ boost et Adrénaline)."],
	["Chaleur", "Les cartes de ton moteur. Aller trop vite les fait passer dans ton paquet."],
	["Moteur", "Ta réserve de Chaleur. Vide, tu ne peux plus booster ni absorber un virage trop rapide."],
	["Refroidissement", "Remettre des cartes Chaleur de ta main dans ton moteur."],
	["Stress", "Carte jouable qui devient une carte Vitesse surprise une fois révélée."],
	["Boost", "Une fois par tour : 1 Chaleur pour retourner une carte Vitesse de plus."],
	["Adrénaline", "Bonus de la dernière voiture : +1 case et +1 refroidissement."],
	["Aspiration", "+2 cases en collant une autre voiture."],
	["Limite de vitesse", "Vitesse maximale d'un virage sans payer de Chaleur."],
	["Tête-à-queue", "Virage raté faute de Chaleur : recul, Stress et retour en 1re."],
	["Bloqué", "Case d'arrivée pleine : tu t'arrêtes derrière les voitures."],
	["Main encombrée", "Trop de Chaleur en main pour jouer tes cartes : la voiture ne bouge pas."],
	["Pioche", "Ton paquet face cachée. Vide, la défausse est remélangée."],
	["Défausse", "Tes cartes jouées ou écartées, face visible."],
	["Ligne de course", "Le côté de la piste qui donne la priorité quand deux voitures sont côte à côte."],
	["Podium", "Les voitures arrivées sortent de la piste et prennent leur rang."],
	["Amélioration", "Carte du module Garage, avec des symboles d'effets."],
]


## Help page {id, title, body} for [param id] (empty dict if unknown).
static func page(id: String) -> Dictionary:
	for p: Dictionary in pages():
		if p["id"] == id:
			return p
	return {}


## Every help page, in reading order: overview, round, the 9 steps, then topics.
static func pages() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	out.append(_colored(_PAGES[0]))
	out.append(_colored(_PAGES[1]))
	for key: String in Steps.ORDER:
		out.append(_colored({
			"id": "step_" + key,
			"title": "%d · %s" % [Steps.number(key), Steps.long_name(key)],
			"body": _STEP_BODIES[key],
		}))
	for i in range(2, _PAGES.size()):
		out.append(_colored(_PAGES[i]))
	return out


## Help page id to open from step [param step] ("?" button).
static func page_for_step(step: Variant) -> String:
	var key := Steps.key(step)
	return "step_" + key if key != "" else "round"


## Glossary entries [{term, definition}], alphabetical.
static func glossary() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for row: Array in _GLOSSARY:
		out.append({"term": row[0], "definition": row[1]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["term"]) < str(b["term"]))
	return out


static func _colored(p: Dictionary) -> Dictionary:
	var body := str(p["body"]).format({
		"heat": Palette.hex(Look.HEAT), "stress": Palette.hex(Look.STRESS), "cool": Palette.hex(Look.COOLDOWN),
		"boost": Palette.hex(Look.BOOST), "adrenaline": Palette.hex(Look.ADRENALINE),
		"slip": Palette.hex(Look.SLIPSTREAM), "danger": Palette.hex(Look.DANGER),
	})
	return {"id": p["id"], "title": p["title"], "body": body}
