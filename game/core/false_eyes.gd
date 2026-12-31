class_name FalseEyes
extends RefCounted
## Gli occhi scambiati di una mappa: ogni creatura comune porta quelli di un'altra, sempre gli stessi per tutta la partita.
## Lo scambio dipende solo dal seme. Boss e larve hanno i loro.


static func are_on(s: RunState) -> bool:
	return Nights.rule(s.night, &"occhi_falsi") != null


## Chi si scambia gli occhi: le creature che arrivano dal mare.
static func kinds() -> Array[StringName]:
	return Db.ids(&"nemici").filter(func(id: StringName) -> bool: return "dal_round" in Db.enemy(id))


## Creatura → di chi sono gli occhi che porta. Vuoto dove gli occhi dicono il vero.
static func swaps(s: RunState) -> Dictionary[StringName, StringName]:
	var result: Dictionary[StringName, StringName] = {}
	if not are_on(s):
		return result
	# Messe in fila a caso e chiuse in cerchio, ognuna prende gli occhi della prossima: nessuna tiene i suoi.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([s.seed, "eyes"])
	var circle := RunState.shuffled(kinds(), rng)
	for i in circle.size():
		result[circle[i]] = circle[(i + 1) % circle.size()]
	return result


## Di chi sono gli occhi che si vedono al buio quando arriva `kind`.
static func seen_as(s: RunState, kind: StringName) -> StringName:
	return swaps(s).get(kind, kind)


## Vero se si sa già chi porta questi occhi. Quando ne manca una sola si sa per esclusione.
static func is_known(s: RunState, kind: StringName) -> bool:
	return not are_on(s) or kind not in kinds() or kind in s.map.known or s.map.known.size() >= kinds().size() - 1


## Segna chi si è visto alla luce in un combattimento, vedi Combat.tally.
static func learn(s: RunState, tally: Dictionary) -> void:
	if not are_on(s):
		return
	for kind in kinds():
		if tally.get(kind, {}).get("seen", 0) > 0 and kind not in s.map.known:
			s.map.known.append(kind)
