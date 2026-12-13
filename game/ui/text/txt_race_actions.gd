extends RefCounted
## Race-screen text, part 1: planning, forecast and the action checklist of
## a local human's turn. txt_race.gd extends this file, so everything here is
## reached as `Txt.Race.X` too (banners, captions, tooltips live there).

# --- Planning (steps 1–2) -------------------------------------------------------
const PLAN_TITLE := "Planification"
const PLAN_EYEBROW := "Étapes 1 et 2 · en secret"
const PLAN_SUBMIT := "Valider mon plan"
const PLAN_UNDO := "Modifier mon plan"
const PLAN_LOCKED := "Plan validé"
const PLAN_WAITING := "En attente des autres pilotes…"
const PLAN_CLUTTERED := "Main encombrée : joue toutes tes cartes jouables et complète avec de la Chaleur. Ta voiture ne bougera pas."
const PLAN_STRESS_UNKNOWN := "Stress ?"
const PLAN_NO_CORNER := "Aucun virage d'ici là"
const PLANNED := "a planifié ✓"
const PLANNING := "planifie…"

# --- Resolution ---------------------------------------------------------------------
const REACT_TITLE := "Réaction"
const REACT_HINT := "Utilise tes actions dans l'ordre de ton choix, puis termine."
const MANDATORY := "Obligatoire"
const ACTION_COOLDOWN := "Refroidir"
const ACTION_BOOST := "Boost"
const BOOST_DETAIL := "Retourne des cartes jusqu'à une Vitesse · −1 Chaleur"
const ACTION_ADRENALINE := "Adrénaline"
const ADRENALINE_DETAIL := "+1 case (dernière voiture)"
const ACTION_END_REACT := "Terminer la réaction"
const ACTION_SLIPSTREAM_NO := "Non merci"
const SLIPSTREAM_TITLE := "Aspiration"
const SLIPSTREAM_HINT := "Une voiture est juste devant ou à côté : profite de son aspiration."
const DISCARD_TITLE := "Défausse"
const DISCARD_HINT := "Choisis les cartes dont tu ne veux plus (jamais Chaleur ni Stress)."
const ACTION_KEEP_HAND := "Garder ma main"
const COSTS_TITLE := "Coûts à régler"
const COSTS_HINT := "Tes améliorations coûtent de la Chaleur : paie-la (tu peux refroidir avant)."
const ACTION_PAY_COST := "Payer"
const CHOICE_TITLE := "Choisis une valeur"
const CHOICE_HINT := "Cette carte a plusieurs valeurs : choisis la Vitesse qu'elle donne."
const ACTION_DIRECT_PLAY := "Jouer directement"
const ACTION_ACCELERATE := "Accélération"
const ACTION_REFRESH := "Recyclage"
const ACTION_SALVAGE := "Récupérer"
const ACTION_REDUCE_STRESS := "Défausser du Stress"
const ACTION_ON := "Activée"
const ACTION_OFF := "Désactivée"

# --- Action checklist ------------------------------------------------------------------
const BTN_COOLDOWN := "Refroidir"
const BTN_BOOST := "Booster"
const BTN_USE := "Utiliser"
const BTN_CHOOSE := "Choisir"
const BTN_PLAY := "Jouer"
const ACTION_ON_BTN := "Activer"
const ACTION_OFF_BTN := "Désactiver"
const COOLDOWN_DONE := "Tous tes refroidissements de ce tour sont utilisés."
const BOOST_DONE := "Boost utilisé ce tour."
const ADRENALINE_DONE := "Adrénaline utilisée : +1 case."
const COST_DETAIL := "Obligatoire avant de bouger : la Chaleur passe du moteur à la défausse."
const COSTS_PRIMARY := "Régler les coûts"
const COSTS_PRIMARY_REASON := "Paie d'abord les coûts obligatoires ci-dessus."
const CHOICE_ROW_DETAIL := "Survole pour voir où tu arriverais."
const CHOICE_PRIMARY := "Choisir une valeur"
const CHOICE_PRIMARY_REASON := "Choisis la Vitesse de ta carte ci-dessus."
const REFRESH_ON := "Activé : la carte reviendra sur ta pioche à la fin du tour."
const REFRESH_OFF := "Désactivé : la carte ira à la défausse."
const SYMBOL_USED := "Déjà utilisé ce tour."
const ACCELERATE_DONE := "Utilisée ce tour : la Vitesse a augmenté."

# --- Forecast ------------------------------------------------------------------------
const FORECAST_TITLE := "Prévision"
const FORECAST_NOW_TITLE := "Si tu termines maintenant"
const FORECAST_SLIP_TITLE := "Avec l'aspiration"
const FORECAST_FINISH := "Tu franchirais l'arrivée !"
const FORECAST_STRESS_NOTE := "Chaque Stress vaut une carte Vitesse surprise (1 à 4)."
const FORECAST_BOOST_NOTE := "Boost : +1 à +4 Vitesse, compte aussi dans les virages."


## « d'Inès », « d'Hugo », « de Max »: French elision of « de » before a name.
static func de(name: String) -> String:
	return preload("res://ui/text/txt_events.gd").de(name)


## Short "skipped" reasons for the step tracker tooltips and captions.
const _SKIP := {
	"cluttered": "Main encombrée",
	"not_last": "Pas la dernière voiture",
	"nothing_to_do": "Rien à faire",
	"finished": "Arrivée franchie",
	"no_car_ahead": "Aucune voiture devant",
	"would_cross_finish": "L'aspiration franchirait l'arrivée",
	"no_corner": "Aucun virage franchi",
	"nothing_to_discard": "Rien à défausser",
}


## Short reason of a skipped step ("Aucune voiture devant"); "Sautée" if unknown.
static func skip_reason(reason: String) -> String:
	return _SKIP.get(reason, "Sautée")


## Caption of a skipped step: "Étape Virage sautée · aucun virage franchi".
static func skipped_caption(step_name: String, reason: String) -> String:
	var why := skip_reason(reason)
	return "Étape %s sautée · %s" % [step_name, why.substr(0, 1).to_lower() + why.substr(1)]


## "Rapport 3 → 3 cartes".
static func gear_summary(gear: int, cards: int) -> String:
	return "Rapport %d → %d carte%s" % [gear, cards, "s" if cards > 1 else ""]


## "Choisis encore 2 cartes" / "Prêt à valider".
static func cards_left(left: int) -> String:
	if left <= 0:
		return "Prêt à valider"
	return "Choisis encore %d carte%s" % [left, "s" if left > 1 else ""]


## "Double changement : −1 Chaleur" ("" when free).
static func shift_cost(heat: int) -> String:
	return "Double changement : −%d Chaleur" % heat if heat > 0 else ""


## Planned speed: "Vitesse 9", or "Vitesse 9 à 12" with unknown Stress flips.
static func speed_range(low: int, high: int) -> String:
	return "Vitesse %d" % low if high <= low else "Vitesse %d à %d" % [low, high]


## "Virage 2 · limite 3" + " · sans frais" / " · −2 Chaleur" / " · 0 à 3 Chaleur"
## / " · tête-à-queue !" / " · jusqu'au tête-à-queue !" ([param heat_low] =
## cost at the lowest speed, [param heat] at the highest).
static func corner_forecast(number: int, limit: int, heat: int, spin: bool, heat_low: int = -1, spin_low: bool = false) -> String:
	var text := "Virage %d · limite %d" % [number, limit]
	var low := heat if heat_low < 0 else heat_low
	if spin:
		return text + (" · tête-à-queue !" if spin_low else " · %s Chaleur ou tête-à-queue !" % _span(low, -1))
	if heat <= 0:
		return text + " · sans frais"
	if low >= heat:
		return text + " · −%d Chaleur" % heat
	return text + " · %s Chaleur" % _span(low, heat)


static func _span(low: int, high: int) -> String:
	if high < 0:
		return "0" if low <= 0 else "−%d" % low
	return "%d à %d" % [low, high]


## "2 sur 3 disponibles" (cooldowns left this turn).
static func cooldown_detail(left: int, max_count: int) -> String:
	return "%d sur %d disponible%s" % [left, max_count, "s" if left > 1 else ""]


## "2 sur 3 disponibles · remets 1 Chaleur de ta main au moteur".
static func cooldown_row_detail(left: int, max_count: int) -> String:
	return "%s · remets 1 Chaleur de ta main au moteur" % cooldown_detail(left, max_count)


## Cooldown never available in this gear: "Pas de refroidissement en 3e
## vitesse…" ("vitesse": never read as a race position next to "3e" ranks).
static func cooldown_none(gear_name: String) -> String:
	return "Pas de refroidissement %s (seulement en 1re et en 2e vitesse)." % (
			"en %s vitesse" % gear_name if gear_name != "" else "à ce rapport")


## "Prendre l'aspiration (+2)".
static func slipstream_button(distance: int) -> String:
	return "Prendre l'aspiration (+%d)" % distance


## "Aspiration +3 (bonus +1)".
static func slipstream_boost_button(distance: int, extra: int) -> String:
	return "Aspiration +%d (bonus +%d)" % [distance, extra]


## "Défausser 2 cartes" / "Garder ma main".
static func discard_button(count: int) -> String:
	if count <= 0:
		return ACTION_KEEP_HAND
	return "Défausser %d carte%s" % [count, "s" if count > 1 else ""]


## "Payer 2 Chaleur".
static func pay_button(amount: int) -> String:
	return "Payer %d Chaleur" % amount


## "Payer 2 Chaleur (Aileron)".
static func cost_label(amount: int, card_name: String) -> String:
	return "Payer %d Chaleur (%s)" % [amount, card_name]


## "Aileron : Vitesse 4".
static func choice_label(card_name: String, speed: int) -> String:
	return "%s : Vitesse %d" % [card_name, speed]


## Choice row detail: "Vitesse totale : 10".
static func choice_total(total: int) -> String:
	return "Vitesse totale : %d" % total


## "Vitesse des autres cartes : 8".
static func choice_known(speed: int) -> String:
	return "Vitesse des autres cartes : %d" % speed


## "Récupération · Aileron".
static func symbol_label(symbol_name: String, card_name: String) -> String:
	return "%s · %s" % [symbol_name, card_name]


## "Jouer directement : Turbo (Vitesse 3)".
static func direct_play_label(card_name: String, speed: int, multi: bool) -> String:
	if multi:
		return "%s : %s (Vitesse %d)" % [ACTION_DIRECT_PLAY, card_name, speed]
	return "%s : %s" % [ACTION_DIRECT_PLAY, card_name]


## "Coûte 1 Chaleur" / "Sans coût" / "Moteur trop vide : carte remplacée au hasard".
static func direct_play_detail(cost: int, payable: bool) -> String:
	if cost <= 0:
		return "Sans coût : la carte quitte ta main et te fait avancer."
	if not payable:
		return "Moteur trop vide : la carte sera remplacée par une carte au hasard."
	return "Coûte %d Chaleur, puis la carte te fait avancer." % cost


## Accelerate row detail: "+2 Vitesse tout de suite : 1 par « + » utilisé jusqu'ici".
static func accelerate_row_detail(bonus: int) -> String:
	return "+%d Vitesse et +%d case%s tout de suite (1 par « + » utilisé jusqu'ici)" % [bonus, bonus, "s" if bonus > 1 else ""]


## Accelerate button: "Utiliser (+2)".
static func accelerate_button(bonus: int) -> String:
	return "Utiliser (+%d)" % bonus



## Forecast title with slipstream: "Avec l'aspiration (+3)".
static func slip_forecast_title(distance: int) -> String:
	return "%s (+%d)" % [FORECAST_SLIP_TITLE, distance]


## Boost note of the React forecast from the worst corner over +1..+4
## ([param number] 0 = no corner reached): "Boost (+1 à +4) : virage 1
## jusqu'à −3 Chaleur" / "… tête-à-queue possible au virage 1" / "… sans frais".
static func boost_forecast(number: int, heat: int, spin: bool) -> String:
	var head := "Boost (+1 à +4) : "
	if number <= 0:
		return head + "aucun virage d'ici là"
	if spin:
		return head + "tête-à-queue possible au virage %d" % number
	if heat <= 0:
		return head + "virages sans frais"
	return head + "virage %d jusqu'à −%d Chaleur" % [number, heat]
