extends RefCounted
## French sentences for engine reason keys (CmdResult.reason, disabled actions
## in options(), skipped steps). Keys come from game/core/README.md.
##
## An entry is either one sentence, or [sentence with {args}, sentence without]
## used when the arguments are missing. For every int argument "k", "{k_s}"
## expands to the French plural mark ("s" when k > 1). Unknown keys never leak: they fall back
## to a generic sentence.

const GENERIC := "Action impossible pour le moment."
const _Tracks := preload("res://ui/text/txt_tracks.gd")

const _REASONS := {
	# --- Turn / phase -----------------------------------------------------------
	"not_your_turn": "Ce n'est pas ton tour.",
	"wrong_phase": "Ce n'est pas le moment pour cette action.",
	"wrong_step": "Cette action n'est pas possible à cette étape.",
	"unknown_command": GENERIC,
	"player_count": "Une course compte de 1 à 6 voitures.",
	"track": _Tracks.TRACK_ERROR,
	"track_missing": _Tracks.TRACK_MISSING,
	"track_unplayable": _Tracks.TRACK_UNPLAYABLE,
	"unknown_player": "Ce joueur ne fait pas partie de la course.",
	"bad_args": "Choix incomplet ou invalide.",
	"race_finished": "La course est terminée.",
	"finished": "Ta voiture a déjà franchi l'arrivée.",
	"waiting_for_others": "En attente des autres joueurs.",
	# --- Plan (steps 1-2) -------------------------------------------------------
	"already_planned": "Ton plan est déjà validé.",
	"not_planned": "Tu n'as pas encore validé de plan.",
	"plans_locked": "Tous les plans sont validés : impossible de revenir en arrière.",
	"invalid_gear": ["Le rapport {gear} n'existe pas (1 à 4).", "Ce rapport n'existe pas (1 à 4)."],
	"gear_jump_too_big": "On change d'au plus deux rapports à la fois (jamais de la 1re à la 4e).",
	"need_heat": ["Il faut {amount} Chaleur dans ton moteur.", "Il te faut de la Chaleur dans ton moteur."],
	"no_heat": "Ton moteur n'a plus de Chaleur.",
	"wrong_card_count": ["Joue exactement {need} carte{need_s} (tu en as choisi {got}).", "Joue autant de cartes que ton rapport."],
	"select_cards": ["Choisis encore {left} carte{left_s}.", "Choisis tes cartes."],
	"heat_not_playable": "Les cartes Chaleur ne se jouent pas (sauf main encombrée).",
	"cluttered_must_play_all": "Main encombrée : joue toutes tes cartes jouables et complète avec de la Chaleur.",
	"card_not_in_hand": "Cette carte n'est pas dans ta main.",
	"duplicate_card": "Cette carte est déjà choisie.",
	# --- Reveal sub-steps (Garage) ----------------------------------------------
	"cost_unpaid": "Paie d'abord les coûts obligatoires de tes améliorations.",
	"speed_not_chosen": "Choisis d'abord la valeur de ta carte à valeurs multiples.",
	"invalid_speed": ["La valeur {speed} n'est pas sur cette carte.", "Cette valeur n'est pas sur la carte."],
	# --- React -------------------------------------------------------------------
	"boost_used": "Tu as déjà utilisé ton boost ce tour.",
	"no_speed_card": "Plus aucune carte Vitesse dans ta pioche ni ta défausse.",
	"no_cooldown": "Plus de refroidissement disponible ce tour.",
	"no_heat_in_hand": "Aucune carte Chaleur dans ta main à refroidir.",
	"not_heat_card": "Seules les cartes Chaleur se refroidissent.",
	"no_adrenaline": "L'Adrénaline est réservée aux dernières voitures de la manche.",
	"adrenaline_used": "Tu as déjà utilisé ton Adrénaline.",
	"mandatory_left": ["Il reste {count} action{count_s} obligatoire{count_s} à régler.", "Il reste des actions obligatoires à régler."],
	"symbol_used": "Ce symbole a déjà été utilisé.",
	"symbol_unavailable": "Ce symbole n'est pas utilisable maintenant.",
	"not_direct_play": "Cette carte ne peut pas être jouée directement.",
	"no_stress_in_hand": "Aucune carte Stress dans ta main.",
	"not_stress_card": "Choisis uniquement des cartes Stress.",
	"too_many_cards": ["Tu peux choisir au plus {max} carte{max_s}.", "Tu as choisi trop de cartes."],
	"discard_empty": "Ta défausse est vide.",
	"no_plus_used": "Aucun symbole « + » utilisé ce tour (Stress, Boost ou « + » d'amélioration).",
	"not_in_discard": "Cette carte n'est pas dans ta défausse.",
	# --- Slipstream / discard ---------------------------------------------------
	"no_car_ahead": "Aucune voiture juste devant ou à côté de toi.",
	"would_cross_finish": "Impossible de franchir l'arrivée grâce à l'aspiration.",
	"slipstream_used": "Tu as déjà pris l'aspiration.",
	"not_discardable": "Les cartes Chaleur et Stress ne se défaussent pas.",
	"nothing_to_discard": "Aucune carte à défausser.",
	# --- Skipped steps ----------------------------------------------------------
	"not_last": "Seules les dernières voitures de la manche reçoivent l'Adrénaline.",
	"cluttered": "Main encombrée : la voiture ne bouge pas ce tour.",
	"no_corner": "Aucun virage franchi.",
	"nothing_to_do": "Rien à faire à cette étape.",
	"hand_full": "Ta main est déjà complète.",
	"spun_out": "Tête-à-queue : la fin du tour est sautée.",
	# --- Garage -------------------------------------------------------------------
	"not_your_pick": "Ce n'est pas ton tour de choisir.",
	"card_not_in_market": "Cette carte n'est plus disponible.",
	"already_ready": "Tu es déjà prêt.",
	"garage_pool": "Choisis au moins un paquet de cartes Amélioration (de base ou avancées).",
	# --- Session (start / resume / online) --------------------------------------
	"no_match": "Aucune course en cours.",
	"remote_seat": "Une course locale ne peut pas avoir de pilote en ligne.",
	"no_save": "Aucune course sauvegardée.",
	"save_invalid": "La sauvegarde est illisible : elle a été effacée.",
	"sent": "Action envoyée, en attente de l'hôte.",
	"not_your_seat": "Ce n'est pas ta voiture.",
	"not_connected": "Tu n'es plus connecté à la partie.",
	"bad_message": "Message invalide reçu de l'hôte.",
	"seats_open": "Des places en ligne attendent encore un joueur.",
	"not_ready": "Tous les joueurs ne sont pas prêts.",
	"match_running": "La course a déjà commencé.",
	"seat_taken": "Cette place est occupée par un joueur connecté.",
}


## French sentence for [param key] with optional [param args] substitutions.
static func text(key: String, args: Dictionary = {}) -> String:
	var entry: Variant = _REASONS.get(key)
	if entry == null:
		return GENERIC
	if entry is String:
		return _fill(entry, args, entry)
	var pair: Array = entry
	return _fill(pair[0], args, pair[1])


## True if [param key] has a dedicated sentence.
static func has(key: String) -> bool:
	return _REASONS.has(key)


## Every key with a dedicated sentence.
static func keys() -> Array[String]:
	var out: Array[String] = []
	for k: String in _REASONS:
		out.append(k)
	return out


static func _fill(template: String, args: Dictionary, fallback: String) -> String:
	if template.find("{") < 0:
		return template
	var values := args.duplicate()
	for k: Variant in args:
		if args[k] is int:
			values[str(k) + "_s"] = "s" if int(args[k]) > 1 else ""
	var filled := template.format(values)
	return fallback if filled.find("{") >= 0 else filled
