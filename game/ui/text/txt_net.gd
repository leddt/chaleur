extends "res://ui/text/txt_net_play.gd"
## Online play text: connection status, errors and share hints of the Net
## autoload (net/README.md lists every key), lobby screen. Use as
## `Txt.Net.error(key)`, `Txt.Net.status(key)`, `Txt.Net.upnp(key, args)`.
## Online race / results / drops: txt_net_play.gd (same `Txt.Net` access).

const GENERIC_ERROR := "Problème de connexion."

const _STATUS := {
	"": "",
	"hosting": "En attente de joueurs",
	"hosting_noray": "En attente de joueurs — partage le code de la partie",
	"connecting": "Connexion à l'hôte…",
	"noray_connecting": "Connexion au serveur de mise en relation…",
	"noray_registering": "Enregistrement auprès du serveur…",
	"nat_punch": "Ouverture d'une connexion directe…",
	"relay": "Connexion par relais…",
	"connected": "Connecté",
	"connected_p2p": "Connecté (direct)",
	"connected_relay": "Connecté (relais)",
	"hosting_noray_lost": "Serveur de mise en relation perdu : le code ne marche plus",
}

const _ERRORS := {
	# Refusals sent by the host
	"version_mismatch": "Version du jeu différente de celle de l'hôte : mettez-vous à jour tous les deux.",
	"bad_hello": "L'hôte n'a pas reconnu ce jeu.",
	"bad_name": "Choisis un nom de pilote avant de rejoindre.",
	"lobby_full": "La partie est complète.",
	"match_running": "La course a déjà commencé : seuls ses pilotes peuvent y revenir, pas un nouveau joueur.",
	# Link problems
	"host_lost": "La connexion avec l'hôte est perdue.",
	"host_left": "L'hôte a quitté la partie.",
	"connection_failed": "Impossible de joindre l'hôte : vérifie l'adresse, le port UDP et le pare-feu.",
	"connect_timeout": "L'hôte ne répond pas.",
	"address_invalid": "Adresse ou port invalide.",
	"port_in_use": ["Impossible d'héberger sur le port {port} : il est déjà utilisé.", "Impossible d'héberger : port déjà utilisé."],
	"share_code_invalid": "Code de partie invalide (format attendu : serveur:code).",
	"noray_missing": "Aucun serveur de mise en relation : renseigne-le dans les Options.",
	"noray_unreachable": "Le serveur de mise en relation ne répond pas.",
	"noray_register": "Le serveur de mise en relation a refusé l'enregistrement.",
	"noray_timeout": "Le serveur de mise en relation n'a pas donné d'identifiant.",
	"noray_lost": "Connexion perdue avec le serveur de mise en relation.",
	"bind_failed": "Port local indisponible, réessaie dans un instant.",
	"handshake_failed": "La connexion par relais a échoué.",
	# Host actions
	"not_host": "Seul l'hôte peut faire ça.",
	"seats_open": "Des places en ligne attendent encore un joueur.",
	"not_ready": "Tous les joueurs ne sont pas prêts.",
	"seat_taken": "Cette place est occupée par un joueur connecté.",
	"player_count": "Une course compte de 1 à 6 voitures.",
	"track": "Ce circuit ne peut pas être chargé.",
	"garage_pool": "Choisis au moins un paquet de cartes Amélioration (de base ou avancées).",
	"bad_message": "Message invalide reçu de l'hôte.",
	"kicked": "L'hôte t'a retiré du salon.",
	"name_empty": "Choisis un nom de pilote.",
}

const _UPNP := {
	"upnp_searching": "UPnP : recherche du routeur…",
	"upnp_unavailable": ["UPnP indisponible : ouvre le port UDP {port} sur ton routeur.", "UPnP indisponible."],
	"upnp_no_gateway": ["UPnP : aucun routeur trouvé, ouvre le port UDP {port} à la main.", "UPnP : aucun routeur trouvé."],
	"upnp_map_failed": ["UPnP : impossible d'ouvrir le port UDP {port}, configure ton routeur.", "UPnP : échec de l'ouverture du port."],
	"upnp_ok": ["UPnP : port ouvert, tes amis rejoignent {address}.", "UPnP : port ouvert."],
	"upnp_ok_no_ip": ["UPnP : port {port} ouvert, adresse publique inconnue.", "UPnP : port ouvert."],
}

## Share lines of a host (see Net.hints()).
const HINT_LAN := "Réseau local : {list}"
const HINT_INTERNET := "Internet : {address}"
const HINT_INTERNET_SEARCH := "Internet : recherche de l'adresse publique…"
const HINT_CODE := "Code de la partie : {code}"
const HINT_NO_LAN := "Réseau local : aucune adresse IPv4 trouvée"
# --- Lobby screen --------------------------------------------------------------------
const IDENTITY_TITLE := "Ton pilote"
const NAME_PLACEHOLDER := "Ton nom de pilote"
const COLOR_TIP := "Ta couleur préférée (l'hôte en donne une autre si elle est prise)."
const HOST_TITLE := "Héberger une partie"
const HOST_TEXT := "Tu ouvres le salon, choisis le circuit et invites tes amis."
const MODE_RELAY := "Par code"
const MODE_DIRECT := "IP directe"
const RELAY_HINT := "Le plus simple : un code à partager, aucun réglage du routeur."
const DIRECT_HINT := "Réseau local, ou Internet si le port UDP est ouvert sur ton routeur."
const NORAY_LABEL := "Serveur de mise en relation"
const NORAY_PLACEHOLDER := "serveur.exemple.org"
const PORT_LABEL := "Port UDP"
const HOST_BUTTON := "Créer la partie"
const JOIN_TITLE := "Rejoindre une partie"
const JOIN_TEXT := "Colle le code reçu de l'hôte, ou son adresse IP et son port."
const JOIN_PLACEHOLDER := "serveur:code  ou  192.168.1.10:7777"
const JOIN_BUTTON := "Rejoindre"
const JOIN_TIPS := [
	["network", "Code de la partie : l'hôte le copie depuis son salon (mode « Par code »)."],
	["settings", "Adresse IP : 192.168.1.10:7777 sur le même réseau, ou l'adresse Internet de l'hôte."],
	["info", "Le port par défaut est 7777 : « 192.168.1.10 » suffit."],
]
const JOIN_EMPTY := "Colle d'abord un code ou une adresse."
const PASTE := "Coller"
const COPY := "Copier"
const COPIED := "Copié dans le presse-papiers."
const CANCEL := "Annuler"
const CONNECTING_TITLE := "Connexion à la partie"
const HOSTING_TITLE := "Ouverture du salon"
const ERROR_TITLE := "Connexion impossible"
const SHARE_TITLE := "Inviter des amis"
const CLIENT_PANEL := "Partie en ligne"
const SHARE_CODE_LABEL := "Code de la partie"
const SHARE_CODE_HINT := "Tes amis le collent dans « Rejoindre une partie »."
const SHARE_DIRECT_HINT := "Donne l'une de ces adresses à tes amis."
const RACE_TITLE := "Course"
const SEATS_TITLE := "Pilotes"
const ADD_BOT := "Ordinateur"
const ADD_REMOTE := "Place en ligne"
const ADD_FULL := "Six voitures au maximum."
const KIND_LOCAL := "Humain local"
const KIND_REMOTE := "Humain à distance"
const OPEN_SEAT := "Place libre"
const OPEN_SEAT_HINT := "En attente d'un joueur…"
const READY := "Prêt"
const NOT_READY := "Pas prêt"
const OFFLINE := "Déconnecté"
const YOU := "toi"
const HOST_MARK := "hôte"
const KICK := "Exclure"
const REMOVE_SEAT := "Retirer"
const LEVEL_TIP := "Clique pour changer de niveau."
const START := "Lancer la course"
const READY_ON := "Prêt pour le départ"
const READY_OFF := "Pas encore prêt"
const LEAVE := "Quitter le salon"
const LEAVE_TITLE := "Quitter le salon ?"
const LEAVE_HOST_BODY := "Les joueurs connectés seront déconnectés."
const CLIENT_NOT_READY := "Confirme quand tu es prêt à partir."
const CLIENT_READY := "C'est noté : l'hôte lance la course dès que tout le monde est prêt."
const WAIT_HOST := "L'hôte lance la course quand tout le monde est prêt."
const ROOM_OPEN := "Salon ouvert"
const ROOM_FULL := "Salon complet"
const ALL_READY := "Tout le monde est prêt : à toi de lancer la course !"
const KICKED_TOAST := "{name} a été retiré du salon."


## "Limoilou · 2 tours · Repêchage".
static func race_summary(track_name: String, laps: int, garage_name: String) -> String:
	return "%s · %d %s · %s" % [track_name, laps, "tour" if laps == 1 else "tours", garage_name]


## Why "Lancer" is disabled ("" when the race can start).
static func start_blocker(kind: String, player_name: String) -> String:
	match kind:
		"open":
			return "Une place en ligne attend encore un joueur : retire-la ou attends ton ami."
		"offline":
			return "%s n'est plus connecté au salon." % player_name
		"not_ready":
			return "En attente du feu vert de %s." % player_name
	return ""


static func status(key: String) -> String:
	return str(_STATUS.get(key, ""))


## French sentence for a Net error / refusal key (never the key itself).
static func error(key: String, args: Dictionary = {}) -> String:
	return _pick(_ERRORS.get(key), args, GENERIC_ERROR)


static func upnp(key: String, args: Dictionary = {}) -> String:
	return _pick(_UPNP.get(key), args, "")


static func has_error(key: String) -> bool:
	return _ERRORS.has(key)


## Every error key with a dedicated sentence.
static func error_keys() -> Array[String]:
	var out: Array[String] = []
	out.assign(_ERRORS.keys())
	return out


## Host share lines from Net.hints(): code (noray) or Internet + LAN addresses.
static func share_lines(hints: Dictionary) -> PackedStringArray:
	var lines := PackedStringArray()
	if str(hints.get("code", "")) != "":
		lines.append(HINT_CODE.format({"code": hints["code"]}))
		return lines
	var public := str(hints.get("public", ""))
	lines.append(HINT_INTERNET.format({"address": public}) if public != "" else HINT_INTERNET_SEARCH)
	var lan: Array = hints.get("lan", [])
	lines.append(HINT_LAN.format({"list": ", ".join(PackedStringArray(lan))}) if not lan.is_empty() else HINT_NO_LAN)
	var upnp_key := str(hints.get("upnp", ""))
	if upnp_key != "":
		lines.append(upnp(upnp_key, hints.get("upnp_args", {})))
	return lines


static func _pick(entry: Variant, args: Dictionary, fallback: String) -> String:
	if entry == null:
		return fallback
	if entry is String:
		return (entry as String).format(args)
	var pair: Array = entry
	var filled := str(pair[0]).format(args)
	return str(pair[1]) if filled.contains("{") else filled
