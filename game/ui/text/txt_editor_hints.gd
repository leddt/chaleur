extends RefCounted
## Status-bar hints of the track editor (one per tool / situation).
## Use through Txt.Editor.hint(key).

const _HINTS := {
	&"trace": "Glisse un point pour le déplacer · clic sur la route : ajouter un point · clic droit : supprimer · double-clic : changer le type (1 Auto, 2 Tension, 3 Libre).",
	&"trace_handles": "Glisse les poignées pour courber le tracé · Ctrl + molette : tension · 1/2/3 : type du point.",
	&"spaces": "Clique une case pour la choisir · glisse un panneau de virage pour le déplacer.",
	&"spaces_selected": "Ajoute un virage ou des vibreurs à cette case, ou mets la ligne de départ juste après.",
	&"sectors": "Clique une case : son secteur (entre deux virages) s'affiche, avec sa ligne de course.",
	&"decor_select": "Clique pour choisir · Maj+clic : ajouter · glisse dans le vide : sélection rectangle · poignées : taille et rotation · Suppr : effacer · 1–4 : outils.",
	&"decor_place": "Clique pour poser · recliquer l'outil change la forme · clic droit sur un élément : l'effacer · Échap : outil Sélection.",
	&"colors": "Les couleurs s'appliquent tout de suite au circuit, exactement comme en course.",
	&"settings": "Nom, cartes de départ, nombre de tours proposé par défaut et musique des courses.",
	&"read_only": "Lecture seule : tu peux explorer le circuit, mais pas le modifier.",
	&"view": "Molette : zoom · glisser avec le clic droit ou du milieu : déplacer la vue · F : recadrer.",
}


static func text(key: StringName) -> String:
	return str(_HINTS.get(key, _HINTS[&"view"]))
