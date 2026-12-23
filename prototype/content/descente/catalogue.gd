extends RefCounted
## Every place below the 15, in the order of the campaign, and what can be
## recorded there. The four endings are decided by recorded facts only.
const GROUPS := [
	preload("res://content/descente/lieux/aube.gd"), preload("res://content/descente/lieux/hesperie.gd"),
	preload("res://content/descente/lieux/souterrains.gd"), preload("res://content/descente/lieux/bunker.gd"),
	preload("res://content/descente/lieux/enfer.gd")]
const ENDINGS := {
	"jour": "Le jour revient", "remontent": "Ceux qui remontent", "porte": "La porte fermée", "voix": "Une voix de plus"}
## Independent proofs needed before an inquiry can no longer be buried.
const ENOUGH := 8
static var _places := {}
static var _facts := {}

static func places() -> Dictionary:
	if _places.is_empty():
		for group: GDScript in GROUPS:
			_places.merge(group.PLACES)
	return _places

static func has(id: String) -> bool:
	return places().has(id)

static func get_place(id: String) -> Dictionary:
	return places()[id]

static func fact(place: String, name: String) -> String:
	return name if "." in name else place + "." + name

## Facts a point can record: its own, those of its answers, a measured gap.
static func facts_of(point: Dictionary) -> Array[String]:
	var result: Array[String] = []
	if point.has("fact"):
		result.append(point.fact)
	for option: Dictionary in point.get("options", []):
		if option.has("fact"):
			result.append(option.fact)
	if point.kind == "measure":
		result.append(point.fact + "_ecart")
	return result

static func all_facts() -> Dictionary:
	if _facts.is_empty():
		for id: String in places():
			for mark: String in places()[id].points:
				for name in facts_of(places()[id].points[mark]):
					_facts[fact(id, name)] = true
			for foe: Dictionary in places()[id].get("foes", []):
				if foe.has("fact"):
					_facts[fact(id, foe.fact)] = true
	return _facts

static func proofs(facts: Array) -> int:
	var count := 0
	for id: String in places():
		for point: Dictionary in places()[id].points.values():
			count += int(point.get("proof", false) and fact(id, point.fact) in facts)
	return count

static func proofs_total() -> int:
	return proofs(all_facts().keys())

## People handed over to a relay below the 15.
static func people(facts: Array) -> Array[String]:
	var result: Array[String] = []
	for id: String in places():
		for point: Dictionary in places()[id].points.values():
			if point.kind == "escort" and fact(id, point.fact) in facts:
				result.append(point.who)
	return result

## Holding the door from inside or giving the network to Sorel are choices the
## player was told about; the other two depend on what was brought back.
static func ending(facts: Array) -> String:
	if "I04.tenir" in facts:
		return "porte"
	if "B06.livre" in facts and "I04.maintenu" in facts:
		return "voix"
	return "jour" if "I04.isole" in facts and proofs(facts) >= ENOUGH and "I01.ligne" in facts else "remontent"

## What became of the people, the proofs and the door, from recorded facts.
static func epilogue(chosen: String, facts: Array, upstairs: Dictionary) -> Array[String]:
	var found := people(facts)
	var above: int = upstairs.get("rescued", []).size() + (2 if upstairs.get("duo", "") == "received" else 0)
	for group: String in ["commerce", "residential"]:
		above += upstairs.get(group, {}).values().count("received")
	var named := "%s dans les étages hauts, %s plus bas" % [_count(above, "personne secourue", "Personne de secouru"), _count(found.size(), "personne confiée à un relais", "personne")]
	var shown := proofs(facts)
	var lines: Array[String] = []
	match chosen:
		"jour":
			lines.append("Le jour se lève sur une mer plate. Le canot de Varga vient jusqu’au bord ; Alma est debout à l’avant, une main dans celle de Farida, et compte les vagues.")
			lines.append("Le seuil est isolé. %d pièces sur %d arrivent sur le continent, d’origines différentes, et elles disent la même chose. L’enquête n’appartient plus à Pelagos." % [shown, proofs_total()])
			lines.append("Eva Sorel est montée dans le deuxième bateau sans qu’on le lui demande.")
		"remontent":
			lines.append("Le canot est plein. On se compte, on recommence, et le compte est bon. Alma dort contre sa mère.")
			lines.append("Pièces ramenées : %d sur %d. Pelagos parle déjà d’une défaillance de maintenance, et personne ne peut encore prouver le contraire jusqu’au bout." % [shown, proofs_total()])
			lines.append("Les vivants, eux, sont là. Ils raconteront.")
		"porte":
			lines.append("La ligne remonte vide. Inès la ramène mètre après mètre, jusqu’au mousqueton que vous avez ouvert vous-même.")
			lines.append("La porte ne se rouvrira pas. Alma a gardé la craie. Elle dit que vous n’êtes pas perdu, que vous tenez quelque chose, et que ce n’est pas pareil.")
			lines.append("Dans le sac, %s et une bande avec votre voix : « Fermez derrière moi. »" % _count(shown, "pièce", "aucune pièce"))
		"voix":
			lines.append("Les bateaux arrivent en une heure, tous à la fois, guidés par une voix calme sur toutes les fréquences. Tout le monde est sauvé.")
			lines.append("Sur le pont, la radio de Varga dit votre nom, puis demande si vous êtes bien descendu. Varga a les deux mains sur la rambarde. Sa bouche est fermée.")
			lines.append("Le réseau de Nacre couvre maintenant tout l’archipel.")
	lines.append("%s.%s" % [named, " Dont %s." % ", ".join(found) if not found.is_empty() else ""])
	if "S06.secouriste" in facts or "A06.equipe" in facts:
		lines.append("Au registre du toit, l’équipe %s n’est plus portée disparue." % ("Relais" if "A06.equipe" in facts else "Bravo") + (" Tomas, de Bravo, non plus." if "A06.equipe" in facts and "S06.secouriste" in facts else ""))
	return lines

static func _count(number: int, one: String, none: String) -> String:
	if number == 0:
		return none
	return "%d %s" % [number, one if number == 1 else " ".join(Array(one.split(" ")).map(func(word: String) -> String: return word if word in ["à", "un", "relais"] else word + "s"))]
