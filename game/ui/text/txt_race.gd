extends "res://ui/text/txt_race_actions.gd"
## Race-screen text, part 2: top bar, cockpit, banners, captions, hints and
## tooltips. Part 1 (planning, forecast, action checklist) is
## txt_race_actions.gd, inherited here. Use as `Txt.Race.PLAN_SUBMIT`.
## Race-screen authors: append race strings to these two files.

# --- Race screen ---------------------------------------------------------------------
const SKIP_ANIMATION := "Accélérer"
const SPECTATOR := "Vous regardez la course"

# --- Standings / status ---------------------------------------------------------------
const STANDINGS_TITLE := "Course"
const STATUS_WAITING := "en attente"
const STATUS_ACTIVE := "joue"
const STATUS_FINISHED := "arrivé"
const STATUS_BOT := "Ordinateur"
const JOURNAL_TITLE := "Journal de course"
const JOURNAL_EMPTY := "Rien à signaler pour l'instant."
const LAST_LAP := "Dernier tour !"
const ENGINE := "Moteur"
const DECK := "Pioche"
const DISCARD_PILE := "Défausse"
const HAND := "Main"
const PLAYED_CARDS := "Cartes jouées"

## Turn banner: title "Tour de Léa" / "Tour d'Inès".
static func turn_title(name: String) -> String:
	return "Tour %s" % de(name)


## Turn banner subtitle: "1er à jouer sur 4" / "Dernier à jouer".
static func turn_subtitle(index: int, count: int) -> String:
	if count > 1 and index == count - 1:
		return "Dernier à jouer sur %d" % count
	return "%s à jouer sur %d" % ["1er" if index == 0 else "%de" % (index + 1), count]


## "Léa réfléchit…" (bot or remote player acting).
static func thinking(name: String) -> String:
	return "%s réfléchit…" % name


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
const YOUR_TURN := "À toi de jouer"
const HAND_HIDDEN := "Main cachée pendant le tour des autres."
const PLANS_REVEALED := "Plans révélés"
const PLANS_REVEALED_HINT := "Chacun passe le rapport choisi ; les cartes restent face cachée jusqu'à son tour."
const SPECTATOR_HAND := "Course entre ordinateurs : tu vois la main du pilote actif."

const _SPEED_LABELS := {1.0: "Normal", 1.6: "Rapide", 0.0: "Instantané"}
const _HINTS := {
	"plan": "Le levier à gauche fixe ton rapport : c'est aussi le nombre de cartes à jouer. La prévision en haut à droite montre où tu arriverais et ce que coûteraient les virages.",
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


## "−2 Chaleur" / "+1 Chaleur".
static func heat_delta(amount: int) -> String:
	return "%s%d Chaleur" % ["+" if amount > 0 else "−", absi(amount)]


## "2 cartes défaussées".
static func discarded_caption(count: int) -> String:
	return "%d carte%s défaussée%s" % [count, "s" if count > 1 else "", "s" if count > 1 else ""]


## "Léa ne bouge pas ce tour et repasse en 1re".
static func cluttered_sub(player_name: String) -> String:
	return "%s ne bouge pas ce tour et repasse en 1re" % player_name


## "Manche 3".
static func round_title(round_number: int) -> String:
	return "Manche %d" % round_number


## "2 → 4" gear change float.
static func gear_change(from_gear: int, to_gear: int) -> String:
	return "R%d → R%d" % [from_gear, to_gear]


## "Bloqué ! Léa s'arrête derrière".
static func blocked_caption(player_name: String) -> String:
	return "Bloqué ! %s s'arrête derrière : la case visée est pleine" % player_name


## "Max mène le dernier tour".
static func final_lap_sub(player_name: String) -> String:
	return "%s ouvre le dernier tour" % player_name


## "Léa : tour 2 sur 3".
static func lap_caption(player_name: String, lap: int, laps: int) -> String:
	return "%s : tour %d sur %d" % [player_name, lap, laps]


## Corner popup next to the sign: "Limite 3 · Vitesse 6 → −3 Chaleur".
static func corner_popup(ev: Dictionary) -> String:
	var head := "Limite %d · Vitesse %d" % [int(ev.get("limit", 0)), int(ev.get("speed", 0))]
	if not bool(ev.get("ok", true)):
		return head + " → Tête-à-queue !"
	var paid := int(ev.get("heat_paid", 0))
	return head + (" → −%d Chaleur" % paid if paid > 0 else " ✓")


## Spin-out banner subtitle: "Max · virage 2 · +2 Stress · retour en 1re".
static func spin_sub(player_name: String, corner_number: int, stress: int) -> String:
	return "%s · virage %d · +%d Stress · moteur vidé · retour en 1re" % [player_name, corner_number, stress]


## "Léa passe en 1re".
static func gear_set_caption(player_name: String, gear: int) -> String:
	return "%s passe en %s" % [player_name, Txt.gear_name(gear)]


## "Léa franchit l'arrivée !".
static func finish_title(player_name: String) -> String:
	return "%s à l'arrivée !" % player_name


## "Léa termine 1re".
static func rank_caption(player_name: String, rank: int) -> String:
	return "%s termine %s" % [player_name, Txt.UI.rank_label(rank)]


## "Victoire de Léa".
static func winner_sub(player_name: String) -> String:
	return "Victoire %s !" % de(player_name)


## Plan panel title: "Plan de Léa".
static func plan_title(player_name: String) -> String:
	return "Plan %s" % de(player_name)


## Plan speed: "Vitesse 7" / "Vitesse 6 à 12 · 2 Stress ?".
static func plan_speed(low: int, high: int, unknown: int) -> String:
	if unknown <= 0:
		return speed_range(low, high)
	return "%s · %d %s" % [speed_range(low, high), unknown, PLAN_STRESS_UNKNOWN]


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


## Hot-seat hand cover: "Main d'Inès — afficher".
static func hand_cover(player_name: String) -> String:
	return "%s — afficher" % hand_owner(player_name)


## "Les ordinateurs ne répondent plus" toast (bot command refused).
const BOTS_STUCK := "Un ordinateur n'arrive pas à jouer. Ouvre le menu (Échap) pour quitter ou réessayer."
