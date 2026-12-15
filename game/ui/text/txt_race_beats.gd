extends "res://ui/text/txt_race_actions.gd"
## Race-screen text, part 2: banners and captions of the director beats
## (Heat, discards, laps, corners, spin-outs, finish). txt_race.gd extends
## this file: use as `Txt.Race.X` / `R.X`.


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
