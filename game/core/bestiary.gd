class_name Bestiary
extends RefCounted
## Cosa si sa delle creature, sommando tutte le partite. È solo conoscenza: non cambia nulla in partita.
## `bestiary` è id → {seen: quante sono entrate nella luce, kills: quante uccise, read: il livello che
## aveva all'ultima apertura}. `profile` è il risultato di SaveStore.profile(). L'ultimo combattimento contato
## si segna a parte per la partita libera (`counted`), la notte (`counted_night`) e la mappa (`counted_map`): così si
## possono alternare. `run` dice quale, vedi RunState.Kind.

## I livelli di una voce, dal meno al più noto.
const UNKNOWN := 0
const SEEN := 1
const FACED := 2
const STUDIED := 3


## Tutte le voci, prima le creature e poi i boss.
static func ids() -> Array[StringName]:
	return Db.ids(&"nemici") + Db.ids(&"boss")


## Chi non è mai entrato nella luce resta sconosciuto, anche se è stato ucciso al buio.
static func level(bestiary: Dictionary, id: StringName) -> int:
	var entry: Dictionary = bestiary.get(id, {seen = 0, kills = 0})
	if entry.seen == 0:
		return UNKNOWN
	if entry.kills == 0:
		return SEEN
	return STUDIED if entry.kills >= _threshold(id) else FACED


## Quante uccisioni mancano al livello dopo di una voce già scoperta. 0 se è l'ultimo.
static func missing_kills(bestiary: Dictionary, id: StringName) -> int:
	match level(bestiary, id):
		SEEN:
			return 1
		FACED:
			return _threshold(id) - bestiary[id].kills
	return 0


## Quante voci non sono più sconosciute.
static func discovered_count(bestiary: Dictionary) -> int:
	return ids().filter(func(id: StringName) -> bool: return level(bestiary, id) > UNKNOWN).size()


## Vero se la voce è salita di livello dall'ultima apertura del bestiario.
static func is_new(bestiary: Dictionary, id: StringName) -> bool:
	return id in bestiary and level(bestiary, id) > bestiary[id].read


## Segna come lette tutte le voci. Vero se qualcosa è cambiato.
static func mark_read(profile: Dictionary) -> bool:
	var changed := false
	for id: StringName in profile.bestiary:
		if is_new(profile.bestiary, id):
			profile.bestiary[id].read = level(profile.bestiary, id)
			changed = true
	return changed


## Aggiunge al profilo il conteggio di un combattimento (vedi Combat.tally), una volta sola: se l'app
## si chiude prima di salvare la partita, quel round si rifà e arriva qui di nuovo.
@warning_ignore("shadowed_global_identifier")
static func record(profile: Dictionary, tally: Dictionary, seed: int, round: int, run: int = RunState.Kind.FREE) -> void:
	var counted: Dictionary = profile[mark(run)]
	var same_run: bool = counted.get("seed") == seed
	if tally.is_empty() or same_run and counted.round == round:
		return
	var discovered: Array = counted.discovered.duplicate() if same_run else []
	for id: StringName in tally:
		var before := level(profile.bestiary, id)
		var entry: Dictionary = profile.bestiary.get_or_add(id, {seen = 0, kills = 0, read = UNKNOWN})
		entry.seen += tally[id].seen
		entry.kills += tally[id].kills
		if level(profile.bestiary, id) > before and id not in discovered:
			discovered.append(id)
	profile[mark(run)] = {seed = seed, round = round, discovered = discovered}


## Le voci salite di livello nella partita con questo seme, nell'ordine del bestiario.
@warning_ignore("shadowed_global_identifier")
static func discoveries(profile: Dictionary, seed: int, run: int = RunState.Kind.FREE) -> Array[StringName]:
	var counted: Dictionary = profile[mark(run)]
	if counted.get("seed") != seed:
		return []
	return ids().filter(func(id: StringName) -> bool: return id in counted.discovered)


## La voce del profilo con l'ultimo combattimento contato di quel tipo di partita.
static func mark(run: int) -> String:
	return {RunState.Kind.NIGHT: "counted_night", RunState.Kind.MAP: "counted_map"}.get(run, "counted")


## Le voci valide di un profilo letto dal disco. Le prime versioni avevano solo `diary`, l'elenco di chi
## era comparso, con tutti i testi già leggibili: ogni nome vale un'uccisione.
static func read_entries(data: Dictionary) -> Dictionary:
	var result := {}
	if "bestiary" not in data:
		var diary: Variant = data.get("diary")
		for id: Variant in diary if diary is Array else []:
			if _is_id(id):
				result[id] = {seen = 1, kills = 1, read = FACED}
	elif data.bestiary is Dictionary:
		for id: Variant in data.bestiary:
			if _is_id(id) and _is_entry(data.bestiary[id]):
				result[id] = data.bestiary[id]
	return result


## Vero se un conteggio letto dal disco può essere quello di un combattimento.
static func is_tally(tally: Dictionary) -> bool:
	return tally.keys().all(func(id: Variant) -> bool:
		return _is_id(id) and tally[id] is Dictionary and ["seen", "kills"].all(func(field: String) -> bool:
			return tally[id].get(field) is int and tally[id][field] >= 0))


## Il segno dell'ultimo combattimento contato, {} se manca o non è valido.
static func read_counted(data: Dictionary, run: int = RunState.Kind.FREE) -> Dictionary:
	var counted: Variant = data.get(mark(run))
	if counted is Dictionary and counted.get("seed") is int and counted.get("round") is int \
			and counted.get("discovered") is Array and counted.discovered.all(_is_id):
		return counted
	return {}


static func _threshold(id: StringName) -> int:
	var rules: Dictionary = Db.rules().bestiario
	return rules.uccisioni_boss if id in Db.ids(&"boss") else rules.uccisioni


static func _is_id(value: Variant) -> bool:
	return value is StringName and value in ids()


static func _is_entry(value: Variant) -> bool:
	return value is Dictionary and ["seen", "kills", "read"].all(func(field: String) -> bool:
		return value.get(field) is int and value[field] >= 0)
