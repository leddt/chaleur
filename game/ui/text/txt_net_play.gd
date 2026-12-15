extends RefCounted
## Online play text during a match: dropped players, the online race and
## results, the connection lost. Base of txt_net.gd: use as `Txt.Net.X`.

const _Events := preload("res://ui/text/txt_events.gd")

## Shown to the host when a remote player drops (Net.seat_dropped).
const DROP_WAIT := "{name} peut revenir en rejoignant de nouveau la partie, même après avoir relancé le jeu. Sinon, un ordinateur prendra sa place dans {seconds} s."
const DROP_NO_TIMER := "{name} peut revenir en rejoignant de nouveau la partie, même après avoir relancé le jeu. La course attend son retour, ou confie sa voiture à un ordinateur."
const DROP_GIVE_BOT := "Un ordinateur prend sa place"
const DROP_KEEP_WAITING := "Attendre"
const DROP_TOAST := "{name} a perdu la connexion."
const DROP_WAITING := "On attend le retour de {name}."
const DROP_BADGE := "Déconnecté"
const SEAT_RETURNED := "{name} est de retour."
const SEAT_TAKEN_OVER := "Un ordinateur pilote maintenant la voiture de {name}."
## Host, while a dropped player is waited for (drop bar, action panel).
const DROP_HAND_OVER := "Confier à un ordinateur"
const DROP_BAR_TIP := "La course attend son retour. Tu peux aussi confier sa voiture à un ordinateur."
const OFFLINE_HOST_HINT := "La course attend son retour, ou confie sa voiture à un ordinateur."
const OFFLINE_CLIENT_HINT := "La course attend son retour, ou que l'hôte confie sa voiture à un ordinateur."

# --- Online race -------------------------------------------------------------------
const REMOTE_HINT := "Sa décision arrive par le réseau."
const SENDING_TITLE := "Envoi à l'hôte…"
const SENDING_HINT := "La course reprend dès que l'hôte a reçu ton choix."
const PLAN_SENT_TITLE := "Plan validé"
const LOST_TITLE := "Partie interrompue"
const LOST_BUTTON := "Retour au menu en ligne"
## Client, connection to a still running match lost: rejoin with the same token.
const LOST_REJOIN_HINT := "Si l'hôte est toujours là, rejoins la partie pour retrouver ta voiture."
const REJOIN := "Rejoindre la partie"
const PAUSE_LOBBY := "Retour au salon"
const PAUSE_LEAVE := "Quitter la partie en ligne"
const LOBBY_CONFIRM_TITLE := "Revenir au salon ?"
const LOBBY_CONFIRM_BODY := "La course en cours est abandonnée pour tous les joueurs."
## Client, back in the lobby because the host stopped the race.
const HOST_STOPPED := "L'hôte a arrêté la course : retour au salon."
## Client on the results screen when the host leaves (nothing is lost).
const HOST_LEFT := "L'hôte a quitté la partie."
const QUIT_TITLE := "Quitter la partie en ligne ?"
const QUIT_HOST_BODY := "La course s'arrête pour tous les joueurs."
const QUIT_CLIENT_BODY := "Ta voiture sera confiée à un ordinateur."
const RESULTS_TO_LOBBY := "Retour au salon"
const RESULTS_HOST_HINT := "Revanche avec les mêmes pilotes, ou retour au salon pour changer de circuit."
const RESULTS_CLIENT_HINT := "L'hôte choisit la suite : revanche ou retour au salon."


## "En attente de Léa…" (names of the players the race waits on).
static func waiting_remote(names: Array) -> String:
	var list := _list(names)
	return "En attente %s…" % _Events.de(list) if list != "" else SENDING_TITLE


## "Léa a perdu la connexion" / "Léa et Max ont perdu la connexion".
static func offline_title(names: Array) -> String:
	return "%s %s perdu la connexion" % [_list(names), "ont" if names.size() > 1 else "a"]


## Results: "Un ordinateur a fini la course de Max." (dropped players).
static func taken_over_note(names: Array) -> String:
	if names.is_empty():
		return ""
	if names.size() == 1:
		return "Un ordinateur a fini la course %s." % _Events.de(_list(names))
	return "Des ordinateurs ont fini la course %s." % _Events.de(_list(names))


## "Léa", "Léa et Max", "Léa, Max et Zoé".
static func _list(names: Array) -> String:
	var list: Array[String] = []
	for n: Variant in names:
		list.append(str(n))
	if list.size() <= 1:
		return list[0] if not list.is_empty() else ""
	return ", ".join(list.slice(0, list.size() - 1)) + " et " + list[-1]
