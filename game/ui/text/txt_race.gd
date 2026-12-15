extends "res://ui/text/txt_race_beats.gd"
## Race-screen text, part 3: top bar, cockpit, banners, hints and tooltips.
## Inherited here: part 1 (planning, forecast, action checklist,
## txt_race_actions.gd) and part 2 (beat captions, txt_race_beats.gd).
## Use as `Txt.Race.PLAN_SUBMIT`. Race-screen authors: append to these files.

# --- Race screen ---------------------------------------------------------------------
const SKIP_ANIMATION := "Passer"

# --- Standings / status ---------------------------------------------------------------
const STANDINGS_TITLE := "Course"
const JOURNAL_TITLE := "Journal de course"
const JOURNAL_EMPTY := "Rien à signaler pour l'instant."
const LAST_LAP := "Dernier tour !"
const ENGINE := "Moteur"
const DECK := "Pioche"
const DISCARD_PILE := "Défausse"
const PLAYED_CARDS := "Cartes jouées"

## Turn banner: title "Tour de Léa" / "Tour d'Inès".
static func turn_title(name: String) -> String:
	return "Tour %s" % de(name)


## Turn banner subtitle: "1er à jouer sur 4" / "Dernier à jouer".
static func turn_subtitle(index: int, count: int) -> String:
	if count > 1 and index == count - 1:
		return "Dernier à jouer sur %d" % count
	return "%s à jouer sur %d" % ["1er" if index == 0 else "%de" % (index + 1), count]


## Journal turn header: "Manche 3 · Tour de Léa".
static func journal_header(round_number: int, name: String) -> String:
	return "Manche %d · %s" % [round_number, turn_title(name)]


# --- Race screen: top bar, cockpit, strip, overlays ------------------------------------
const TIP_MENU := "Menu de la course · Échap\nPause, options, quitter."
const TIP_SKIP := "Passer les animations jusqu'à la prochaine décision"
const TIP_JOURNAL := "Journal de course · J\nTout ce qui s'est passé, phrase par phrase."
const TIP_HELP := "Aide · H\nLes règles de l'étape en cours."
const TIP_SPEED := "Vitesse des animations"
const TIP_ENGINE := "Moteur\nCartes Chaleur encore dans ton moteur. Vide : plus de boost ni de marge dans les virages."
const TIP_DECK := "Pioche\nCartes à piocher. Vide : la défausse est mélangée."
const TIP_DISCARD := "Défausse\nCartes jouées, défaussées ou Chaleur payée."
const SPEED_CAPTION := "VITESSE"
const RECENTER := "Recentrer"
const HELP_EYEBROW := "Aide · règles"
const HELP_PREV := "Précédent"
const HELP_NEXT := "Suivant"
const HELP_CLOSE := "Compris"
const HINT_TITLE := "Astuce"
const HINT_OK := "OK"
const ENGINE_PLUS := "+1 Moteur"
const REFRESH_CAPTION := "Recyclage : la carte revient sur la pioche"


## Caption when Refresh is switched on / off.
static func refresh_toggled_caption(on: bool) -> String:
	return "Recyclage activé : la carte reviendra sur la pioche" if on else "Recyclage désactivé"
const CLUTTERED_TITLE := "Main encombrée !"
const START_TITLE := "Départ !"
const START_SUB := "Que le meilleur pilote gagne"
const ROUND_SUB := "Planification : rapport et cartes, en secret"
const SPIN_TITLE := "Tête-à-queue !"
const FINISH_SUB := "Drapeau à damier !"
const RACE_OVER := "Course terminée"
const PLAN_HINT := "Choisis ton rapport sur le levier, puis les cartes à jouer."
const PLAN_DONE_HINT := "Tu peux encore changer d'avis tant que tout le monde n'a pas validé."
const WATCH_HINT := "Regarde son tour : chaque conséquence s'affiche sur la piste."
const BOTS_THINKING := "Les ordinateurs choisissent leur plan…"
const REVEAL_PROMPT := "C'est à toi d'agir : affiche ta main (les autres regardent ailleurs)."
const SHOW_HAND := "Afficher ma main"
const HAND_HIDDEN := "Main cachée pendant le tour des autres."
const PLANS_REVEALED := "Plans révélés"
const PLANS_REVEALED_HINT := "Chacun passe le rapport choisi ; les cartes restent face cachée jusqu'à son tour."
const SPECTATOR_HAND := "Course entre ordinateurs : tu vois la main du pilote actif."

const _SPEED_LABELS := {1.0: "Normale", 1.6: "Rapide", 0.0: "Instantanée"}
const _HINTS := {
	"plan": "Le levier à gauche fixe ton rapport : c'est aussi le nombre de cartes à jouer. Choisis tes cartes : la prévision apparaît en haut à droite (où tu arriverais, ce que coûteraient les virages).",
	"plan_cluttered": "Trop de Chaleur en main : joue toutes tes cartes jouables et complète avec de la Chaleur. Ta voiture ne bouge pas ce tour et repasse en 1re.",
	"react": "Réaction : refroidis, booste ou utilise tes symboles dans l'ordre de ton choix. Les actions grisées expliquent pourquoi elles sont impossibles.",
	"slipstream": "Aspiration : une voiture est à côté ou juste devant. Survole le bouton pour voir où tu arriverais (fantôme sur la piste).",
	"discard": "Défausse : clique les cartes dont tu ne veux plus. La Chaleur et le Stress ne se défaussent pas.",
	"costs": "Tes améliorations coûtent de la Chaleur : paie-la pour pouvoir avancer. Tu peux refroidir avant.",
	"choice": "Carte à plusieurs valeurs : survole une valeur pour voir où tu arriverais, puis choisis.",
	"watch": "Pendant le tour des autres, tout est public : cartes jouées en bas, conséquences sur la piste, et le journal (J) garde la trace de tout.",
}


## Label of the animation-speed toggle.
static func speed_label(speed: float) -> String:
	for k: float in _SPEED_LABELS.keys():
		if is_equal_approx(k, speed):
			return _SPEED_LABELS[k]
	return _SPEED_LABELS[1.0]


## Strip header: "Cartes jouées · Léa".
static func played_title(player_name: String) -> String:
	return "%s · %s" % [PLAYED_CARDS, player_name]


## "Au tour de Léa de planifier".
static func handoff_plan_title(player_name: String) -> String:
	return "Au tour %s de planifier" % de(player_name)


## "Léa veut modifier son plan".
static func handoff_edit(player_name: String) -> String:
	return "%s veut modifier son plan" % player_name


## Card picker confirm: "Garder 0 carte" / "Valider 2 cartes".
static func picker_confirm(count: int) -> String:
	if count <= 0:
		return "Aucune carte"
	return "Valider %d carte%s" % [count, "s" if count > 1 else ""]


## First-time hint text ("" if unknown key).
static func hint(key: String) -> String:
	return _HINTS.get(key, "")


## Plan panel title: "Plan de Léa".
static func plan_title(player_name: String) -> String:
	return "Plan %s" % de(player_name)


## Plan speed: "Vitesse 7" / "Vitesse 6 à 12 · 2 Stress ?" /
## "Vitesse 8 à 11 · +1 carte surprise" ([param plus]: "+" symbols).
static func plan_speed(low: int, high: int, stress: int, plus: int = 0) -> String:
	var text := speed_range(low, high)
	if stress > 0:
		text += " · %d %s" % [stress, PLAN_STRESS_UNKNOWN]
	if plus > 0:
		text += " · +%d %s" % [plus, "carte surprise" if plus == 1 else "cartes surprises"]
	return text


## "En attente de Max et Zoé".
static func waiting_for(names: Array) -> String:
	if names.is_empty():
		return PLAN_WAITING
	var list: Array[String] = []
	for n: Variant in names:
		list.append(str(n))
	var text := list[0]
	if list.size() > 1:
		text = ", ".join(list.slice(0, list.size() - 1)) + " et " + list[-1]
	return "En attente %s" % de(text)


## "Max joue son tour".
static func watch_title(player_name: String) -> String:
	return "%s joue son tour" % player_name


## Eyebrow "Étape 5 · Réaction".
static func step_eyebrow(step: String) -> String:
	return "Étape %d · %s" % [Txt.step_number(step), Txt.step_name(step)]


## "Main de Léa" / "Main d'Inès".
static func hand_owner(player_name: String) -> String:
	return "Main %s" % de(player_name)


## "Vitesse actuelle : 9".
static func current_speed(speed: int) -> String:
	return "Vitesse actuelle : %d" % speed


## "Tu avancerais jusqu'à la case 34" (ghost hint).
static func ghost_hint(spaces: int) -> String:
	return "+%d case%s : voir le fantôme sur la piste" % [spaces, "s" if spaces > 1 else ""]


const GEAR_TIP := "Rapport\nClique un rapport ou utilise ↑/↓."


## Gear shifter tooltip of gear [param g] (cost: double-shift Heat; reason:
## why it is not allowed, "" if it is).
static func gear_tooltip(g: int, cost: int, cooldown: int, reason: String) -> String:
	var lines: PackedStringArray = ["%s rapport · %d carte%s" % [Txt.gear_name(g).capitalize(), g, "s" if g > 1 else ""]]
	if cost > 0:
		lines.append("Saut de deux rapports : %d Chaleur." % cost)
	lines.append("Refroidissement : %d." % cooldown)
	if reason != "":
		lines.append(reason)
	return "\n".join(lines)


## Standings badge tooltip: "Léa\nRapport 3 · 5 Chaleur au moteur · Tour de piste 1 sur 2".
static func badge_tooltip(player_name: String, gear: int, engine_heat: int, lap: int, laps: int) -> String:
	return "%s\nRapport %d · %d Chaleur au moteur · Tour de piste %d sur %d" % [player_name, gear, engine_heat, lap, laps]


## Quick-start intro title: "Tes améliorations, Léa".
static func upgrades_title(player_name: String) -> String:
	return "Tes améliorations, %s" % player_name


## One dealt upgrade in the quick-start intro: "Régime moteur — <rules>".
static func upgrade_line(title: String, rules: String) -> String:
	return "%s — %s" % [title.to_upper(), rules.replace("\n", " ")]


## Hot-seat prompt title: "À toi, Zoé !".
static func your_turn(player_name: String) -> String:
	return "À toi, %s !" % player_name


## Hot-seat hand cover: "Main d'Inès — afficher".
static func hand_cover(player_name: String) -> String:
	return "%s — afficher" % hand_owner(player_name)


## "Les ordinateurs ne répondent plus" toast (bot command refused).
const BOTS_STUCK := "Un ordinateur n'arrive pas à jouer. Ouvre le menu (Échap) pour quitter ou réessayer."
