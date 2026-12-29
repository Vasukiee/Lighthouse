class_name Nights
extends RefCounted
## Le notti della campagna, da 1 in su: quanto durano, chi ci combatte e cosa cambia. Le descrive notti.json.
## La notte 0 è la partita libera, che non ha niente di suo.


## Quante notti si possono giocare.
static func count() -> int:
	return Db.night_count()


## Quante ne avrà la campagna intera.
static func total() -> int:
	return Db.rules().campagna.notti


## Un boss chiude ogni blocco di round.
static func rounds(night: int) -> int:
	var rules: Dictionary = Db.rules().partita
	return rules.round_totali if night == 0 else bosses(night).size() * rules.round_per_blocco


## Quanti eroi si portano: uno per blocco di round.
@warning_ignore("integer_division")
static func places(night: int) -> int:
	return rounds(night) / Db.rules().partita.round_per_blocco


## Gli eroi tra cui si sceglie la squadra.
static func heroes(night: int) -> Array[StringName]:
	return Db.ids(&"personaggi") if night == 0 else Db.night(night).eroi


## Tutte le squadre permesse. Lo stesso gruppo in un altro ordine è un'altra squadra.
static func teams(night: int) -> Array[Array]:
	return _arrangements(heroes(night), places(night))


## Vero se `ids` è una squadra: gli eroi giusti di numero, ognuno una volta sola.
static func is_team(ids: Array[StringName], night: int) -> bool:
	return ids.size() == places(night) and ids.all(func(id: StringName) -> bool:
		return id in heroes(night) and ids.count(id) == 1)


## I boss nell'ordine in cui arrivano. Vuoto per la partita libera: li mescola il seme.
static func bosses(night: int) -> Array[StringName]:
	return [] as Array[StringName] if night == 0 else Db.night(night).boss


## Di quanti round sono più avanti i nemici comuni, vedi RunState.enemy_round().
static func ahead(night: int) -> int:
	return 0 if night == 0 else Db.night(night).avanti


## La difficoltà da mostrare, da 1 a 5. 0 per la partita libera.
static func moons(night: int) -> int:
	return 0 if night == 0 else Db.night(night).lune


## Il valore di una regola speciale, null se la notte non ce l'ha.
static func rule(night: int, id: StringName) -> Variant:
	return null if night == 0 else Db.night(night).regole.get(id)


static func rule_ids(night: int) -> Array[StringName]:
	var result: Array[StringName] = []
	if night != 0:
		result.assign(Db.night(night).regole.keys())
	return result


## Tutti i modi di metterne in fila `size`, sempre nella stessa sequenza.
static func _arrangements(ids: Array[StringName], size: int) -> Array[Array]:
	if size == 0:
		return [[] as Array[StringName]]
	var result: Array[Array] = []
	for id in ids:
		var others: Array[StringName] = ids.filter(func(other: StringName) -> bool: return other != id)
		for rest: Array[StringName] in _arrangements(others, size - 1):
			var whole: Array[StringName] = [id]
			whole.append_array(rest)
			result.append(whole)
	return result
